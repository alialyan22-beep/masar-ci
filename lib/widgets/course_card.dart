import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import '../i18n.dart';

/// The platform's own course card, drawn from the course fields exactly like
/// app-alielian.com/autocard.js does it: a 3:2 card on the preset background,
/// a white grade pill with the graduation cap, the title, the subject with its
/// underline, the teacher name in Aref Ruqaa and the cut-out photo bottom-right.
///
/// Everything is sized in "card units": 1 unit = 1% of the card width, which is
/// what the platform's CSS calls 1cqw.
class MasarCourseCard extends StatelessWidget {
  const MasarCourseCard(
      {super.key,
      required this.course,
      this.yearName = '',
      this.cacheWidth,
      this.ratio = 3 / 2,
      this.pictureAlign = Alignment.center});

  /// The picture's width/height. «كورساتي» uses a flatter one so two cards fit
  /// on a screen (Ali, 28 Dec).
  final double ratio;

  /// Where the picture sits when that ratio crops it.
  final Alignment pictureAlign;

  final Map<String, dynamic> course;

  /// Decode width for the course picture: a small list thumbnail does not need
  /// the full-size file in memory.
  final int? cacheWidth;

  /// Used for the pill when the course has no cardBadge, like the platform's
  /// `c.cardBadge || ctx.year`.
  final String yearName;

  /// autocard.js PRE: name -> [label, c1, c2, background].
  static Map<String, List<String>> get _presets => {
    'peach': [tr('خوخي'), '#ea580c', '#fdba74', '#FBF1F2'],
    'red': [tr('أحمر'), '#6c1e4a', '#d71e48', '#EE9EB0'],
    'blue': [tr('أزرق'), '#1e3a8a', '#2f7bf0', '#8BB5F7'],
    'green': [tr('أخضر'), '#14532d', '#22a559', '#6FC593'],
    'purple': [tr('بنفسجي'), '#4c1d95', '#a24ee8', '#CFA3F3'],
    'orange': [tr('برتقالي'), '#9a3412', '#fbbf24', '#FBBF24'],
    'teal': [tr('تركواز'), '#134e4a', '#14b8a6', '#45C7B9'],
    'dark': [tr('داكن'), '#111827', '#4b5563', '#B0B4BA'],
    'sky': [tr('سماوي'), '#0284c7', '#7dd3fc', '#7DD3FC'],
    'pink': [tr('وردي'), '#db2777', '#f9a8d4', '#F9A8D4'],
    'gold': [tr('ذهبي'), '#d97706', '#fcd34d', '#FCD34D'],
    'mint': [tr('نعناعي'), '#059669', '#6ee7b7', '#6EE7B7'],
    'lavender': [tr('لافندر'), '#7c3aed', '#c4b5fd', '#C4B5FD'],
    'lime': [tr('ليموني'), '#65a30d', '#bef264', '#BEF264'],
    'aqua': [tr('أكوا'), '#0891b2', '#67e8f9', '#67E8F9'],
  };

  static String _defTeacher = tr('علي عليان');
  static String _defDesc = tr('مدرس المناهج الدولية');
  static String _defSubject = tr('اللغة العربية');
  static const String _defImg = '/img/teacher-ali.webp';

  static const Color _ink = Color(0xFF1D1A4A);
  static const Color _subject = Color(0xFF6B2410);
  static const Color _rule = Color(0xFF9A3412);
  static const Color _desc = Color(0xFF494358);

  static final RegExp _hex = RegExp(r'^#[0-9a-fA-F]{6}$');

  /// colors(c) from autocard.js: a custom pair wins, otherwise the preset, and
  /// anything unknown falls back to peach.
  List<String> _colors() {
    final preset = strOf(course['cardPreset']);
    final c1 = strOf(course['cardC1']);
    final c2 = strOf(course['cardC2']);
    if (preset == 'custom' && _hex.hasMatch(c1) && _hex.hasMatch(c2)) {
      return [c1, c2, '#FBF1F2'];
    }
    final p = _presets[preset] ?? _presets['peach']!;
    return [p[1], p[2], p[3]];
  }

  String get _title {
    final t = strOf(course['cardTitle']).isNotEmpty
        ? strOf(course['cardTitle'])
        : strOf(course['title']);
    return t.replaceAll('\u0640', '');
  }

  String get _badge {
    final b = strOf(course['cardBadge']);
    return b.isNotEmpty ? b : yearName;
  }

