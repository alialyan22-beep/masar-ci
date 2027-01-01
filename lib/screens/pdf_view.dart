import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';
import '../android_pdf.dart';
import '../i18n.dart';

/// Pinch to zoom + double tap to zoom in and back, around the point that was
/// tapped, for anything that is shown full screen (a PDF page or a page
/// picture). Ali (30 Dec): the lesson file opens inside the app only, with the
/// two fingers and the double tap.
class ZoomBox extends StatefulWidget {
  const ZoomBox({super.key, required this.child, this.onSwipe});
  final Widget child;

  /// Called with +1 for a swipe towards the next page and -1 for the previous
  /// one. The zoom box owns the drag, so it has to pass the swipe on.
  final void Function(int direction)? onSwipe;

  @override
  State<ZoomBox> createState() => _ZoomBoxState();
}

class _ZoomBoxState extends State<ZoomBox> {
  final _ctl = TransformationController();
  Offset _tap = Offset.zero;

  static const double _zoomed = 2.5;

  @override
  void initState() {
    super.initState();
    _ctl.addListener(_onZoom);
  }

  /// While the page is at its normal size the swipe belongs to the page
  /// switcher, so panning is off; it comes back once the page is zoomed in.
  void _onZoom() {
    final z = _isZoomed;
    if (z != _wasZoomed) {
      _wasZoomed = z;
      if (mounted) setState(() {});
    }
  }

  bool _wasZoomed = false;
  double _dx = 0;
  double _dy = 0;

  @override
  void dispose() {
    _ctl.removeListener(_onZoom);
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
        panEnabled: _isZoomed,
        onInteractionStart: (_) {
          _dx = 0;
          _dy = 0;
        },
        onInteractionUpdate: (d) {
          if (_isZoomed) return;
          _dx += d.focalPointDelta.dx;
          _dy += d.focalPointDelta.dy;
        },
        onInteractionEnd: (_) {
          if (_isZoomed) return;
          final swipe = widget.onSwipe;
          if (swipe == null) return;
          if (_dx.abs() < 50 || _dx.abs() < _dy.abs()) return;
          // Right to left is forward, the way the pages are laid out in Arabic.
          swipe(_dx < 0 ? 1 : -1);
        },
        child: widget.child,
      ),
    );
  }
}

/// Shows a lesson file inside the app. The bytes stay in memory: nothing is
/// written to the device and there is no save, share or "open with" action.
class PdfViewScreen extends StatefulWidget {
  const PdfViewScreen(
      {super.key, required this.bytes, required this.title, this.testPages});
  final Uint8List bytes;
  final String title;

  /// The PDF renderer needs the phone's own engine, so a widget test hands the
  /// viewer already-rendered pages instead. Nothing in the app sets this.
  final List<Uint8List>? testPages;

  @override
  State<PdfViewScreen> createState() => _PdfViewScreenState();
}

class _PdfViewScreenState extends State<PdfViewScreen> {
  /// Ali (31 Dec): one page in the middle, always. The library's pinch viewer
  /// lays every page on one canvas, so a zoom scales the whole document and
  /// three pages end up side by side. This viewer draws one rendered page per
  /// screen, swipes between them left and right, and zooms inside one page.
  /// Windows has no pdfx renderer, so it keeps the plain viewer below.
  PdfController? _plain;
  final _page = PageController();
  final Map<int, Uint8List> _rendered = {};
  final Set<int> _rendering = {};

  /// Pages that already had their one retry at full size.
  final Set<int> _retried = {};
  PdfDocument? _doc;

  /// Android: the file on disk and the phone's own renderer draws its pages.
  String _nativePath = '';

