import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:screen_protector/screen_protector.dart';

/// Keeps the student's screen out of captures as far as each system allows.
///
/// Android: FLAG_SECURE on the window (no screenshots, no recording, hidden in
/// the recent-apps preview).
/// iOS: a screenshot cannot be blocked at all — Apple has no API for it — so
/// the app covers its content while the screen is being recorded instead.
/// macOS: the window is marked not-shareable, so ordinary capture tools skip it.
/// Windows: the window is excluded from capture (10 2004+), with the older
/// "show it black" flag as a fallback.
class ScreenGuard {
  ScreenGuard._();

  static const MethodChannel _macChannel = MethodChannel('masar/screen_guard');
  static Timer? _recordingTimer;
  static bool _recording = false;

  /// Called once at launch.
  static Future<void> start() async {
    if (Platform.isAndroid) {
      // MainActivity already sets FLAG_SECURE; asking again keeps it true if the
      // activity is recreated.
      try {
        await ScreenProtector.preventScreenshotOn();
      } catch (_) {}
      return;
    }
    if (Platform.isIOS) {
      await _startIos();
      return;
    }
    if (Platform.isMacOS) {
      try {
        await _macChannel.invokeMethod('protect');
      } catch (_) {}
      return;
    }
    if (Platform.isWindows) {
      protectWindowsWindow();
    }
  }

  static Future<void> _startIos() async {
    // Cover the content while the screen is being recorded. Nothing tries to
    // stop the screenshot itself: iOS does not allow it.
    try {
      await ScreenProtector.protectDataLeakageWithColor(const Color(0xFF000000));
    } catch (_) {}
    _recordingTimer?.cancel();
    _recordingTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      try {
        _recording = await ScreenProtector.isRecording();
      } catch (_) {}
    });
  }

  /// Windows: SetWindowDisplayAffinity on our own window.
  static void protectWindowsWindow() {
    if (!Platform.isWindows) return;
    try {
      final user32 = DynamicLibrary.open('user32.dll');
      final kernel32 = DynamicLibrary.open('kernel32.dll');
      final getActive =
          kernel32.lookupFunction<IntPtr Function(), int Function()>(
              'GetActiveWindow');
      final setAffinity = user32.lookupFunction<Int32 Function(IntPtr, Uint32),
          int Function(int, int)>('SetWindowDisplayAffinity');
      final hwnd = getActive();
      if (hwnd == 0) return;
      // WDA_EXCLUDEFROMCAPTURE (Windows 10 2004+); WDA_MONITOR is the fallback:
      // the window shows black in a capture.
      const wdaExcludeFromCapture = 0x00000011;
      const wdaMonitor = 0x00000001;
      if (setAffinity(hwnd, wdaExcludeFromCapture) == 0) {
        setAffinity(hwnd, wdaMonitor);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('screen guard: $e');
    }
  }

  static bool get isRecording => _recording;
}
