import 'package:flutter/material.dart';

import '../i18n.dart';
import '../ui.dart';
import 'auto_card.dart';
import '../main.dart' show openWhatsApp;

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
      this.subjectName = '',
      this.locked = false,
      this.imageHeight,
      this.forceRatio});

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

  /// A course that belongs to another grade: it is shown, but its call to
  /// action is shut (Ali, 1 Jan).
  final bool locked;

  /// One ratio for every card in a grid, overriding the per-course one so all
  /// the cards in a row are the same height (Ali, 2 Jan).
  final double? forceRatio;

  /// A fixed height for the picture. A grid needs it: one course whose card
  /// picture is taller than its neighbours used to push its own title and
  /// buttons out of the cell, so the card showed a bare cover (Ali, 2 Jan).
  final double? imageHeight;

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
          color: Theme2.cardAlt,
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
  Widget _cardButtons(
      {required bool free, bool enrolled = false, bool locked = false}) {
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
              // A paid course is never bought inside the app: the button asks
              // the academy on its own WhatsApp, like the banner's.
              // Another grade's free course is shown shut (Ali, 1 Jan).
              onPressed:
                  locked ? null : ((enrolled || free) ? onPrimary : openWhatsApp),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 6),
                elevation: 0,
                backgroundColor: locked ? Theme2.muted : Theme2.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (locked) ...[
                    const Icon(Icons.lock_outline,
                        size: 12, color: Colors.white),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(tr(locked ? 'لجريد تاني' : label),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Ali (1 Jan): the picture the platform renders is the card, exactly as it
    // comes and at the platform's own proportions (`cardAspect`). Under it are
    // real, working elements: the grade, the subject, and the two buttons. No
    // price is ever printed (Ali: no price number inside the app).
    // The platform sends the names it uses itself (`gradeName`, `subjectName`),
    // so the app never interprets an id (Ali, 1 Jan). `cardBadge` and
    // `cardSubject` are the card's own wording and come first, then the names.
    final badge = strOf(course['cardBadge']).isNotEmpty
        ? strOf(course['cardBadge'])
        : (strOf(course['gradeName']).isNotEmpty
            ? strOf(course['gradeName'])
            : yearName);
    final subject = strOf(course['cardSubject']).isNotEmpty
        ? strOf(course['cardSubject'])
        : (strOf(course['subjectName']).isNotEmpty
            ? strOf(course['subjectName'])
            : subjectName);
    final price = numOf(course['price']) ?? 0;
    final free = course['isFree'] == true || price <= 0;
    final enrolled = course['enrolled'] == true;
    // Ali (2 Jan): two Mega Quiz courses carried the old green template in
    // their `image` while every other card is the platform's own drawn card.
    // The platform itself draws the card for a course in `auto` card mode, so
    // the app asks for that same card and ignores the raw picture.
    final autoCard = strOf(course['cardMode']) == 'auto';
    final picture = autoCard ? '' : strOf(course['image']);
    final Widget top;
    if (imageHeight != null) {
      top = SizedBox(
        height: imageHeight,
        width: double.infinity,
        child: picture.isNotEmpty
            ? RemoteImage(picture,
                height: imageHeight!,
                fit: BoxFit.cover,
                align: pictureAlign,
                cacheWidth: cacheWidth)
            : PlatformCardImage(
                course: course, yearName: yearName, cacheWidth: cacheWidth),
      );
    } else if (picture.isNotEmpty) {
      // The platform's own uploaded picture, at the card's ratio.
      top = AspectRatio(
        // The platform's own proportions for this card; the caller's ratio is
        // the fallback for a course with no cardAspect.
        aspectRatio:
            forceRatio ?? (course['cardAspect'] == null ? ratio : cardAspectOf(course)),
        child: RemoteImage(picture,
            height: double.infinity,
            fit: BoxFit.cover,
            align: pictureAlign,
            cacheWidth: cacheWidth),
      );
    } else {
      // The platform's rendered card picture; the drawn card is its fallback.
      top = PlatformCardImage(
          course: course, yearName: yearName, cacheWidth: cacheWidth);
    }
    return Container(
      decoration: BoxDecoration(
        color: Theme2.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme2.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          top,
          if (showButtons && (badge.isNotEmpty || subject.isNotEmpty))
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 0),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (badge.isNotEmpty) _cardPill(Icons.school_outlined, badge),
                  if (subject.isNotEmpty)
                    _cardPill(Icons.menu_book_outlined, subject),
                ],
              ),
            ),
          if (showButtons)
            Padding(
              padding: const EdgeInsets.only(top: 9),
              child: _cardButtons(
                  free: free, enrolled: enrolled, locked: locked),
            ),
        ],
      ),
    );
  }
}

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