  /// The phone's own renderer could not draw the file either.
  bool _nativeFailed = false;
  int _count = 0;
  int _index = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    final preset = widget.testPages;
    if (preset != null && preset.isNotEmpty) {
      setState(() {
        _count = preset.length;
        for (var i = 0; i < preset.length; i++) {
          _rendered[i] = preset[i];
        }
      });
      return;
    }
    // Android draws the pages with the phone's own PdfRenderer: it handles the
    // images-with-masks these files are made of, which the plugin's renderer
    // refused (Ali, 1 Jan).
    if (AndroidPdf.supported) {
      try {
        final dir = await Directory.systemTemp.createTemp('masar_pdf');
        final file = File('${dir.path}/lesson.pdf');
        await file.writeAsBytes(widget.bytes, flush: true);
        final n = await AndroidPdf.pageCount(file.path);
        if (n > 0 && mounted) {
          setState(() {
            _nativePath = file.path;
            _count = n;
          });
          _render(0);
          if (n > 1) _render(1);
          return;
        }
      } catch (_) {}
    }
    try {
      // The bytes first; if the native renderer refuses them from memory (it
      // does on some Android builds with the bigger exam files), the very same
      // bytes are written to a file and opened from there. Ali (1 Jan): the
      // «ملف PDF» button gave a black screen with «تعذر عرض الملف» while the
      // lesson's page pictures opened fine.
      PdfDocument doc;
      try {
        doc = await PdfDocument.openData(widget.bytes);
      } catch (_) {
        final dir = await Directory.systemTemp.createTemp('masar_pdf');
        final file = File('${dir.path}/lesson.pdf');
        await file.writeAsBytes(widget.bytes, flush: true);
        doc = await PdfDocument.openFile(file.path);
      }
      if (!mounted) {
        doc.close();
        return;
      }
      setState(() {
        _doc = doc;
        _count = doc.pagesCount;
      });
      _render(0);
      if (_count > 1) _render(1);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _render(int i) async {
    if (_nativePath.isNotEmpty) {
      if (i < 0 || i >= _count) return;
      if (_rendered.containsKey(i) || _rendering.contains(i)) return;
      _rendering.add(i);
      try {
        final bytes = await AndroidPdf.render(_nativePath, i);
        if (!mounted) return;
        if (bytes == null) {
          // One page that will not draw does not blank the file; if nothing at
          // all drew, the screen says so with its own wording.
          if (_rendered.isEmpty) {
            setState(() {
              _nativeFailed = true;
              _failed = true;
            });
          }
        } else {
          setState(() => _rendered[i] = bytes);
          _render(i + 1);
          _render(i - 1);
        }
      } finally {
        _rendering.remove(i);
      }
      return;
    }
    final doc = _doc;
    if (doc == null || i < 0 || i >= _count) return;
    if (_rendered.containsKey(i) || _rendering.contains(i)) return;
    _rendering.add(i);
    try {
      final page = await doc.getPage(i + 1);
      // 2x the points, so the page stays sharp when it is zoomed in — and never
      // more than 2400 on the long side, so a big exam page does not run the
      // renderer out of memory (that failure used to blank the whole file).
      final scale = () {
        final longest = page.width > page.height ? page.width : page.height;
        final s = longest * 2 > 2400 ? 2400 / longest : 2.0;
        return s;
      }();
      final img = await page.render(
        width: page.width * scale,
        height: page.height * scale,
        format: PdfPageImageFormat.png,
      );
      await page.close();
      if (img == null) return;
      if (!mounted) return;
      setState(() => _rendered[i] = img.bytes);
      // Keep the neighbour ready so a swipe never waits.
      _render(i + 1);
      _render(i - 1);
    } catch (_) {
      // One page that will not draw does not blank the whole document: the
      // reader shows the pages it has, and a retry at the page's own size is
      // made once before giving up on that page.
      if (!_retried.contains(i)) {
        _retried.add(i);
        _rendering.remove(i);
        try {
          final page = await doc.getPage(i + 1);
          final img = await page.render(
            width: page.width,
            height: page.height,
            format: PdfPageImageFormat.png,
          );
          await page.close();
          if (img != null && mounted) setState(() => _rendered[i] = img.bytes);
        } catch (_) {
          if (mounted && _rendered.isEmpty) setState(() => _failed = true);
        }
      } else if (mounted && _rendered.isEmpty) {
        setState(() => _failed = true);
      }
    } finally {
      _rendering.remove(i);
    }
  }

  void _go(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= _count) return;
    _page.animateToPage(next,
        duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _page.dispose();
    _plain?.dispose();
    _doc?.close();
    super.dispose();
  }

  Widget _body() {
    if (_failed) {
      // The byte count says whether the file arrived at all: a failure with
      // bytes is the viewer, a failure with zero bytes is the download.
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
                _nativeFailed
                    ? tr('مش قادر أعرض الملف على الجهاز ده')
                    : tr('تعذر عرض الملف'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 8),
            Text(
                widget.bytes.isEmpty
                    ? tr('مفيش بايتات وصلت — التحميل فشل')
                    : tr('اتحمّل ${widget.bytes.length} بايت وفشل العرض'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white38, fontSize: 12)),
          ],
        ),
      );
    }
    if (Platform.isWindows) {
      final plain = _plain ??=
          PdfController(document: PdfDocument.openData(widget.bytes));
      return PdfView(
        controller: plain,
        scrollDirection: Axis.vertical,
        backgroundDecoration: const BoxDecoration(color: Colors.black),
        onDocumentError: (Object error) {
          if (mounted) setState(() => _failed = true);
        },
      );
    }
    if (_count == 0) {
      return const Center(
          child: CircularProgressIndicator(color: Colors.white70));
    }
    return PageView.builder(
      controller: _page,
      // The zoom box reports the swipes, so the page view itself never scrolls
      // on its own; that keeps a zoomed page panning instead of flipping.
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _count,
      onPageChanged: (i) {
        setState(() => _index = i);
        _render(i);
      },
      itemBuilder: (_, i) {
        final bytes = _rendered[i];
        return ZoomBox(
          key: ValueKey(i),
          onSwipe: _go,
          child: Center(
            child: bytes == null
                ? const SizedBox(
                    width: 40,
                    height: 40,
                    child: CircularProgressIndicator(color: Colors.white70))
                : Image.memory(bytes,
                    fit: BoxFit.contain, gaplessPlayback: true),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Full screen: the viewer covers the whole page, with no top or bottom bar,
    // and carries its own close button, arrows and page counter.
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(child: _body()),
            // Always on: a lesson file with a single page still needs the two
            // words the student knows, and on a desktop window there was no
            // bottom bar at all before (Ali, 1 Jan).
            if (!_failed)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.only(bottom: 14, top: 18),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black87],
                    ),
                  ),
                  child: Row(
                    // Positions fixed left to right whatever the language: the
                    // left arrow goes forward, the right one goes back.
                    textDirection: TextDirection.ltr,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _navButton(tr('التالي'), Icons.chevron_left, _canForward,
                          () => _step(1)),
                      const SizedBox(width: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text('${_shownPage} / ${_shownCount}',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 14),
                      _navButton(tr('الرجوع'), Icons.chevron_right, _canBack,
                          () => _step(-1)),
                    ],
                  ),
                ),
              ),
            // The title sits on a dark strip: a page can be white from edge to
            // edge, and white text on it would vanish.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 56,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black87, Colors.transparent],
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 56, right: 56),
                        child: Center(
                          child: Text(widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Material(
                        color: Colors.black54,
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: tr('إغلاق'),
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Where the viewer is: the app's own pager on Android, the plugin's
  /// vertical viewer on Windows, which counts its own pages.
  int get _shownCount {
    if (Platform.isWindows) {
      final n = _plain?.pagesCount ?? 0;
      return n > 0 ? n : _count;
    }
    return _count;
  }

  int get _shownPage {
    if (Platform.isWindows) {
      final n = _plain?.page ?? 0;
      return n > 0 ? n : _index + 1;
    }
    return _index + 1;
  }

  bool get _canForward => _shownPage < _shownCount;

  bool get _canBack => _shownPage > 1;

  /// One page forward (+1) or back (-1), on whichever viewer is showing.
  void _step(int dir) {
    if (Platform.isWindows) {
      final c = _plain;
      if (c == null) return;
      if (dir > 0) {
        c.nextPage(
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      } else {
        c.previousPage(
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
      setState(() {});
      return;
    }
    _go(dir);
  }

  /// A labelled pill instead of a bare chevron: «التالي» and «الرجوع» are the
  /// two words the student already knows from the lesson viewer (Ali, 1 Jan).
  Widget _navButton(
      String label, IconData icon, bool enabled, VoidCallback onTap) {
    final color = enabled ? Colors.white : Colors.white24;
    return Material(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                      color: color, fontSize: 13, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _arrow(IconData icon, VoidCallback onTap, bool enabled) {
    return Material(
      color: Colors.black54,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon,
              color: enabled ? Colors.white : Colors.white24, size: 26),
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
