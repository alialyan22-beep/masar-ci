import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

/// Android's own PDF renderer (`android.graphics.pdf.PdfRenderer`), called over
/// a method channel. The `pdfx` plugin's renderer refuses some files that the
/// phone itself draws without any trouble — the lesson PDFs carry dozens of
/// JPEG images with soft masks per page, which is exactly what it failed on
/// (Ali, 1 Jan: «اتحمّل 3518206 بايت وفشل العرض»). The system renderer draws
/// them, so on Android the pages come from here.
class AndroidPdf {
  const AndroidPdf._();

  static const MethodChannel _channel = MethodChannel('masar/pdf');

  /// Only Android has this renderer; every other platform keeps the old path.
  static bool get supported => !kIsWeb && Platform.isAndroid;

  /// How many pages the file has, or 0 when it cannot be opened.
  static Future<int> pageCount(String path) async {
    try {
      final n = await _channel.invokeMethod<int>('pageCount', {'path': path});
      return n ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// One page drawn to PNG, at most [maxWidth] pixels wide. Null when the page
  /// cannot be drawn.
  static Future<Uint8List?> render(String path, int index,
      {int maxWidth = 1600}) async {
    try {
      final bytes = await _channel.invokeMethod<Uint8List>('renderPage', {
        'path': path,
        'index': index,
        'maxWidth': maxWidth,
      });
      if (bytes == null || bytes.isEmpty) return null;
      return bytes;
    } catch (_) {
      return null;
    }
  }
}
