#!/usr/bin/env bash
# Refuses to publish a branch that carries anything private.
# Run before any public build window: exits 1 if the tree is not clean.
set -u
fail=0
say() { printf '%s\n' "$*"; }

while IFS= read -r f; do
  [ -z "$f" ] && continue
  case "$f" in
    test/*|android/app/google-services.json|android/key.properties|*.jks|*.keystore|*.env)
      say "FORBIDDEN: $f"; fail=1;;
  esac
done <<EOF
$(git ls-files)
EOF

if git grep -nIiE "ghp_[a-z0-9]{20,}|sk-[a-z0-9]{20,}|BEGIN [A-Z ]*PRIVATE KEY|xox[bap]-|AKIA[0-9A-Z]{16}" -- . >/tmp/secret_hits 2>/dev/null; then
  say "SECRET PATTERN FOUND:"; cat /tmp/secret_hits; fail=1
fi

# Real-looking mobile numbers. The platform's own contact number in
# lib/main.dart is published on the site, so it is allowed there.
git grep -nIoE "01[125][0-9]{8}" -- . ':!lib/main.dart' 2>/dev/null \
  | grep -vE "0100000[0-9]{4}|01099999999" > /tmp/phone_hits || true
if [ -s /tmp/phone_hits ]; then
  say "NON-DEMO PHONE NUMBER:"; head -5 /tmp/phone_hits; fail=1
fi

if [ "$fail" -eq 0 ]; then
  say "public snapshot OK ($(git ls-files | wc -l) files)"
fi
exit "$fail"
