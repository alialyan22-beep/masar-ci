import 'package:flutter/material.dart';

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

  @override
  Widget build(BuildContext context) {
    // The platform's own course picture, exactly as the API gives it.
    if (strOf(course['image']).isNotEmpty) {
      // The picture plus the platform's own info panel on it: title, the year
      // and subject labels, then the description. Without the panel a course
      // whose picture is only a background (the Mega Quiz cards) came out as
      // an empty coloured block (Ali, 31 Dec).
      final title = strOf(course['cardTitle']).isNotEmpty
          ? strOf(course['cardTitle'])
          : strOf(course['title']);
      final subject = strOf(course['cardSubject']).isNotEmpty
          ? strOf(course['cardSubject'])
          : strOf(course['subject']);
      final desc = strOf(course['description']).isNotEmpty
          ? strOf(course['description'])
          : strOf(course['cardTeacherDesc']);
      final badge = strOf(course['cardBadge']).isNotEmpty
          ? strOf(course['cardBadge'])
          : yearName;
      // The picture exactly as before, with the course's own data under it as
      // plain text — no coloured panel, no badges, nothing of our own (Ali,
      // 31 Dec).
      return AspectRatio(
        aspectRatio: ratio,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: RemoteImage(strOf(course['image']),
                    height: double.infinity,
                    fit: BoxFit.cover,
                    align: pictureAlign,
                    cacheWidth: cacheWidth),
              ),
              Container(
                color: Theme2.card,
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (title.isNotEmpty)
                      Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: Theme2.navy,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800)),
                    if (badge.isNotEmpty || subject.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          [badge, subject]
                              .where((e) => e.isNotEmpty)
                              .join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: Theme2.muted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    if (desc.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(desc,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: Theme2.muted,
                                fontSize: 11,
                                height: 1.25)),
                      ),
                  ],
                ),
              ),
            ],
          ),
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
