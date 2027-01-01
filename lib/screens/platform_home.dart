import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import '../platform.dart';
import '../widgets/banner.dart';
import '../widgets/course_card.dart';
import '../widgets/shell.dart';
import 'blog.dart';
import 'books.dart';
import 'book_detail.dart';
import '../widgets/book_card.dart';
import 'catalog.dart';
import 'courses.dart' show CourseDetailView;
import '../i18n.dart';

/// «الرئيسية» من القائمة الجانبية: صفحة المنصة الرئيسية نفسها
/// (app-alielian.com) ببياناتها الحقيقية من /api/public/home، في widgets
/// أصلية بدون أي WebView.
class PlatformHomeView extends StatelessWidget {
  const PlatformHomeView({super.key});

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('الرئيسية'),
      child: Loader(
        errorTitle: tr('مش قادر أحمّل صفحة المنصة'),
        load: () => Api.publicGet('/api/public/home'),
        builder: (context, d) {
          final settings = mapOf(d['settings']);
          final categories = listOf(d['categories']);
          final courses = listOf(d['courses']);
          final features = listOf(d['features']);
          final teachers = listOf(d['teachers']);
          final testimonials = listOf(d['testimonials']);
          final blogs = listOf(d['blogs']);
          final welcome = listOf(d['welcome']);
          final title = strOf(settings['title']);
          final description = strOf(settings['description']);
          final welcomeLine = welcome
              .map((w) => strOf(mapOf(w)['message']))
              .firstWhere((m) => m.isNotEmpty, orElse: () => '');

          // Ali (1 Jan): the home page in this exact order, top to bottom -
          // banner, courses, books, teachers, testimonials, magazine, and the
          // «المنصة الدولية» block last.
          final products = listOf(d['products']);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
            children: [
              // 1) البانر العلوي: إعلانات البانل لو فيه، وإلا كارت المنصة.
              _AdsStrip(
                title: title,
                description: description,
                welcome: welcomeLine,
              ),

              // 2) الكورسات: أربعة و«عرض الكل».
              if (courses.isNotEmpty) ...[
                const SizedBox(height: 20),
                SectionTitle(tr('الكورسات'),
                    action: tr('عرض الكل'),
                    onAction: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const CatalogView()))),
                const SizedBox(height: 8),
                // Ali (1 Jan): every section of this page is a three-across
                // grid with «عرض الكل», the same as the rest of the desktop.
                if (kIsDesktop)
                  cardColumns([
                    for (final c in courses.take(3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: MasarCourseCard(
                          course: mapOf(c),
                          onDetails: () => _openCourse(context, mapOf(c)),
                          onPrimary: () => _openCourse(context, mapOf(c)),
                        ),
                      ),
                  ])
                else
                  for (final c in courses.take(4))
                    _courseRow(context, mapOf(c)),
              ],

              // 3) الكتب: أربعة و«عرض الكل».
              if (products.isNotEmpty) ...[
                const SizedBox(height: 20),
                SectionTitle(tr('الكتب'),
                    action: tr('عرض الكل'),
                    onAction: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const BooksView()))),
                const SizedBox(height: 8),
                if (kIsDesktop)
                  cardColumns(
                    runGap: 0,
                    [
                      for (final b in products.take(3))
                        BookCard(
                          product: mapOf(b),
                          onTap: () => _openBook(context, mapOf(b)),
                          onDetails: () => _openBook(context, mapOf(b)),
                        ),
                    ],
                  )
                else
                  for (final b in products.take(4))
                    _bookRow(context, mapOf(b)),
              ],

              // 4) المعلمون المتميزون: أربعة، و«عرض الكل» يفتح الباقي.
              if (teachers.isNotEmpty) ...[
                const SizedBox(height: 20),
                if (kIsDesktop)
                  _TeachersGrid(
                    title: tr('المعلمون المتميزون'),
                    allLabel: tr('عرض الكل'),
                    teachers: teachers,
                  )
                else
                  _ShowMore(
                    title: tr('المعلمون المتميزون'),
                    allLabel: tr('عرض الكل'),
                    items: [
                      for (final t in teachers) _teacherRow(context, mapOf(t)),
                    ],
                    initial: 4,
                  ),
              ],

