import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';

/// The platform's automatic course card, element by element from the `.ac`
/// block in `autocard.js`: the same pieces, the same numbers, the same
/// colours. Every size there is written in `cqw` (1% of the card's own width),
/// so here each one is read as a percentage of the card's width — that is what
/// makes the app's card and the platform's card the same card.
///
/// Nothing is designed here: every value below is copied from the platform's
/// CSS, and the data (badge, title, subject, teacher, photo, colours) comes
/// from the API, so a change on the platform shows up without a new build.
class PlatformCourseCard extends StatelessWidget {
  const PlatformCourseCard({
    super.key,
    required this.course,
    this.yearName = '',
    this.cacheWidth,
  });

  final Map<String, dynamic> course;
  final String yearName;
  final int? cacheWidth;

  /// The platform's own palette (`.ac` and its children).
  static const Color _navy = Color(0xFF1D1A4A);
  static const Color _subInk = Color(0xFF6B2410);
  static const Color _subBar = Color(0xFF9A3412);
  static const Color _descInk = Color(0xFF494358);
  static const String _teacherFallback = 'علي عليان';
  static const String _descFallback = 'مدرس المناهج الدولية';
  static const String _subjectFallback = 'اللغة العربية';

  String _s(String key) => '${course[key] ?? ''}'.trim();

