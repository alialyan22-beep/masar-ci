import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart' show openWhatsApp;
import '../platform.dart';
import '../ui.dart';
import '../widgets/shell.dart';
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
      // On a wide window the cards stop growing at 760 and stay centred
      // instead of stretching across the screen (Ali, 31 Dec).
      child: LayoutBuilder(builder: (context, box) {
        final side = box.maxWidth > 800 ? (box.maxWidth - 760) / 2 : 16.0;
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
                Text(
                    tr('دي كل الكتب والملازم المتاحة على المنصة. لو محتاج كتاب أو ملزمة كلّمنا على واتساب وهنوصّلهولك.'),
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
                      ? tr('أول ما تنزل كتب أو ملازم هتلاقيها هنا. للاستفسار عن توفر الكتب، كلّم الدعم.')
                      : tr('أول ما تنزل كتب أو ملازم هتلاقيها هنا، وكلّمنا لو محتاج حاجة.'),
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
                ..sort((a, b) =>
                    (numOf(a['order']) ?? 0).compareTo(numOf(b['order']) ?? 0));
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

                    for (final p in mine) _productCard(mapOf(p)),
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
                      // Two columns on a wide window, one on a phone: the card
                      // keeps a readable width instead of stretching (Ali, 31
                      // Dec).
                      LayoutBuilder(builder: (context, box) {
                        final two = box.maxWidth >= 560;
                        final w = two ? (box.maxWidth - 12) / 2 : box.maxWidth;
                        return Wrap(
                          spacing: 12,
                          runSpacing: 0,
                          children: [
                            for (final p in shown)
                              SizedBox(
                                width: w,
                                child: _productCard(mapOf(p),
                                    categoryName: catName(
                                        strOf(mapOf(p)['categoryId']))),
                              ),
                          ],
                        );
                      }),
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

  Widget _productCard(Map<String, dynamic> p, {String categoryName = ''}) {
    final image = strOf(p['image']);
    final auto = p['cardAuto'] == true;
    final align = strOf(p['cardAlign']).trim().toLowerCase();
    final title = strOf(p['title']).trim();
    final description = strOf(p['description']).trim();
    final grade = strOf(p['cardGrade']).trim();
    final count = strOf(p['cardCount']).trim();
    // A product with no price (or a zero one) is the platform's «مجاني» and
    // shows no number.
    final priceValue = num.tryParse('${p['price'] ?? ''}');
    final price = (priceValue == null || priceValue <= 0) ? null : priceValue;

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
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) =>
                BookDetailView(product: p, categoryName: categoryName))),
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
                  // The platform's own price line (Ali, 31 Dec): the value with
                  // two decimals and the currency label it uses on the site.
                  if (price != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(price.toStringAsFixed(2),
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF1E1B4B))),
                        const SizedBox(width: 5),
                        Text(tr('ج.م'),
                            style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF64748B))),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => BookDetailView(
                                      product: p,
                                      categoryName: categoryName))),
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