              // 5) آراء أولياء الأمور.
              if (testimonials.isNotEmpty) ...[
                const SizedBox(height: 20),
                SectionTitle(tr('آراء أوليــــاء الأمــــور')),
                const SizedBox(height: 8),
                for (final t in testimonials) _quoteCard(mapOf(t)),
              ],

              // 6) المجلة.
              if (blogs.isNotEmpty) ...[
                const SizedBox(height: 20),
                SectionTitle(tr('المجلة'),
                    action: tr('كل المقالات'),
                    onAction: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const BlogView()))),
                const SizedBox(height: 8),
                // Ali (1 Jan): the magazine is a grid too - two to a row (three
                // when the items are short enough for it), never one column.
                if (kIsDesktop)
                  // Ali (1 Jan, final): three to a row, the rows stacked.
                  cardColumns([
                    for (final b in blogs.take(6))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _blogRow(context, mapOf(b)),
                      ),
                  ])
                else
                  for (final b in blogs.take(3)) _blogRow(context, mapOf(b)),
              ],

              // 7) آخر حاجة: بلوك «المنصة الدولية».
              if (features.isNotEmpty) ...[
                const SizedBox(height: 20),
                SectionTitle(tr('المنصة الدولية')),
                const SizedBox(height: 8),
                // Ali (1 Jan): the six icons at the foot of the home page sit
                // two to a row, three rows — not one column.
                if (kIsDesktop)
                  for (var i = 0; i < features.take(6).length; i += 2)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                            child: _featureRow(mapOf(features[i]))),
                        const SizedBox(width: 12),
                        Expanded(
                          child: i + 1 < features.take(6).length
                              ? _featureRow(mapOf(features[i + 1]))
                              : const SizedBox.shrink(),
                        ),
                      ],
                    )
                else
                  for (final f in features) _featureRow(mapOf(f)),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _branchChip(BuildContext context, String name) {
    if (name.isEmpty) return const SizedBox.shrink();
    return InkWell(
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const CatalogView())),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Theme2.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Theme2.border),
        ),
        child: Text(name,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Theme2.navy)),
      ),
    );
  }

  void _openCourse(BuildContext context, Map<String, dynamic> c) {
    final id = strOf(c['id']);
    if (id.isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) =>
            CourseDetailView(courseId: id, title: strOf(c['title']))));
  }

  void _openBook(BuildContext context, Map<String, dynamic> b) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => BookDetailView(product: b)));
  }

  Widget _courseRow(BuildContext context, Map<String, dynamic> c) {
    final id = strOf(c['id']);
    final title = strOf(c['title']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: id.isEmpty
            ? null
            : () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => CourseDetailView(courseId: id, title: title))),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Theme2.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Theme2.border),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 117,
                child: MasarCourseCard(
                  course: c,
                  cacheWidth: 360,
                  showButtons: false),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Theme2.navy)),
                    const SizedBox(height: 4),
                    Text(
                        priceLabel(c['price'], c['isFree']).isEmpty
                            ? tr('كورس على المنصة')
                            : priceLabel(c['price'], c['isFree']),
                        style: TextStyle(
                            fontSize: 11.5, color: Theme2.muted)),
                  ],
                ),
              ),
              Icon(Icons.chevron_left, color: Theme2.muted),
            ],
          ),
        ),
      ),
    );
  }

  /// One book from the platform's store: the platform's own card, exactly the
  /// one «كتب والملازم» draws, and a tap opens the book page the same way.
  /// Ali (1 Jan): the home row was a plain picture + title with no tap at all,
  /// so the card was blank and the press did nothing.
  Widget _bookRow(BuildContext context, Map<String, dynamic> b) {
    void open() => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => BookDetailView(product: b)));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: BookCard(product: b, onTap: open, onDetails: open),
    );
  }

  Widget _featureRow(Map<String, dynamic> f) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme2.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Theme2.border),
        ),
        child: Row(
          children: [
            RemoteImage(strOf(f['image']),
                height: 44, width: 44, corner: 10, fit: BoxFit.cover),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strOf(f['title']),
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Theme2.navy)),
                  const SizedBox(height: 3),
                  Text(strOf(f['description']),
                      style: TextStyle(
                          fontSize: 11.5,
                          height: 1.7,
                          color: Theme2.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _teacherRow(BuildContext context, Map<String, dynamic> t) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme2.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Theme2.border),
        ),
        child: Row(
          children: [
            ClipOval(
              child: RemoteImage(strOf(t['image']),
                  height: 52, width: 52, corner: 26, fit: BoxFit.cover),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strOf(t['title']),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Theme2.navy)),
                  const SizedBox(height: 3),
                  Text(strOf(t['specialty']),
                      style: TextStyle(
                          fontSize: 11.5, color: Theme2.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quoteCard(Map<String, dynamic> t) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme2.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme2.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('«${strOf(t['text'])}»',
              style: TextStyle(
                  fontSize: 13, height: 1.9, color: Theme2.navy)),
          const SizedBox(height: 6),
          Text(strOf(t['name']),
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Theme2.muted)),
        ],
      ),
    );
  }

  Widget _blogRow(BuildContext context, Map<String, dynamic> b) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const BlogView())),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme2.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Theme2.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(strOf(b['title']),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Theme2.navy)),
              ),
              Icon(Icons.chevron_left, color: Theme2.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// «إعلانات المنصة» at the very top of الرئيسية: the same list the owner panel
/// writes (settings.banners), rotating the way the dashboard's banner does.
/// The list is read every time the page opens, so a new ad appears on
/// pull-to-refresh without restarting the app.
class _AdsStrip extends StatefulWidget {
  const _AdsStrip({
    required this.title,
    required this.description,
    required this.welcome,
  });

  /// The platform's own card, drawn only when the panel has no ads.
  final String title;
  final String description;
  final String welcome;

  @override
  State<_AdsStrip> createState() => _AdsStripState();
}

class _AdsStripState extends State<_AdsStrip> {
  List<BannerAd> _ads = const [];
  List<BannerText> _items = const [];
  int _seconds = 5;
  double _height = 112;
  String _dir = 'right';
  String _bg = '';
  String _ink = '';
  String _border = '';
  double _borderW = 0;
  double _size = 20;
  bool _marqueeOn = true;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    Map<String, dynamic> homeSettings = {};
    try {
      final h = await Api.publicGet('/api/public/home');
      homeSettings = mapOf(h['settings']);
    } catch (_) {}
    Map<String, dynamic> live = {};
    try {
      live = await Api.publicBanners();
    } catch (_) {}
    final st = <String, dynamic>{...Api.settings, ...homeSettings, ...live};
    if (!mounted) return;
    setState(() {
      _ads = bannerAdsFromSettings(st);
      // The owner's own slides (`bannerItems`), which is what the platform
      // shows and what rotates here.
      _items = bannerTextsFromSettings(st);
      _seconds = bannerIntervalFromSettings(st);
      _height = bannerHeightFromSettings(st);
      _dir = bannerDirectionFromSettings(st);
      _borderW = bannerBorderWidthFromSettings(st);
      _bg = strOf(st['bannerBgColor']).trim();
      _ink = strOf(st['bannerTextColor']).trim();
      _border = strOf(st['bannerBorderColor']).trim();
      _size = double.tryParse('${st['bannerFontSize'] ?? ''}') ?? 20;
      _marqueeOn = bannerMarqueeFromSettings(st);
    });
  }

  @override
  Widget build(BuildContext context) {
    // The owner's slides first: they rotate one at a time every `interval`
    // seconds (`bannerMarquee` on the platform means the same thing — the
    // banner moves). The panel's ads come next, and the platform card is what
    // shows while the panel has neither.
    if (_items.isNotEmpty) {
      return BannerMarquee(
        items: _items,
        fontSize: _size,
        height: _height,
        direction: _dir,
        seconds: _seconds,
        rotate: _marqueeOn,
        bgColor: _bg,
        textColor: _ink,
        borderColor: _border,
        borderWidth: _borderW,
      );
    }
    if (_ads.isNotEmpty) return BannerCarousel(ads: _ads, seconds: _seconds);
    return _platformCard(context);
  }

  /// «المنصة الدولية»: the platform's title, description and welcome line.
  Widget _platformCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
      decoration: BoxDecoration(
        gradient: Theme2.heroGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.title.isEmpty
                ? tr('المنصة الدولية ( أونلاين )')
                : widget.title,
            style: const TextStyle(
                fontSize: 21, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          if (widget.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(widget.description,
                style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.65,
                    color: Color(0xE6FFFFFF))),
          ],
          if (widget.welcome.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(widget.welcome,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFEBC57A))),
          ],
        ],
      ),
    );
  }
}