  @override
  Widget build(BuildContext context) {
    // Ali (2 Jan): the drawn card is the stand-in for the platform's own card
    // picture, so it uses the same light face every other card has. A course
    // whose palette is dark used to come out as a dark card with an unreadable
    // badge next to white ones.
    final cbg = Theme2.tint;
    // `badge = c.cardBadge || ctx.year` — the panel's badge, then the year.
    final badge = _s('cardBadge').isNotEmpty ? _s('cardBadge') : yearName;
    // `String(c.cardTitle || c.title).replace(/\u0640/g, '')` — the platform
    // drops the tatweel from the card's title.
    final rawTitle = _s('cardTitle').isNotEmpty ? _s('cardTitle') : _s('title');
    final title = rawTitle.replaceAll('\u0640', '');
    final subject = _s('cardSubject').isNotEmpty
        ? _s('cardSubject')
        : _subjectFallback;
    final teacher =
        _s('cardTeacher').isNotEmpty ? _s('cardTeacher') : _teacherFallback;
    final desc =
        _s('cardTeacherDesc').isNotEmpty ? _s('cardTeacherDesc') : _descFallback;
    final photo = _s('cardTeacherImg');

    return LayoutBuilder(builder: (context, cons) {
      final w = cons.maxWidth;
      final h = w * 2 / 3; // aspect-ratio: 3/2
      double u(double cqw) => w * cqw / 100;
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: w,
          height: h,
          color: cbg,
          child: Stack(
            children: [
              // .ac-photo — bottom right, 43.2% × 83.2%, shown whole.
              if (photo.isNotEmpty)
                Positioned(
                  right: 0,
                  bottom: 0,
                  width: u(43.2),
                  height: u(83.2),
                  child: RemoteImage(photo,
                      height: u(83.2),
                      width: u(43.2),
                      corner: 0,
                      fit: BoxFit.contain,
                      align: Alignment.bottomRight,
                      cacheWidth: cacheWidth),
                ),
              // .ac-title — left 0, width 62%, centred at 26.3cqw.
              _centered(
                left: 0,
                top: u(26.3),
                width: u(62),
                height: u(7) * 1.4,
                child: _fit(
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: u(7),
                      fontWeight: FontWeight.w800,
                      height: 1,
                      color: _navy,
                    ),
                  ),
                  maxWidth: u(62),
                  maxHeight: u(7) * 1.4,
                ),
              ),
              // .ac-sub — left 0, width 49.7%, centred at 35.5cqw, with the
              // little bar under it (::after).
              _centered(
                left: 0,
                top: u(35.5),
                width: u(49.7),
                height: u(3.4) * 1.4 + u(0.9) + u(0.55),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _fit(
                      Text(
                        subject,
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: u(3.4),
                          fontWeight: FontWeight.w700,
                          height: 1,
                          color: _subInk,
                        ),
                      ),
                      maxWidth: u(49.7),
                      maxHeight: u(3.4) * 1.4,
                    ),
                    SizedBox(height: u(0.9)),
                    Container(
                      width: u(6.2),
                      height: u(0.55),
                      decoration: BoxDecoration(
                        color: _subBar,
                        borderRadius: BorderRadius.circular(u(0.28)),
                      ),
                    ),
                  ],
                ),
              ),
              // .ac-name b — the teacher's name, left 0, width 62%, at 44.5cqw.
              _centered(
                left: 0,
                top: u(44.5),
                width: u(62),
                height: u(8.1) * 1.3,
                child: _fit(
                  Text(
                    teacher,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Ruqaa',
                      fontSize: u(8.1),
                      fontWeight: FontWeight.w700,
                      height: 1,
                      color: _navy,
                    ),
                  ),
                  maxWidth: u(62),
                  maxHeight: u(8.1) * 1.3,
                ),
              ),
              // .ac-name i — the line under the name, at 53cqw.
              _centered(
                left: 0,
                top: u(53),
                width: u(62),
                height: u(1.9) * 1.5,
                child: _fit(
                  Text(
                    desc,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: u(1.9),
                      fontWeight: FontWeight.w600,
                      height: 1,
                      color: _descInk,
                    ),
                  ),
                  maxWidth: u(62),
                  maxHeight: u(1.9) * 1.5,
                ),
              ),
              // .ac-pill — its centre sits at 31% from the left, 11cqw down.
              if (badge.isNotEmpty)
                Positioned(
                  top: u(11),
                  left: 0,
                  right: 0,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      // CSS `left: 31%` is the physical left edge, so this
                      // padding is not direction-aware.
                      padding: EdgeInsets.only(left: u(31)),
                      child: FractionalTranslation(
                        translation: const Offset(-0.5, 0),
                        child: Container(
                          height: u(7.3),
                          constraints: BoxConstraints(minWidth: u(16.3)),
                          padding: EdgeInsets.symmetric(horizontal: u(5.5)),
                          decoration: BoxDecoration(
                            color: Theme2.card,
                            borderRadius: BorderRadius.circular(u(3.7)),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0x1A1D1A4A),
                                blurRadius: u(2.4),
                                offset: Offset(0, u(1.1)),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // The cap icon comes first in the platform's
                              // markup, so it sits on the right in Arabic.
                              Icon(Icons.school, size: u(4.2), color: _navy),
                              SizedBox(width: u(1.4)),
                              _fit(
                                Text(
                                  badge,
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: u(3.6),
                                    fontWeight: FontWeight.w800,
                                    height: 1,
                                    color: _navy,
                                  ),
                                ),
                                maxWidth: u(24),
                                maxHeight: u(4.6),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  /// A child pinned to `left`/`width` and centred on `top` — the platform's
  /// `position:absolute; top:Xcqw; transform:translateY(-50%)`.
  Widget _centered(
      {required double left,
      required double top,
      required double width,
      required double height,
      required Widget child}) {
    // `top` is the line's centre (the platform's translateY(-50%)), so the box
    // starts half its own height above it.
    return Positioned(
      left: left,
      width: width,
      height: height,
      top: top - height / 2,
      child: child,
    );
  }

  /// `.ac-fit`: the platform shrinks a long line to fit its box instead of
  /// cutting it.
  Widget _fit(Widget child, {required double maxWidth, required double maxHeight}) {
    return SizedBox(
      width: maxWidth,
      height: maxHeight,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.center,
        child: child,
      ),
    );
  }
}

Color? _hex(String v) {
  final s = v.trim();
  if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(s)) return null;
  final n = int.tryParse(s.substring(1), radix: 16);
  if (n == null) return null;
  return Color(0xFF000000 | n);
}

/// `colors()` from the platform's autocard.js: the course's own two colours
/// are used **only** when the panel chose the «custom» preset and both are
/// valid hex; otherwise the preset's three colours apply. Returns
/// `[c1, c2, cbg]`.
List<String> courseCardColors(Map<String, dynamic> course) {
  final preset = '${course['cardPreset'] ?? ''}'.trim();
  final c1 = '${course['cardC1'] ?? ''}'.trim();
  final c2 = '${course['cardC2'] ?? ''}'.trim();
  final hex = RegExp(r'^#[0-9a-fA-F]{6}$');
  if (preset == 'custom' && hex.hasMatch(c1) && hex.hasMatch(c2)) {
    // The platform leaves the background empty for a custom card, and its CSS
    // falls back to #FBF1F2.
    return [c1, c2, '#FBF1F2'];
  }
  final row = Api.cardPresets[preset] ?? Api.cardPresets['peach'];
  if (row == null) return const ['#ea580c', '#fdba74', '#FBF1F2'];
  return row;
}


