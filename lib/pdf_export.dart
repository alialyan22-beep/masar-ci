import 'dart:typed_data';
import 'dart:ui' as ui;

import 'pdf_bytes.dart';

export 'pdf_bytes.dart' show buildPdf;


/// The certificate picture as a PDF.
Future<Uint8List> imagePdf(ui.Image image,
    {double? pageWidth, double? pageHeight}) async {
  final pixels = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  if (pixels == null) throw StateError('no pixels');
  final src = pixels.buffer.asUint8List();
  final w = image.width;
  final h = image.height;
  final rgb = Uint8List(w * h * 3);
  for (var i = 0, j = 0; i + 3 < src.length; i += 4, j += 3) {
    rgb[j] = src[i];
    rgb[j + 1] = src[i + 1];
    rgb[j + 2] = src[i + 2];
  }
  return buildPdf(
      rgb: rgb, width: w, height: h, pageWidth: pageWidth, pageHeight: pageHeight);
}
