import 'package:flutter/material.dart';

import '../i18n.dart';
import '../ui.dart';

/// The platform's own course card. The old drawn card (preset colours, the
/// teacher's photo riding over the title, the 3:2 autocard.js layout) is gone
/// from the source (Ali, 29 Dec): the picture the platform sends is the card,
/// and a course without one gets the current plain card below: the badge on
/// top, the title, then the subject and the teacher's name as text.
///
/// Everything is sized in "card units": 1 unit = 1% of the card width, which is
/// what the platform's CSS calls 1cqw.
/// The little white labels the platform puts on the course panel: the year
/// with a cap icon and the subject with a bookmark.
Widget _cardLabel(IconData icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 11, color: Colors.white),
        const SizedBox(width: 3),
        Text(text,
            style: const TextStyle(
                color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
      ],
    );

/// `#rrggbb` from the platform; the amber of its default panel otherwise.
int _hexColor(String hex, int fallback) {
  final h = hex.trim();
  if (h.startsWith('#') && h.length >= 7) {
    final v = int.tryParse(h.substring(1, 7), radix: 16);
    if (v != null) return 0xFF000000 | v;
  }
  return fallback;
}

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
            Text(text,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF334155))),
          ],
        ),
      );

  /// «شراء الآن» and «قراءة المزيد», the platform's two buttons under a card.
  Widget _cardButtons({required bool free}) {
    final enrolled = course['enrolled'] == true;
    final label = enrolled
        ? 'ابدأ الكورس الآن'
        : (free ? 'مجاني' : 'شراء الآن');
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
      final badge = strOf(course['cardBadge']).isNotEmpty
          ? strOf(course['cardBadge'])
          : yearName;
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
                if (badge.isNotEmpty)
                  Positioned(
                    top: 12,
                    left: 22,
                    child: Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(99),
                        boxShadow: const [
                          BoxShadow(
                              color: Color(0x1A1D1A4A),
                              blurRadius: 8,
                              offset: Offset(0, 3)),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.school_outlined,
                              size: 14, color: Color(0xFF1D1A4A)),
                          const SizedBox(width: 5),
                          Text(badge,
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF1D1A4A))),
                        ],
                      ),
                    ),
                  ),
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
                  if (subject.isNotEmpty || yearName.isNotEmpty) ...[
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
                  if (!free) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text('${price.toStringAsFixed(2)} ج.م',
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1E1B4B))),
                    ),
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
    // No picture from the platform: the current card, built from the course
    // fields themselves (Ali, 29 Dec). Badge on top, then the title, then the
    // description - no teacher photo riding over the title.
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: Theme2.softBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme2.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badge.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: Theme2.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Theme2.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.school_outlined, size: 13, color: Theme2.navy),
                  const SizedBox(width: 5),
                  Text(badge,
                      style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Theme2.navy)),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Text(title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  height: 1.3)),
          if (subject.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(subject,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Theme2.primary)),
          ],
          if (teacher.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(teacher,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Theme2.navy)),
          ],
          if (desc.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(desc,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: Theme2.muted)),
          ],
        ],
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
