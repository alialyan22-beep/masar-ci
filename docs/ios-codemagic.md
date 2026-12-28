# Building the iOS app on Codemagic

The Flutter project carries the iOS target, so the iPhone build is the same code
as the Android APK. It can only be compiled on macOS, so it runs on Codemagic's
free macOS machine; nothing here is needed on Ali's machine.

## What is already set up in the repo

- `ios/Runner.xcodeproj`: bundle id `com.alielian.appflutter` (the tests target is
  `com.alielian.appflutter.RunnerTests`), automatic code signing, `DEVELOPMENT_TEAM`
  left empty for Codemagic to fill.
- `ios/Runner/Info.plist`: display name «علي عليان», Arabic and English locales,
  portrait only, no encryption export prompt.
- App icons generated from Ali's photo into `ios/Runner/Assets.xcassets/AppIcon.appiconset`.
- `codemagic.yaml` at the project root: one workflow, `ios-release`, that installs
  packages, runs `flutter analyze` and the smoke test, applies the signing profile,
  builds the `.ipa` and keeps it as an artifact.

## What is needed before the first cloud build (one time)

1. A Codemagic account (free tier is enough for a build artifact).
2. An Apple Developer Program membership. This is the only paid part: 99 USD a year.
   Without it Apple will not issue a distribution certificate, so the build stops at
   the signing step. With the free "personal team" you can only run the app on a
   device that is plugged into a Mac, which is the thing we are avoiding.
3. In App Store Connect, an API key: Users and Access > Integrations > App Store
   Connect API Keys, role "App Manager". Download the `.p8` once and note the key id
   and the issuer id.
4. In Codemagic: Teams > Integrations > Developer Portal, add an App Store Connect
   API key named `masar_asc_key` (the name in `codemagic.yaml`), pasting the key id,
   issuer id and the `.p8` contents.
5. Add the project in Codemagic (it reads `codemagic.yaml` from the repo root).

## Running it

Start the `ios-release` workflow. The result is `build/ios/ipa/*.ipa` in the build
artifacts. `flutter build ipa` also produces an `ExportOptions.plist` and the
`.xcarchive`, which are kept in the same folder.

To put the build on Ali's iPhone the normal route is TestFlight: upload the ipa to
App Store Connect (Codemagic can do it in the `publishing:` section), invite his
Apple ID as an internal tester, and he installs the TestFlight app. That step needs
the paid account and an app record in App Store Connect created with the same
bundle id.

## Things to check on the first build

- `flutter build ipa` needs the iOS deployment target (12.0, set by Flutter) and
  CocoaPods; Codemagic installs both.
- If Codemagic complains that the bundle id already exists under another team, the
  identifier must be registered under Ali's team in the Developer Portal first.
- The email recipient in `codemagic.yaml` is a placeholder; replace it with the
  address that should get the build result.