/// A section that shows the first few rows and opens the rest behind
/// «عرض الكل» (Ali, 1 Jan: four teachers, then the icon shows the rest).
/// «المعلمون المتميزون» on a desktop: three teachers to a row, and «عرض
/// الكل» opens the rest in the same grid (Ali, 1 Jan).
class _TeachersGrid extends StatefulWidget {
  const _TeachersGrid({
    required this.title,
    required this.allLabel,
    required this.teachers,
  });
  final String title;
  final String allLabel;
  final List<dynamic> teachers;

  @override
  State<_TeachersGrid> createState() => _TeachersGridState();
}

class _TeachersGridState extends State<_TeachersGrid> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final shown =
        _all ? widget.teachers : widget.teachers.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(widget.title,
            action: _all ? null : widget.allLabel,
            onAction: _all ? null : () => setState(() => _all = true)),
        const SizedBox(height: 8),
        cardColumns([
          for (final t in shown)
            Builder(builder: (c) {
              final tt = mapOf(t);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _TeacherCard(teacher: tt),
              );
            }),
        ]),
      ],
    );
  }
}

class _TeacherCard extends StatelessWidget {
  const _TeacherCard({required this.teacher});
  final Map<String, dynamic> teacher;

  @override
  Widget build(BuildContext context) {
    final name = strOf(teacher['title']).isEmpty
        ? strOf(teacher['name'])
        : strOf(teacher['title']);
    final subject = strOf(teacher['specialty']).isEmpty
        ? strOf(teacher['subject'])
        : strOf(teacher['specialty']);
    final photo = strOf(teacher['image']).isEmpty
        ? strOf(teacher['photo'])
        : strOf(teacher['image']);
    // Ali (2 Jan): a big card like the platform's own - the photo large on
    // top, the name under it, then the subject, all stacked in the middle.
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: BoxDecoration(
        color: Theme2.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme2.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Theme2.softBrand,
                border: Border.all(color: Theme2.border, width: 2),
              ),
              clipBehavior: Clip.antiAlias,
              child: photo.isEmpty
                  ? Icon(Icons.person_outline,
                      color: Theme2.primary, size: 44)
                  : RemoteImage(photo,
                      width: 104, height: 104, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w800, color: Theme2.navy),
          ),
          if (subject.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              subject,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: Theme2.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _ShowMore extends StatefulWidget {
  const _ShowMore({
    required this.title,
    required this.items,
    required this.initial,
    required this.allLabel,
  });
  final String title;
  final List<Widget> items;
  final int initial;
  final String allLabel;

  @override
  State<_ShowMore> createState() => _ShowMoreState();
}

class _ShowMoreState extends State<_ShowMore> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final all = widget.items;
    final shown = _open || all.length <= widget.initial
        ? all
        : all.take(widget.initial).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          widget.title,
          action: _open ? null : widget.allLabel,
          onAction: _open ? null : () => setState(() => _open = true),
        ),
        const SizedBox(height: 8),
        ...shown,
      ],
    );
  }
}
