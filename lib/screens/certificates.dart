import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../pdf_export.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

/// The certificate is the platform's own certificate, reproduced 1:1 from the
/// template the website prints (same canvas, colours, fonts, texts and order).
class CertificatesView extends StatelessWidget {
  const CertificatesView({super.key});

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('شهاداتي'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          Loader(
            errorTitle: tr('مش قادر أحمّل الشهادات'),
            load: () => Api.get('/api/student/certs'),
            builder: (context, d) {
              final courses = listOf(d['courses']);
              if (courses.isEmpty) {
                return MessageView(
                  icon: '🎓',
                  title: tr('مفيش كورسات لسه'),
                  detail:
                      tr('لما تشترك في كورس هيظهر هنا، ولما تخلصه تفتح شهادته.'),
                );
              }
              return Column(
                children: [
                  for (final c in courses)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _certCard(context, mapOf(c), mapOf(d['data'])),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _certCard(
      BuildContext context, Map<String, dynamic> c, Map<String, dynamic> data) {
    final done = intOf(c['done']) ?? 0;
    final total = intOf(c['total']) ?? 0;
    final pct = intOf(c['pct']) ?? 0;
    final eligible = boolOf(c['eligible']) == true;
    return CardBox(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CertificateView(course: c, data: data),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strOf(c['title']),
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(tr('$done من $total درس · $pct%'),
              style: TextStyle(fontSize: 12, color: Theme2.muted)),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct / 100,
              minHeight: 5,
              backgroundColor: Theme2.border,
              valueColor: AlwaysStoppedAnimation(Theme2.primary),
            ),
          ),
          const SizedBox(height: 10),
          if (eligible)
            Row(
              children: [
                SizedBox(
                  height: 36,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CertificateView(course: c, data: data),
                      ),
                    ),
                    icon: const Icon(Icons.workspace_premium, size: 16),
                    label: Text(tr('فتح الشهادة')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme2.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                    ),
                  ),
                ),
              ],
            )
          else
            Text(tr('لسه ماخلصتش الكورس'),
                style: TextStyle(fontSize: 12, color: Theme2.muted)),
        ],
      ),
    );
  }
}

class CertificateView extends StatefulWidget {
  const CertificateView({super.key, required this.course, required this.data});
  final Map<String, dynamic> course;
  final Map<String, dynamic> data;

  @override
  State<CertificateView> createState() => _CertificateViewState();
}

class _CertificateViewState extends State<CertificateView> {
  final GlobalKey _certKey = GlobalKey();
  bool _sharing = false;
  bool _savingPdf = false;

  /// Where the PDF goes: the phone's own Downloads folder on a computer, and
  /// the app's shared storage folder on Android (which is what the file
  /// manager shows). Never inside the app's private cache.
  Future<Directory> _pdfFolder() async {
    if (Platform.isAndroid) {
      try {
        final ext = await getExternalStorageDirectory();
        if (ext != null) {
          final dir = Directory('${ext.path}/Masar');
          if (!dir.existsSync()) dir.createSync(recursive: true);
          return dir;
        }
      } catch (_) {}
      return getApplicationDocumentsDirectory();
    }
    try {
      final d = await getDownloadsDirectory();
      if (d != null) return d;
    } catch (_) {}
    return getApplicationDocumentsDirectory();
  }

