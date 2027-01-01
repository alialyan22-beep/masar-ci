import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart' show openWhatsApp;
import '../platform.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import '../widgets/book_card.dart';
import '../i18n.dart';
import 'book_detail.dart';

/// «الكتب والملازم»: كل اللي على المنصة من كتب وملازم، بيتقرا من APIs المنصة
/// فبيتحدّث لوحده لما أي حاجة تتضاف. مفيش شراء جوه التطبيق (سياسة أبل) —
/// بدال زرار الشراء فيه «تواصل معنا» بيفتح واتساب الأكاديمية.
class BooksView extends StatefulWidget {
  const BooksView({super.key});

  @override
  State<BooksView> createState() => _BooksViewState();
}

class _BooksViewState extends State<BooksView> {
  /// The open category chip; empty means «الكل».
  String _cat = '';

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('الكتب والملازم'),
      // The page column follows the rest of the app: narrow on a small
      // window, and wide enough on a big one for the card grid to reach four
      // across (Ali, 1 Jan). It stays centred instead of stretching.
      child: LayoutBuilder(builder: (context, box) {
        final column = desktopContentWidth(context);
        final side = box.maxWidth > column ? (box.maxWidth - column) / 2 : 16.0;
        return ListView(
          padding: EdgeInsets.fromLTRB(side, 16, side, 140),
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
                  // The platform's own store copy (x_app.js: the /store cover),
                  // and the platform can override it from app.texts.
                  Text(
                      strOf(Api.appTexts['storeTitle']).trim().isNotEmpty
                          ? strOf(Api.appTexts['storeTitle']).trim()
                          : tr('الكتب والملازم'),
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Colors.white)),
                  const SizedBox(height: 6),
                  // Ali (31 Dec): the description he already had, word for word.
                  Text(tr('دي كل الكتب والملازم المتاحة على المنصة. لو محتاج كتاب أو ملزمة كلّمنا على واتساب وهنوصّلهولك.'),
                      style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xE6FFFFFF),
                          height: 1.8)),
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
                        border:
                            Border.all(color: Colors.white.withOpacity(0.5)),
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
                // The platform's own categories, in its own order, so the chips
                // are the seven the platform shows and not a list of our own.
                List<dynamic> cats = const [];
                try {
                  final look = await Api.publicGet('/api/public/lookups');
                  cats = listOf(look['categories']);
                } catch (_) {
                  cats = const [];
                }
                return <String, dynamic>{
                  'all': listOf(home['products']),
                  'mine': mine,
                  'categories': cats,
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
                        ? tr(
                            'أول ما تنزل كتب أو ملازم هتلاقيها هنا. للاستفسار عن توفر الكتب، كلّم الدعم.')
                        : tr(
                            'أول ما تنزل كتب أو ملازم هتلاقيها هنا، وكلّمنا لو محتاج حاجة.'),
                  );
                }
                // Only the categories that actually carry a book, worked out
                // from the products' own categoryId — the platform's category
                // list is shared with the courses, and a chip with nothing under
                // it would be a list of our own making.
                final used = <String>{
                  for (final p in all)
                    if (strOf(mapOf(p)['categoryId']).isNotEmpty)
                      strOf(mapOf(p)['categoryId'])
                };
                final cats = listOf(d['categories'])
                    .map(mapOf)
                    .where((c) => used.contains(strOf(c['id'])))
                    .toList()
                  ..sort((a, b) => (numOf(a['order']) ?? 0)
                      .compareTo(numOf(b['order']) ?? 0));
                String catName(String id) {
                  for (final c in cats) {
                    if (strOf(c['id']) == id) return strOf(c['name']);
                  }
                  return '';
                }

                final shown = _cat.isEmpty
                    ? all
                    : all
                        .where((p) => strOf(mapOf(p)['categoryId']) == _cat)
                        .toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (mine.isNotEmpty) ...[
                      // No heading: the platform's store page has none, and the
                      // app adds no wording of its own.

                      for (final p in mine)
                        BookCard(
                          product: mapOf(p),
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) =>
                                      BookDetailView(product: mapOf(p)))),
                          onDetails: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) =>
                                      BookDetailView(product: mapOf(p)))),
                        ),
                      const SizedBox(height: 8),
                    ],
                    if (all.isNotEmpty) ...[
                      if (cats.isNotEmpty) ...[
                        _categoryChips(cats),
                        const SizedBox(height: 10),
                      ],
                      if (shown.isEmpty)
                        MessageView(
                          icon: '📚',
                          title: tr('مفيش كتب في التصنيف ده'),
                          detail: tr('اختار تصنيف تاني.'),
                        )
                      else
                        // The same card grid as كورساتي and امتحاناتي: one
                        // column on a phone, two, three, then four on a wide
                        // window (Ali, 1 Jan).
                        cardColumns(
                          runGap: 0,
                          [
                            for (final p in shown)
                              BookCard(
                                product: mapOf(p),
                                categoryName:
                                    catName(strOf(mapOf(p)['categoryId'])),
                                onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                        builder: (_) => BookDetailView(
                                            product: mapOf(p),
                                            categoryName: catName(strOf(
                                                mapOf(p)['categoryId']))))),
                                onDetails: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                        builder: (_) => BookDetailView(
                                            product: mapOf(p),
                                            categoryName: catName(strOf(
                                                mapOf(p)['categoryId']))))),
                              ),
                          ],
                        ),
                    ],
                  ],
                );
              },
            ),
          ],
        );
      }),
    );
  }

  /// The platform's own store card (storeCardHTML in pub-min.js): the picture
  /// with its badge, the title and the description drawn on it from the
  /// product's data (never baked into the image), aligned the way the product
  /// asks (`cardAlign`), then the chips, the count line and the price-free
  /// «اسأل عن السعر» button the app is allowed to show.
  /// The platform's own category chips: «الكل» then the platform's categories
  /// in its order, filtering the list under them.
  Widget _categoryChips(List<Map<String, dynamic>> cats) {
    Widget chip(String id, String label) {
      final selected = _cat == id;
      return Padding(
        padding: const EdgeInsets.only(left: 8),
        child: InkWell(
          onTap: () => setState(() => _cat = id),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? Theme2.primary : Theme2.card,
              borderRadius: BorderRadius.circular(20),
              border:
                  Border.all(color: selected ? Theme2.primary : Theme2.border),
            ),
            child: Text(label,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : Theme2.text)),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip('', tr('الكل')),
          for (final c in cats) chip(strOf(c['id']), strOf(c['name'])),
        ],
      ),
    );
  }
}
