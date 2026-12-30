import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';
import '../i18n.dart';

/// Pinch to zoom + double tap to zoom in and back, around the point that was
/// tapped, for anything that is shown full screen (a PDF page or a page
/// picture). Ali (30 Dec): the lesson file opens inside the app only, with the
/// two fingers and the double tap.
class ZoomBox extends StatefulWidget {
  const ZoomBox({super.key, required this.child});
  final Widget child;

  @override
  State<ZoomBox> createState() => _ZoomBoxState();
}

class _ZoomBoxState extends State<ZoomBox> {
  final _ctl = TransformationController();
  Offset _tap = Offset.zero;

  static const double _zoomed = 2.5;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  bool get _isZoomed => _ctl.value.getMaxScaleOnAxis() > 1.05;

  void _toggle() {
    final box = context.findRenderObject() as RenderBox?;
    final size = box?.size ?? Size.zero;
    if (_isZoomed) {
      _ctl.value = Matrix4.identity();
      return;
    }
    // Zoom in around the tap, kept inside the page.
    final p = Offset(
      _tap.dx.clamp(0.0, size.width),
      _tap.dy.clamp(0.0, size.height),
    );
    _ctl.value = Matrix4.identity()
      ..translate(p.dx, p.dy)
      ..scale(_zoomed)
      ..translate(-p.dx, -p.dy);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onDoubleTapDown: (d) => _tap = d.localPosition,
      onDoubleTap: _toggle,
      child: InteractiveViewer(
        transformationController: _ctl,
        minScale: 1,
        maxScale: 5,
        child: widget.child,
      ),
    );
  }
}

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
  /// The pinch viewer: every page fits the screen from the first frame, two
  /// fingers zoom, and a double tap zooms in and back (photo_view underneath).
  /// It does not run on Windows (pdfx throws there), so the desktop build uses
  /// the plain page viewer, which does.
  late final PdfControllerPinch _pinch =
      PdfControllerPinch(document: PdfDocument.openData(widget.bytes));
  late final PdfController _plain =
      PdfController(document: PdfDocument.openData(widget.bytes));
  bool _failed = false;

  @override
  void dispose() {
    _pinch.dispose();
    _plain.dispose();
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
                  : Platform.isWindows
                      ? PdfView(
                          controller: _plain,
                          scrollDirection: Axis.vertical,
                          backgroundDecoration:
                              const BoxDecoration(color: Colors.black),
                          onDocumentError: (Object error) {
                            if (mounted) setState(() => _failed = true);
                          },
                        )
                      : PdfViewPinch(
                      controller: _pinch,
                      scrollDirection: Axis.vertical,
                      padding: 0,
                      backgroundDecoration:
                          const BoxDecoration(color: Colors.black),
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
