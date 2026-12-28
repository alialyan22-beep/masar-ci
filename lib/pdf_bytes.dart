import 'dart:io';
import 'dart:typed_data';

/// Writes a one-page PDF that carries a picture (the certificate) losslessly.
///
/// The platform prints the certificate from the browser and keeps no PDF of
/// its own, so the app draws the same certificate and saves it as a real PDF
/// here. Written by hand: no extra package, nothing leaves the phone.
Uint8List buildPdf({
  required Uint8List rgb,
  required int width,
  required int height,
  double? pageWidth,
  double? pageHeight,
}) {
  final w = width;
  final h = height;
  if (w <= 0 || h <= 0) throw StateError('empty image');
  if (rgb.length < w * h * 3) throw StateError('short pixels');
  final compressed = Uint8List.fromList(ZLibCodec(level: 6).encode(rgb));

  // A4 landscape by default, the certificate's own proportions.
  final pw = pageWidth ?? 842.0;
  final ph = pageHeight ?? 595.0;
  final content =
      'q\n${pw.toStringAsFixed(2)} 0 0 ${ph.toStringAsFixed(2)} 0 0 cm\n/Im0 Do\nQ\n';
  final contentBytes = Uint8List.fromList(content.codeUnits);

  final out = BytesBuilder();
  final offsets = <int>[];
  void add(List<int> bytes) => out.add(bytes);
  void addText(String s) => add(Uint8List.fromList(s.codeUnits));

  addText('%PDF-1.4\n');
  add(Uint8List.fromList([0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]));

  void startObject(int n) {
    offsets.add(out.length);
    addText('$n 0 obj\n');
  }

  void endObject() => addText('endobj\n');

  startObject(1);
  addText('<< /Type /Catalog /Pages 2 0 R >>\n');
  endObject();

  startObject(2);
  addText('<< /Type /Pages /Kids [3 0 R] /Count 1 >>\n');
  endObject();

  startObject(3);
  addText('<< /Type /Page /Parent 2 0 R '
      '/MediaBox [0 0 ${pw.toStringAsFixed(2)} ${ph.toStringAsFixed(2)}] '
      '/Resources << /XObject << /Im0 5 0 R >> >> '
      '/Contents 4 0 R >>\n');
  endObject();

  startObject(4);
  addText('<< /Length ${contentBytes.length} >>\nstream\n');
  add(contentBytes);
  addText('\nendstream\n');
  endObject();

  startObject(5);
  addText('<< /Type /XObject /Subtype /Image /Width $w /Height $h '
      '/ColorSpace /DeviceRGB /BitsPerComponent 8 '
      '/Filter /FlateDecode /Length ${compressed.length} >>\nstream\n');
  add(compressed);
  addText('\nendstream\n');
  endObject();

  final xrefAt = out.length;
  addText('xref\n0 6\n0000000000 65535 f \n');
  for (final o in offsets) {
    addText('${o.toString().padLeft(10, '0')} 00000 n \n');
  }
  addText('trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n$xrefAt\n%%EOF\n');

  return out.toBytes();
}
