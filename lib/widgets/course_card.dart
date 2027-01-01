import 'package:flutter/material.dart';

import '../i18n.dart';
import '../ui.dart';
import 'auto_card.dart';

/// The platform's own course card. The old drawn card (preset colours, the
/// teacher's photo riding over the title, the 3:2 autocard.js layout) is gone
/// from the source (Ali, 29 Dec): the picture the platform sends is the card,
/// and a course without one gets the current plain card below: the badge on
/// top, the title, then the subject and the teacher's name as text.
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
      this.pictureAlign = Alignment.center,
      this.onDetails,
      this.onPrimary,
      this.showButtons = true,
      this.subjectName = ''});

  /// The picture's width/height. «كورساتي» uses a flatter one so two cards fit
  /// on a screen (Ali, 28 Dec).
  final double ratio;

  /// Where the picture sits when that ratio crops it.
  final Alignment pictureAlign;

  final Map<String, dynamic> course;

  /// «تفاصيل الكورس» and the card's own call to action, the same two the
  /// platform puts under every card.
  final VoidCallback? onDetails;
  final VoidCallback? onPrimary;

  /// The two buttons are drawn on the full-size card only; a small list
  /// thumbnail has no room for them.
  final bool showButtons;

  /// The subject's name from the platform's lookups; the course payload itself
  /// carries only its id.
  final String subjectName;

  /// Decode width for the course picture: a small list thumbnail does not need
  /// the full-size file in memory.
  final int? cacheWidth;

  /// Used for the pill when the course has no cardBadge, like the platform's
  /// `c.cardBadge || ctx.year`.
  final String yearName;

  /// The grey pills under the title: the subject and the year, the same two the
  /// platform prints there.
  Widget _cardPill(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: const Color(0xFF334155)),
            const SizedBox(width: 5),
            // A long subject name must ellipsize inside the pill instead of
            // pushing the row past the card edge (seen in a 117px thumbnail).
            Flexible(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF334155))),
            ),
          ],
        ),
      );

  /// «اسأل عن الاشتراك» and «قراءة المزيد», the two buttons under a card.
  /// Ali (30 Dec): a paid course never shows a buy button inside the app.
  Widget _cardButtons({required bool free}) {
    final enrolled = course['enrolled'] == true;
    final label = enrolled
        ? 'ابدأ الكورس الآن'
        : (free ? 'مجاني' : 'اسأل عن الاشتراك');
    return Container(
      color: Theme2.card,
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 9),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: onDetails,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 6),
                side: BorderSide(color: Theme2.border),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(tr('قراءة المزيد'),
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Theme2.navy)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ElevatedButton(
              onPressed: onPrimary,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 6),
                elevation: 0,
                backgroundColor: Theme2.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(tr(label),
                  style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Ali (1 Jan): a course without an uploaded picture gets the platform's
    // own automatic card, element for element from `autocard.js` — not a card
    // drawn here.
    if (strOf(course['image']).isEmpty) {
      // The platform's rendered card picture first; the drawn `.ac` card is
      // the fallback when that picture cannot be loaded.
      return PlatformCardImage(
          course: course, yearName: yearName, cacheWidth: cacheWidth);
    }
    // The platform's own course picture, exactly as the API gives it.
    if (strOf(course['image']).isNotEmpty) {
      // The platform's own card, top to bottom: the picture with its badge, the
      // title, the subject and year pills, the description, the count line, the
      // price, then «شراء الآن» and «قراءة المزيد» (Ali, 31 Dec).
      final title = strOf(course['cardTitle']).isNotEmpty
          ? strOf(course['cardTitle'])
          : strOf(course['title']);
      final subject = strOf(course['cardSubject']).isNotEmpty
          ? strOf(course['cardSubject'])
          : subjectName;
      final desc = strOf(course['description']);
      final countLine = strOf(course['cardCount']);
      final price = numOf(course['price']) ?? 0;
      final free = course['isFree'] == true || price <= 0;
      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: ratio,
                  child: RemoteImage(strOf(course['image']),
                      height: double.infinity,
                      fit: BoxFit.cover,
                      align: pictureAlign,
                      cacheWidth: cacheWidth),
                ),
                // The grade badge is already drawn inside the platform's own
                // card picture; our overlay doubled it, so it is gone (Ali, 31 Dec).
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          height: 1.35,
                          color: Color(0xFF1E1B4B))),
                  // The pills are for the full-size card; in a small list
                  // thumbnail there is no room for them (they overflowed).
                  if (showButtons &&
                      (subject.isNotEmpty || yearName.isNotEmpty)) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        // The platform reads right to left: subject first.
                        if (yearName.isNotEmpty)
                          _cardPill(Icons.school, yearName),
                        if (subject.isNotEmpty)
                          _cardPill(Icons.bookmark, subject),
                      ],
                    ),
                  ],
                  if (desc.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(desc,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.5,
                            color: Color(0xFF6B7280))),
                  ],
                  if (countLine.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(countLine,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFB0203F))),
                  ],
                  if (showButtons) ...[
                    const SizedBox(height: 10),
                    _cardButtons(free: free),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }
    // No picture from the platform: the platform's own generated card
    // (autocard.js), drawn from the course fields exactly as its site does -
    // the preset gradient, the badge pill, the title, the teacher's cut-out
    // photo, the subject and the teacher's name (Ali, 1 Jan).
    return _autoCard();
  }

  /// The platform's presets, straight from its own autocard.js.
  static const Map<String, List<String>> _presets = {
    'peach': ['#ea580c', '#fdba74'],
    'red': ['#6c1e4a', '#d71e48'],
    'blue': ['#1e3a8a', '#2f7bf0'],
    'green': ['#14532d', '#22a559'],
    'purple': ['#4c1d95', '#a24ee8'],
    'orange': ['#9a3412', '#fbbf24'],
    'teal': ['#134e4a', '#14b8a6'],
    'dark': ['#111827', '#4b5563'],
    'sky': ['#0284c7', '#7dd3fc'],
    'pink': ['#db2777', '#f9a8d4'],
    'gold': ['#d97706', '#fcd34d'],
    'mint': ['#059669', '#6ee7b7'],
    'lavender': ['#7c3aed', '#c4b5fd'],
    'lime': ['#65a30d', '#bef264'],
    'aqua': ['#0891b2', '#67e8f9'],
  };

  static Color? _hex(dynamic v) {
    final t = strOf(v).trim();
    if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(t)) return null;
    return Color(int.parse('FF${t.substring(1)}', radix: 16));
  }

  Widget _autoCard() {
    final preset =
        _presets[strOf(course['cardPreset']).trim().toLowerCase()] ??
            _presets['peach']!;
    final c1 = _hex(course['cardC1']) ?? _hex(preset[0])!;
    final c2 = _hex(course['cardC2']) ?? _hex(preset[1])!;
    final badge = strOf(course['cardBadge']).isNotEmpty
        ? strOf(course['cardBadge'])
        : yearName;
    final title = strOf(course['cardTitle']).isNotEmpty
        ? strOf(course['cardTitle'])
        : strOf(course['title']);
    final subject = strOf(course['cardSubject']).isNotEmpty
        ? strOf(course['cardSubject'])
        : strOf(course['subject']);
    final teacher = strOf(course['cardTeacher']).isNotEmpty
        ? strOf(course['cardTeacher'])
        : strOf(course['teacher']);
    final desc = strOf(course['cardTeacherDesc']);
    final photo = strOf(course['cardTeacherImg']).isNotEmpty
        ? strOf(course['cardTeacherImg'])
        : '/img/teacher-ali-cut.webp';
    return AspectRatio(
      aspectRatio: ratio <= 0 ? 1 : ratio,
      child: Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [c1, c2],
          ),
        ),
        child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth;
          // The platform sizes everything in cqw (1% of the card width).
          final badgeFs = (w * 0.036).clamp(9.0, 15.0);
          final titleFs = (w * 0.072).clamp(13.0, 26.0);
          final subFs = (w * 0.034).clamp(9.0, 14.0);
          final nameFs = (w * 0.034).clamp(9.5, 15.0);
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (badge.isNotEmpty)
                Container(
                  margin: EdgeInsets.only(top: w * 0.04),
                  padding: EdgeInsets.symmetric(
                      horizontal: w * 0.035, vertical: w * 0.012),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(40),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.school,
                          size: badgeFs + 1, color: const Color(0xFF1E1B4B)),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(badge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: badgeFs,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF1E1B4B))),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: w * 0.05),
                child: Text(title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: titleFs,
                        height: 1.15,
                        fontWeight: FontWeight.w900,
                        color: Colors.white)),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: w * 0.02),
                  child: RemoteImage(photo,
                      height: double.infinity,
                      fit: BoxFit.contain,
                      cacheWidth: 640),
                ),
              ),
              if (subject.isNotEmpty)
                Text(subject,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: subFs,
                        fontWeight: FontWeight.w800,
                        color: Colors.white)),
              if (teacher.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(top: w * 0.01),
                  child: Text(teacher,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: nameFs,
                          fontWeight: FontWeight.w900,
                          color: Colors.white)),
                ),
              if (desc.isNotEmpty && w > 180)
                Padding(
                  padding: EdgeInsets.only(bottom: w * 0.035, top: 2),
                  child: Text(desc,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: (w * 0.026).clamp(8.0, 11.5),
                          color: Colors.white70)),
                )
              else
                SizedBox(height: w * 0.04),
            ],
          );
        }),
      ),
    );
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
          MasarCourseCard(
            course: course,
            yearName: yearName,
            onDetails: onTap,
            onPrimary: onTap,
          ),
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