/// The card image the platform renders for a course (`/card/:id.png` and the
/// like), shown exactly as it comes: 3:2, nothing drawn over it. The drawn
/// `.ac` card underneath is the fallback, so a course always has a card even
/// when the picture cannot be fetched.
///
/// The address comes from the platform, never from a guess here: the course's
/// own `cardImage` / `cardImageUrl` / `cardPng` field, or a template in the
/// app block (`cardImage` with `{id}` in it). While neither is sent, the drawn
/// card is what shows.
class PlatformCardImage extends StatefulWidget {
  const PlatformCardImage({
    super.key,
    required this.course,
    this.yearName = '',
    this.cacheWidth,
    this.fallback,
  });

  final Map<String, dynamic> course;
  final String yearName;
  final int? cacheWidth;

  /// What to show when the picture cannot be had: a book passes its own drawn
  /// card, a course gets the platform's `.ac` card.
  final Widget? fallback;

  @override
  State<PlatformCardImage> createState() => _PlatformCardImageState();
}

class _PlatformCardImageState extends State<PlatformCardImage> {
  Uint8List? _bytes;
  bool _failed = false;

  /// The course's own `cardImage` (the platform sends `/card/:id.png?v=…`),
  /// or the base the platform publishes in `app-config` (`cardImageBase`).
  /// Nothing is guessed here: no address from the platform, no picture.
  String _url() {
    final own = '${widget.course['cardImage'] ?? ''}'.trim();
    if (own.isNotEmpty) return own;
    final base =
        '${Api.appSettings['cardImageBase'] ?? Api.settings['cardImageBase'] ?? ''}'
            .trim();
    final id = '${widget.course['id'] ?? ''}'.trim();
    if (base.isNotEmpty && id.isNotEmpty) {
      return base.endsWith('/') ? '$base$id.png' : '$base/$id.png';
    }
    return '';
  }

  /// The platform's own proportions for this kind of card.
  ///
  /// The platform sends `cardAspect` as **height ÷ width** (0.6667 for a 3:2
  /// course card, 1.1118 for a taller book card), while Flutter's AspectRatio
  /// takes width ÷ height — so the value is inverted here. Reading it straight
  /// made the box 1.5× too tall with white space above and below the picture
  /// (Ali, 1 Jan).
  double _aspect() => cardAspectOf(widget.course);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant PlatformCardImage old) {
    super.didUpdateWidget(old);
    if ('${old.course['id']}' != '${widget.course['id']}' ||
        '${old.course['cardImage']}' != '${widget.course['cardImage']}') {
      _bytes = null;
      _failed = false;
      _load();
    }
  }

  Future<void> _load() async {
    final url = _url();
    if (url.isEmpty) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    try {
      final bytes = await Api.downloadImage(url);
      if (!mounted) return;
      if (bytes == null || bytes.isEmpty) {
        setState(() => _failed = true);
        return;
      }
      setState(() => _bytes = bytes);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _bytes;
    if (b != null) {
      // The platform's own card picture, whole, with nothing drawn on it.
      return AspectRatio(
        aspectRatio: _aspect(),
        child: Image.memory(b,
            // The box already has the platform's own proportions, so the
            // picture fills it exactly — nothing white above or below.
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium),
      );
    }
    // Still loading, or the picture failed: the drawn card stands in.
    return widget.fallback ??
        PlatformCourseCard(
            course: widget.course,
            yearName: widget.yearName,
            cacheWidth: widget.cacheWidth);
  }
}


/// The card's own proportions as Flutter wants them (width ÷ height), from the
/// platform's `cardAspect` (height ÷ width). 3:2 when the platform sends none.
double cardAspectOf(Map<String, dynamic> course) {
  final v = course['cardAspect'] ??
      Api.appSettings['cardAspect'] ??
      Api.settings['cardAspect'];
  final n = double.tryParse('${v ?? ''}'.trim()) ?? 0;
  if (n <= 0.1 || n > 10) return 3 / 2;
  return 1 / n;
}