  @override
  Widget build(BuildContext context) {
    // The platform's own course picture, exactly as the API gives it. The
    // drawn card below is only for a course that has no picture at all.
    if (strOf(course['image']).isNotEmpty) {
      return AspectRatio(
        aspectRatio: ratio,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: RemoteImage(strOf(course['image']),
              height: double.infinity,
              fit: BoxFit.cover,
              align: pictureAlign,
              cacheWidth: cacheWidth),
        ),
      );
    }
    final colors = _colors();
    final bg = _parse(colors[2], Theme2.softBrand);
    return AspectRatio(
      aspectRatio: 3 / 2,
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        final u = w / 100; // 1cqw
        final photo = strOf(course['cardTeacherImg']).isNotEmpty
            ? strOf(course['cardTeacherImg'])
            : _defImg;
        final teacher = strOf(course['cardTeacher']).isNotEmpty
            ? strOf(course['cardTeacher'])
            : _defTeacher;
        final desc = strOf(course['cardTeacherDesc']).isNotEmpty
            ? strOf(course['cardTeacherDesc'])
            : _defDesc;
        final subject = strOf(course['cardSubject']).isNotEmpty
            ? strOf(course['cardSubject'])
            : _defSubject;
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
          color: bg,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              // .ac-photo: right/bottom, 43.2% x 83.2%, contain, bottom-right.
              Positioned(
                right: 0,
                bottom: 0,
                width: 43.2 * u,
                height: 83.2 * u,
                child: Image.network(
                  Api.abs(photo),
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomRight,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
              // .ac-title: left column, 62% wide, centred on 26.3u.
              Positioned(
                left: 0,
                width: 62 * u,
                top: 26.3 * u - 5 * u,
                height: 10 * u,
                child: Center(
                  child: _fit(
                    Text(
                      _title,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 7 * u,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                    maxWidth: 62 * u,
                  ),
                ),
              ),
              // .ac-sub: 49.7% wide, right aligned, with the 6.2u rule under it.
              Positioned(
                left: 0,
                width: 49.7 * u,
                top: 35.5 * u - 4 * u,
                height: 8 * u,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 49.7 * u),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(subject,
                              maxLines: 1,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 3.4 * u,
                                height: 1,
                                fontWeight: FontWeight.w700,
                                color: _subject,
                              )),
                        ),
                      ),
                      SizedBox(height: 0.9 * u),
                      Container(
                        width: 6.2 * u,
                        height: 0.55 * u < 1.2 ? 1.2 : 0.55 * u,
                        decoration: BoxDecoration(
                          color: _rule,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                    ),
                  ),
                ),
              ),
              // .ac-name b: teacher, Aref Ruqaa, centred on 44.5u.
              Positioned(
                left: 0,
                width: 62 * u,
                top: 44.5 * u - 7 * u,
                height: 14 * u,
                child: Center(
                  child: _fit(
                    Text(teacher,
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Ruqaa',
                          fontSize: 8.1 * u,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          color: _ink,
                        )),
                    maxWidth: 62 * u,
                  ),
                ),
              ),
              // .ac-name i: the line under the name, centred on 53u.
              Positioned(
                left: 0,
                width: 62 * u,
                top: 53 * u - 3 * u,
                height: 6 * u,
                child: Center(
                  child: _fit(
                    Text(desc,
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 1.9 * u,
                          height: 1,
                          fontWeight: FontWeight.w600,
                          color: _desc,
                        )),
                    maxWidth: 62 * u,
                  ),
                ),
              ),
              // .ac-pill: white, centred at 31u from the left, 11u from the top.
              if (_badge.isNotEmpty)
                Positioned(
                  left: 0,
                  width: 62 * u,
                  top: 11 * u,
                  height: 7.3 * u,
                  child: Center(
                    child: Container(
                      height: 7.3 * u,
                      constraints: BoxConstraints(minWidth: 16.3 * u),
                      padding: EdgeInsets.symmetric(horizontal: 5.5 * u),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(99),
                        boxShadow: [
                          BoxShadow(
                            color: _ink.withOpacity(.10),
                            blurRadius: 2.4 * u,
                            offset: Offset(0, 1.1 * u),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.school, size: 4.2 * u, color: _ink),
                          SizedBox(width: 1.4 * u),
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: 40 * u),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(_badge,
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 3.6 * u,
                                    height: 1,
                                    fontWeight: FontWeight.w800,
                                    color: _ink,
                                  )),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          ),
        );
      }),
    );
  }

  /// The platform shrinks a line that does not fit (`fit()`), so nothing is
  /// ever clipped or wrapped onto a second line.
  Widget _fit(Widget child, {required double maxWidth}) => SizedBox(
        width: maxWidth,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.center,
          child: child,
        ),
      );

  static Color _parse(String hex, Color fallback) {
    if (!_hex.hasMatch(hex)) return fallback;
    final v = int.parse(hex.substring(1), radix: 16);
    return Color(0xFF000000 | v);
  }
}

/// A course in a list: the platform card, then the title and whatever the
/// screen wants under it (price, description, the «مشترك» state).
class MasarCourseTile extends StatelessWidget {
  const MasarCourseTile({
    super.key,
    required this.course,
    this.onTap,
    this.info,
    this.yearName = '',
  });

  final Map<String, dynamic> course;
  final VoidCallback? onTap;
  final Widget? info;
  final String yearName;

  @override
  Widget build(BuildContext context) {
    final title = strOf(course['title']).isNotEmpty
        ? strOf(course['title'])
        : strOf(course['cardTitle']);
    return CardBox(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MasarCourseCard(course: course, yearName: yearName),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    if (info != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: info,
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left, size: 18, color: Theme2.muted),
            ],
          ),
        ],
      ),
    );
  }
}
