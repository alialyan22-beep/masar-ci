import 'package:flutter/material.dart';

import '../main.dart' show openWhatsApp;
import '../ui.dart';
import 'auto_card.dart';
import '../i18n.dart';

/// The platform's own book card, the one «كتبي» draws and the book page shows
/// again at the top (Ali, 1 Jan: the page was taking only the picture instead
/// of the whole card - «ما ترسمش رسم»).
///
/// Everything on it comes from the product the platform sends: the picture,
/// the badge, the title, the description, the chips, the count line. The card's
/// own layout settings (cardSettings / flat card* keys) are read in cqw, the
/// way the platform's CSS does it.
class BookCard extends StatelessWidget {
  const BookCard({
    super.key,
    required this.product,
    this.categoryName = '',
    this.showButtons = true,
    this.onTap,
    this.onDetails,
  });

  final Map<String, dynamic> product;
  final String categoryName;

  /// The two buttons («قراءة المزيد» / «تواصل مع الدعم») are the list's; the
  /// book page has its own, so it hides them.
  final bool showButtons;
  final VoidCallback? onTap;
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) {
    // The platform's rendered card picture first (`cardImage`, at the
    // platform's own `cardAspect`), exactly like a course card; the drawn card
    // below is the fallback when that picture cannot be loaded (Ali, 1 Jan).
    if (strOf(product['cardImage']).isNotEmpty) {
      return PlatformCardImage(course: product, fallback: _drawn(context));
    }
    return _drawn(context);
  }

  Widget _drawn(BuildContext context) {
    final p = product;
    final categoryName = this.categoryName;
    final image = strOf(p['image']);
    final auto = p['cardAuto'] == true;
    final align = strOf(p['cardAlign']).trim().toLowerCase();
    final title = strOf(p['title']).trim();
    final description = strOf(p['description']).trim();
    final grade = strOf(p['cardGrade']).trim();
    final count = strOf(p['cardCount']).trim();
    // Ali (1 Jan): no price number on any card, on any platform.

    final chips = listOf(p['cardChips'])
        .map((e) => strOf(e).trim())
        .where((e) => e.isNotEmpty)
        .toList();

    // The card's own layout settings (Ali, 31 Dec: «يسحب الإعدادات من الكارت»),
    // read from the product the platform sends, either as a nested
    // cardSettings object or as flat card* keys, and always in cqw (1% of the
    // card width) like the platform's own CSS. The values the platform ships
    // today are the fallback when a card carries none.
    final settings = mapOf(p['cardSettings']);
    double cqw(List<String> keys, double fallback) {
      for (final k in keys) {
        final raw = p.containsKey(k) ? p[k] : settings[k];
        final v = double.tryParse(
            strOf(raw).trim().toLowerCase().replaceAll('cqw', ''));
        if (v != null && v > 0) return v;
      }
      return fallback;
    }

    // The badge ends at 9 + 7.6 = 16.6cqw; the title starts one gap below it.
    const badgeBottom = 16.6;
    final titleGap = cqw(const ['cardTitleGap', 'gap', 'titleGap'], 9.4);
    final titleSize = cqw(const ['cardTitleSize', 'titleSize'], 5.1);
    final descSize = cqw(const ['cardDescSize', 'descSize'], 3.5);
    final titleTop = badgeBottom + titleGap;
    // The description sits under the title's two lines, so a bigger title
    // pushes it down instead of running into it (5.1cqw title -> 41cqw, the
    // platform's own value).
    final descTop = titleTop + titleSize * 2.6 + 1.7;

    // The platform sizes everything in cqw: one unit is 1% of the card width.
    Widget overlay(double w) {
      final cq = w / 100;
      final textAlign = align == 'left'
          ? TextAlign.left
          : (align == 'right' ? TextAlign.right : TextAlign.center);
      final side = align == 'left' || align == 'right' ? 5 * cq : 5 * cq;
      return Stack(
        children: [
          // The white title sits on the picture, so the picture needs the
          // platform's dark scrim under it whenever there is one. It used to be
          // drawn only for `cardAuto` cards, which left a light book scan with
          // white-on-white text (Ali, 1 Jan: «النص طالع أبيض على خلفية بيضا»).
          if (image.isNotEmpty || auto)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: w * 0.8,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x8C000000), Color(0x57000000), Color(0x00000000)],
                    stops: [0, 0.5, 1],
                  ),
                ),
              ),
            ),
          if (grade.isNotEmpty)
            Positioned(
              top: 9 * cq,
              left: 33 * cq,
              child: FractionalTranslation(
                translation: const Offset(-0.5, 0),
                child: Container(
                  height: 7.6 * cq,
                  padding: EdgeInsets.symmetric(horizontal: 5 * cq),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: const [
                      BoxShadow(
                          color: Color(0x2E000000),
                          blurRadius: 6,
                          offset: Offset(0, 2)),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.school, size: 4.2 * cq, color: const Color(0xFF1B2A5B)),
                      SizedBox(width: 1.3 * cq),
                      Text(grade,
                          style: TextStyle(
                              fontSize: 3.7 * cq,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF1B2A5B))),
                    ],
                  ),
                ),
              ),
            ),
          // One spec for every card (Ali, 31 Dec): the badge, then the
          // product's own title, then its description, on the picture, at the
          // same heights and sizes for all of them. Nothing is taken from a
          // separate line field and nothing is drawn that the product does not
          // carry.
          // The badge sits at 9cqw and is 7.6cqw tall, so it ends at 16.6cqw.
          if (title.isNotEmpty)
              Positioned(
                top: 26 * cq,
                left: side,
                right: side,
                child: Text(title,
                    textAlign: textAlign,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: titleSize * cq,
                        height: 1.3,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                              color: const Color(0xA6000000),
                              blurRadius: 2.6 * cq,
                              offset: Offset(0, 1.1 * cq)),
                        ])),
              ),
            if (description.isNotEmpty)
              Positioned(
                top: descTop * cq,
                left: side,
                right: side,
                child: Text(description,
                    textAlign: textAlign,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: descSize * cq,
                        height: 1.6,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                              color: const Color(0xC7000000),
                              blurRadius: 2.4 * cq,
                              offset: Offset(0, 1 * cq)),
                        ])),
              ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (image.isNotEmpty)
              // The platform's own card box is aspect-ratio 10/9 with the
              // picture covering it (site.css, .store-product-image-wrap), and
              // the product artwork is drawn at exactly that ratio — so the
              // frame shows the whole picture, baked text included, with
              // nothing cropped away.
              AspectRatio(
                aspectRatio: 10 / 9,
                child: LayoutBuilder(builder: (context, c) {
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      RemoteImage(image,
                          height: double.infinity, fit: BoxFit.cover),
                      overlay(c.maxWidth),
                    ],
                  );
                }),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // The title is on the picture; it falls back here only when
                  // the product has no picture.
                  if (image.isEmpty && title.isNotEmpty)
                    Text(title,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            height: 1.35,
                            color: Color(0xFF1E1B4B))),
                  if (chips.isNotEmpty) ...[
                    if (image.isEmpty && title.isNotEmpty)
                      const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var i = 0; i < chips.length; i++)
                          _chip(i == 0 ? Icons.bookmark : Icons.school, chips[i]),
                      ],
                    ),
                  ],
                  if (image.isEmpty && description.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(description,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.6,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B))),
                  ],
                  if (count.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(count,
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF8E1136))),
                  ],
                  if (showButtons) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: onDetails,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          child: Text(tr('قراءة المزيد'),
                              style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF1E1B4B))),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 40,
                          child: Material(
                            color: Theme2.primary,
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              onTap: openWhatsApp,
                              borderRadius: BorderRadius.circular(12),
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10),
                                    child: Text(tr('تواصل مع الدعم'),
                                        maxLines: 1,
                                        style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white)),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  ],
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }


  Widget _chip(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: const Color(0xFF334155)),
            const SizedBox(width: 4),
            Text(text,
                style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF334155))),
          ],
        ),
      );
}
