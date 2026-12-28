import 'dart:io' show Platform;

/// iOS-only switches.
///
/// App Review asks the iOS build to stay clear of purchase paths, other
/// stores' links and dead ends that Android does not need. Every change behind
/// this flag leaves the Android build exactly as it was.
///
/// `--dart-define=FORCE_IOS=true` renders the iOS branch in tests.
bool get kIsIOS => const bool.fromEnvironment('FORCE_IOS') || Platform.isIOS;

/// The desktop builds (Windows and macOS) draw no phone chrome: the bottom bar
/// belongs to the phone layout only. Linux is not a target, and tests run on
/// Linux, so they keep the phone layout.
///
/// `--dart-define=FORCE_DESKTOP=true` renders the desktop branch in tests.
bool get kIsDesktop =>
    const bool.fromEnvironment('FORCE_DESKTOP') ||
    Platform.isWindows ||
    Platform.isMacOS;

/// The platform's own privacy policy page, opened in the browser.
const String kPrivacyUrl = 'https://app-alielian.com/privacy';

/// What the share button sends on iOS instead of a Play Store link.
const String kSiteUrl = 'https://app-alielian.com';