  /// Draws the certificate, turns it into a PDF and saves it on the phone, so
  /// the student keeps a copy after the course ends.
  Future<void> _downloadPdf() async {
    setState(() => _savingPdf = true);
    try {
      final boundary =
          _certKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('no certificate');
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await imagePdf(image);
      final dir = await _pdfFolder();
      final title = strOf(widget.course['title'])
          .replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ')
          .trim();
      final stamp = DateTime.now()
          .toIso8601String()
          .substring(0, 10)
          .replaceAll('-', '');
      final file = File(
          '${dir.path}/masar-certificate-${title.isEmpty ? stamp : title}-$stamp.pdf');
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      // Ali (30 Dec): the certificate itself opens inside the app (this
      // screen); this button only keeps a copy on the phone — it never hands
      // the file to an outside app.
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('الشهادة اتحفظت في: ${file.path}'))));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(tr('تعذر حفظ الشهادة'))));
      }
    } finally {
      if (mounted) setState(() => _savingPdf = false);
    }
  }

  /// Saves the certificate as a PNG and opens the share sheet.
  Future<void> _shareCertificate() async {
    setState(() => _sharing = true);
    try {
      final boundary =
          _certKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('no certificate');
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('no image');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/masar-certificate.png');
      await file.writeAsBytes(data.buffer.asUint8List());
      await Share.shareXFiles([XFile(file.path)],
          text: tr('شهادتي من منصة علي عليان الدولية'));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('تعذر مشاركة الشهادة'))));
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final eligible = boolOf(widget.course['eligible']) == true;
    return ShellScaffold(
      title: tr('الشهادة'),
      child: ListView(
        padding: EdgeInsets.fromLTRB(12, 12, 12, 140),
        children: [
          Opacity(
            opacity: eligible ? 1 : 0.55,
            child: RepaintBoundary(
              key: _certKey,
              child: AspectRatio(
                aspectRatio: 297 / 210,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: PlatformCertificate(
                    data: widget.data,
                    courseTitle: strOf(widget.course['title']),
                    dateText: _arabicDate(DateTime.now()),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: 16),
          if (!eligible)
            CardBox(
              child: Text(
                tr('الشهادة تتفتح بعد إتمام الكورس والامتحان النهائي. دي معاينة للتصميم.'),
                style: TextStyle(fontSize: 12, height: 1.8, color: Theme2.muted),
              ),
            )
          else ...[
            PrimaryButton(
              _savingPdf ? tr('جاري التجهيز…') : tr('تنزيل الشهادة PDF'),
              onTap: _savingPdf || _sharing ? null : _downloadPdf,
              busy: _savingPdf,
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _sharing || _savingPdf ? null : _shareCertificate,
              child: Text(tr('مشاركة الشهادة كصورة')),
            ),
          ],
        ],
      ),
    );
  }
}

String _arabicDate(DateTime d) {
  final months = [
    tr('يناير'),
    tr('فبراير'),
    tr('مارس'),
    tr('أبريل'),
    tr('مايو'),
    tr('يونيو'),
    tr('يوليو'),
    tr('أغسطس'),
    tr('سبتمبر'),
    tr('أكتوبر'),
    tr('نوفمبر'),
    tr('ديسمبر'),
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

/// The platform's certificate canvas: A4 landscape, 297x210mm at 96dpi.
class PlatformCertificate extends StatelessWidget {
  const PlatformCertificate(
      {super.key,
      required this.data,
      required this.courseTitle,
      required this.dateText});
  final Map<String, dynamic> data;
  final String courseTitle;
  final String dateText;

  static const double mm = 3.7795275591;

  @override
  Widget build(BuildContext context) {
    final student = mapOf(data['student']);
    final org = strOf(data['org']).isEmpty
        ? tr('منصة علي عليان الدولية')
        : strOf(data['org']);
    // Ali's decision: the signature line reads «علي عليان». Everything else on
    // this certificate is the platform's own design, word for word.
    final signature =
        strOf(data['owner']).isNotEmpty ? strOf(data['owner']) : tr('علي عليان');

    return SizedBox(
      width: 297 * mm,
      height: 210 * mm,
      child: ClipRect(
        child: Stack(
          children: [
            Positioned.fill(
                child: Container(color: Theme2.softWarn)),
            // decorative circles
            Positioned(
              top: -40 * mm,
              left: -30 * mm,
              width: 120 * mm,
              height: 120 * mm,
              child: _circle(Theme2.secondary),
            ),
            Positioned(
              top: -25 * mm,
              left: 40 * mm,
              width: 60 * mm,
              height: 60 * mm,
              child: _circle(Theme2.accent),
            ),
            Positioned(
              bottom: -45 * mm,
              right: -30 * mm,
              width: 130 * mm,
              height: 130 * mm,
              child: _circle(Theme2.secondary),
            ),
            Positioned(
              bottom: -20 * mm,
              right: 55 * mm,
              width: 55 * mm,
              height: 55 * mm,
              child: _circle(const Color(0xFF34D399)),
            ),
            // white card with the navy frame and its hard shadow
            Positioned(
              top: 12 * mm,
              right: 12 * mm,
              bottom: 12 * mm,
              left: 12 * mm,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10 * mm),
                  border: Border.all(
                      color: Theme2.navy, width: 2 * mm),
                  boxShadow: [
                    BoxShadow(
                      color: Theme2.navy,
                      offset: Offset(4 * mm, 4 * mm),
                      blurRadius: 0,
                    ),
                  ],
                ),
              ),
            ),
            // dotted pattern inside the card
            Positioned(
              top: 12 * mm,
              right: 12 * mm,
              bottom: 12 * mm,
              left: 12 * mm,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10 * mm),
                child: CustomPaint(painter: _DotsPainter()),
              ),
            ),
            // dashed inner frame
            Positioned(
              top: 18 * mm,
              right: 18 * mm,
              bottom: 18 * mm,
              left: 18 * mm,
              child: CustomPaint(
                painter: _DashPainter(
                    color: Theme2.secondary, width: 0.7 * mm),
              ),
            ),
            // the teacher, full height on the left
            Positioned(
              top: 0,
              left: 0,
              bottom: 0,
              child: Image.asset('assets/cert_teacher.png',
                  fit: BoxFit.contain, alignment: Alignment.topLeft),
            ),
            // the text column
            Positioned(
              top: 26 * mm,
              right: 24 * mm,
              bottom: 24 * mm,
              left: 112 * mm,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    children: [
                      Text(org,
                          style: TextStyle(
                              fontFamily: 'CertRK',
                              fontSize: 19,
                              color: Theme2.secondary)),
                    ],
                  ),
                  Text(tr('شهادة إتمام'),
                      style: TextStyle(
                          fontFamily: 'CertAR',
                          fontSize: 72,
                          height: 1.2,
                          color: Theme2.primary)),
                  Container(
                    padding: EdgeInsets.symmetric(
                        horizontal: 10 * mm, vertical: 2 * mm),
                    decoration: BoxDecoration(
                      color: Theme2.navy,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(tr('نفخر بك ونتمنى لك التفوق دائمًا'),
                        style: TextStyle(
                            fontSize: 21, color: Theme2.softWarn)),
                  ),
                  Text(tr('تمنح $org هذه الشهادة للطالب/ــة'),
                      style: TextStyle(
                          fontSize: 22, color: Theme2.muted)),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 12 * mm),
                    decoration: BoxDecoration(
                      border: Border(
                          bottom: BorderSide(
                              color: Theme2.accent, width: 1.2 * mm)),
                    ),
                    child: Text(strOf(student['name']),
                        style: TextStyle(
                            fontFamily: 'CertAR',
                            fontSize: 60,
                            height: 1.5,
                            color: Theme2.navy)),
                  ),
                  Text(tr('لإتمامه كورس'),
                      style: TextStyle(
                          fontSize: 22, color: Theme2.muted)),
                  Text(courseTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontFamily: 'CertRK',
                          fontSize: 33,
                          color: Theme2.primary)),
                  SizedBox(
                    width: double.infinity,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        SizedBox(
                          width: 60 * mm,
                          child: Column(
                            children: [
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.only(bottom: 2),
                                decoration: BoxDecoration(
                                  border: Border(
                                      bottom: BorderSide(
                                          color: Theme2.navy,
                                          width: 0.5 * mm)),
                                ),
                                child: Text(dateText,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontFamily: 'CertRK',
                                        fontSize: 19,
                                        color: Theme2.navy)),
                              ),
                              const SizedBox(height: 3),
                              Text(tr('التاريخ'),
                                  style: TextStyle(
                                      fontSize: 16,
                                      color: Theme2.muted)),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 30 * mm,
                          height: 34 * mm,
                          child: Stack(
                            alignment: Alignment.topCenter,
                            children: [
                              Positioned(
                                bottom: 0,
                                left: 8 * mm,
                                child: Transform.rotate(
                                  angle: 12 * math.pi / 180,
                                  child: Container(
                                      width: 9 * mm,
                                      height: 16 * mm,
                                      color: Theme2.primary),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 8 * mm,
                                child: Transform.rotate(
                                  angle: -12 * math.pi / 180,
                                  child: Container(
                                      width: 9 * mm,
                                      height: 16 * mm,
                                      color: Theme2.primary),
                                ),
                              ),
                              Positioned(
                                top: 0,
                                left: 3 * mm,
                                child: Container(
                                  width: 24 * mm,
                                  height: 24 * mm,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Theme2.accent,
                                    border: Border.all(
                                        color: Theme2.navy,
                                        width: 1.2 * mm),
                                  ),
                                  child: ClipOval(
                                    child: Image.asset('assets/cert_logo.jpg',
                                        fit: BoxFit.cover),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 60 * mm,
                          child: Column(
                            children: [
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.only(bottom: 2),
                                decoration: BoxDecoration(
                                  border: Border(
                                      bottom: BorderSide(
                                          color: Theme2.navy,
                                          width: 0.5 * mm)),
                                ),
                                child: Text(signature,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontFamily: 'CertAR',
                                        fontSize: 28,
                                        color: Theme2.navy)),
                              ),
                              const SizedBox(height: 3),
                              Text(tr('مدرس المناهج الدولية'),
                                  style: TextStyle(
                                      fontSize: 16,
                                      color: Theme2.muted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _circle(Color color) =>
      DecoratedBox(decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}

/// The three dot grids the platform lays over the card.
class _DotsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    void grid(Color c, double step, Offset origin) {
      final p = Paint()..color = c.withOpacity(0.28);
      for (double y = origin.dy; y < size.height; y += step) {
        for (double x = origin.dx; x < size.width; x += step) {
          canvas.drawCircle(Offset(x, y), 2, p);
        }
      }
    }

    grid(Theme2.secondary, 46, const Offset(6, 9));
    grid(Theme2.accent, 62, const Offset(21, 30));
    grid(Theme2.secondary, 38, const Offset(14, 3));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The pink dashed inner frame.
class _DashPainter extends CustomPainter {
  _DashPainter({required this.color, required this.width});
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
        Offset.zero & size, const Radius.circular(7 * 3.7795275591));
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      const dash = 8.0;
      const gap = 6.0;
      while (d < metric.length) {
        final end = math.min(d + dash, metric.length);
        canvas.drawPath(metric.extractPath(d, end), paint);
        d = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
