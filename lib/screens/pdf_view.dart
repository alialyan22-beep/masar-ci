import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';
import '../i18n.dart';

/// Shows a lesson file inside the app. The bytes stay in memory: nothing is
/// written to the device and there is no save, share or "open with" action.
class PdfViewScreen extends StatefulWidget {
  const PdfViewScreen({super.key, required this.bytes, required this.title});
  final Uint8List bytes;
  final String title;

  @override
  State<PdfViewScreen> createState() => _PdfViewScreenState();
}

class _PdfViewScreenState extends State<PdfViewScreen> {
  late final PdfControllerPinch _controller =
      PdfControllerPinch(document: PdfDocument.openData(widget.bytes));
  bool _failed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Full screen: the viewer covers the whole page, with no top or bottom bar,
    // and carries its own close button.
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: _failed
                  ? Center(
                      child: Text(tr('تعذر عرض الملف'),
                          style: TextStyle(color: Colors.white70)))
                  : PdfViewPinch(
                      controller: _controller,
                      onDocumentError: (Object error) {
                        if (mounted) setState(() => _failed = true);
                      },
                    ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: Material(
                color: Colors.black54,
                shape: CircleBorder(),
                child: IconButton(
                  tooltip: tr('إغلاق'),
                  icon: Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
            Positioned(
              top: 14,
              left: 56,
              right: 64,
              child: Text(widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.white, fontSize: 14,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fetch bytes, then push the viewer.
Future<void> openPdfInApp(BuildContext context, Uint8List bytes,
    {String title = 'ملف الدرس'}) async {
  await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PdfViewScreen(bytes: bytes, title: tr(title))));
}
