import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart' show openWhatsApp;
import '../platform.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

/// «الكتب والملازم»: كل اللي على المنصة من كتب وملازم، بيتقرا من APIs المنصة
/// فبيتحدّث لوحده لما أي حاجة تتضاف. مفيش شراء جوه التطبيق (سياسة أبل) —
/// بدال زرار الشراء فيه «تواصل معنا» بيفتح واتساب الأكاديمية.
class BooksView extends StatelessWidget {
  const BooksView({super.key});

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('الكتب والملازم'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
            decoration: BoxDecoration(
              gradient: Theme2.heroGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('الكتب والملازم'),
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white)),
                const SizedBox(height: 6),
                Text(
                    kIsIOS
                        ? tr('دي كل الكتب والملازم المتاحة على المنصة. للاستفسار عن توفر الكتب، كلّم الدعم.')
                        : tr('دي كل الكتب والملازم المتاحة على المنصة. لو محتاج كتاب أو ملزمة كلّمنا على واتساب وهنوصّلهولك.'),
                    style: const TextStyle(
                        fontSize: 12.5, color: Color(0xE6FFFFFF), height: 1.8)),
                const SizedBox(height: 12),
                InkWell(
                  onTap: openWhatsApp,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 9),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white.withOpacity(0.5)),
                    ),
                    child: Text(tr('تواصل معنا'),
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Loader(
            errorTitle: tr('مش قادر أحمّل الكتب والملازم'),
            // The platform home payload carries every product on the platform,
            // and the student's own library carries what he was given.
            load: () async {
              final home = await Api.publicGet('/api/public/home');
              List<dynamic> mine = const [];
              try {
                final lib = await Api.get('/api/student/library');
                mine = listOf(lib['products']);
              } catch (_) {
                mine = const [];
              }
              return <String, dynamic>{
                'all': listOf(home['products']),
                'mine': mine,
              };
            },
            builder: (context, d) {
              final mine = listOf(d['mine']);
              final all = listOf(d['all']);
              if (mine.isEmpty && all.isEmpty) {
                return MessageView(
                  icon: '📚',
                  title: tr('مفيش كتب متاحة دلوقتي'),
                  detail: kIsIOS
                      ? tr('أول ما تنزل كتب أو ملازم هتلاقيها هنا. للاستفسار عن توفر الكتب، كلّم الدعم.')
                      : tr('أول ما تنزل كتب أو ملازم هتلاقيها هنا، وكلّمنا لو محتاج حاجة.'),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (mine.isNotEmpty) ...[
                    SectionTitle(tr('كتبك وملازمك')),
                    const SizedBox(height: 8),
                    for (final p in mine) _productCard(mapOf(p)),
                    const SizedBox(height: 8),
                  ],
                  if (all.isNotEmpty) ...[
                    SectionTitle(tr('كل الكتب والملازم (${all.length})')),
                    const SizedBox(height: 8),
                    for (final p in all) _productCard(mapOf(p)),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  /// The platform's own store card (storeCardHTML in pub-min.js): the picture
  /// with its badge, the title and the description drawn on it from the
  /// product's data (never baked into the image), aligned the way the product
  /// asks (`cardAlign`), then the chips, the count line and the price-free
  /// «اسأل عن السعر» button the app is allowed to show.
  Widget _productCard(Map<String, dynamic> p) {
    final image = strOf(p['image']);
    final auto = p['cardAuto'] == true;
    final align = strOf(p['cardAlign']).trim().toLowerCase();
    final title = strOf(p['title']).trim();
    final description = strOf(p['description']).trim();
    final grade = strOf(p['cardGrade']).trim();
    final line = strOf(p['cardLine']).trim().isNotEmpty
        ? strOf(p['cardLine']).trim()
        : title;
    final sub = strOf(p['cardSub']).trim().isNotEmpty
        ? strOf(p['cardSub']).trim()
        : description;
    final count = strOf(p['cardCount']).trim();
    final chips = listOf(p['cardChips'])
        .map((e) => strOf(e).trim())
        .where((e) => e.isNotEmpty)
        .toList();

    // The platform sizes everything in cqw: one unit is 1% of the card width.
    Widget overlay(double w) {
      final cq = w / 100;
      final textAlign = align == 'left'
          ? TextAlign.left
          : (align == 'right' ? TextAlign.right : TextAlign.center);
      final side = align == 'left' || align == 'right' ? 5 * cq : 5 * cq;
      return Stack(
        children: [
          if (auto)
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
          if (auto) ...[
            if (title.isNotEmpty)
              Positioned(
                top: 19 * cq,
                left: side,
                right: side,
                child: Text(title,
                    textAlign: textAlign,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 5.1 * cq,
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
                top: 34 * cq,
                left: side,
                right: side,
                child: Text(description,
                    textAlign: textAlign,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 3.5 * cq,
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
          ] else ...[
            if (line.isNotEmpty)
              Positioned(
                top: 26 * cq,
                left: 3 * cq,
                width: 47 * cq,
                child: Text(line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 7.2 * cq,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                              color: const Color(0x59000000),
                              blurRadius: 3 * cq,
                              offset: Offset(0, 1.4 * cq)),
                        ])),
              ),
            if (sub.isNotEmpty)
              Positioned(
                top: 38.5 * cq,
                left: 3 * cq,
                width: 47 * cq,
                child: Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontFamily: 'Ruqaa',
                        fontSize: 6.9 * cq,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFFFE6EE))),
              ),
            if (sub.isNotEmpty)
              Positioned(
                top: 46 * cq,
                left: 3 * cq,
                child: Container(
                  width: 16 * cq,
                  height: 0.7 * cq,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2B705),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            if (count.isNotEmpty)
              Positioned(
                top: 55 * cq,
                left: 3 * cq,
                width: 47 * cq,
                child: Text(count,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontFamily: 'Ruqaa',
                        fontSize: 4.2 * cq,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFFFD166))),
              ),
          ],
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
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
              AspectRatio(
                aspectRatio: 3 / 2,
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
                  // With cardAuto the title is already on the picture.
                  if (!auto && title.isNotEmpty)
                    Text(title,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            height: 1.35,
                            color: Color(0xFF1E1B4B))),
                  if (chips.isNotEmpty) ...[
                    if (!auto && title.isNotEmpty) const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var i = 0; i < chips.length; i++)
                          _chip(i == 0 ? Icons.bookmark : Icons.school, chips[i]),
                      ],
                    ),
                  ],
                  if (!auto && description.isNotEmpty) ...[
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
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: openWhatsApp,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          child: Text(tr('اسأل عن السعر'),
                              style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF1E1B4B))),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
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
