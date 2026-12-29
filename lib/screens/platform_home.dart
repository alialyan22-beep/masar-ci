import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import '../widgets/banner.dart';
import '../widgets/course_card.dart';
import '../widgets/shell.dart';
import 'blog.dart';
import 'catalog.dart';
import 'contact.dart';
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

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
            children: [
              // 0) إعلانات المنصة: the owner panel's own announcements, rotating
              // above everything else. With nothing in the panel the strip is
              // not there at all, so the page starts with the hero as before.
              const _AdsStrip(),

              // 1) Hero: the platform's own title and description.
              Container(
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
                      title.isEmpty ? tr('المنصة الدولية ( أونلاين )') : title,
                      style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: Colors.white),
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(description,
                          style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.65,
                              color: Color(0xE6FFFFFF))),
                    ],
                    if (welcomeLine.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(welcomeLine,
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFEBC57A))),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _heroButton(context, tr('تصفح الكورسات'), () {
                            Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) => const CatalogView()));
                          }, wide: true),
                        ),
                        const SizedBox(width: 10),
                        _heroButton(context, tr('تواصل معنا'), () {
                          Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => const ContactView()));
                        }, outlined: true),
                      ],
                    ),
                  ],
                ),
              ),

              // 2) المسارات: every branch on the platform.
              if (categories.isNotEmpty) ...[
                const SizedBox(height: 20),
                SectionTitle(tr('المسارات التعليميـــــة')),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in categories)
                      _branchChip(context, strOf(mapOf(c)['name'])),
                  ],
                ),
              ],

              // 3) كل كورسات المنصة.
              if (courses.isNotEmpty) ...[
                const SizedBox(height: 20),
                SectionTitle(tr('كل الكورسات (${courses.length})'),
                    action: tr('الكتالوج'),
                    onAction: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const CatalogView()))),
                const SizedBox(height: 8),
                for (final c in courses) _courseRow(context, mapOf(c)),
              ],

              // 4) ما يميز المنصة.
              if (features.isNotEmpty) ...[
                const SizedBox(height: 20),
                SectionTitle(tr('ليه المنصة الدولية؟')),
                const SizedBox(height: 8),
                for (final f in features) _featureRow(mapOf(f)),
              ],

              // 5) المعلمون.
              if (teachers.isNotEmpty) ...[
                const SizedBox(height: 20),
                SectionTitle(tr('المعلمــون المتمــيزون')),
                const SizedBox(height: 8),
                for (final t in teachers) _teacherRow(context, mapOf(t)),
              ],

              // 6) آراء أولياء الأمور.
              if (testimonials.isNotEmpty) ...[
                const SizedBox(height: 20),
                SectionTitle(tr('آراء أوليــــاء الأمــــور')),
                const SizedBox(height: 8),
                for (final t in testimonials) _quoteCard(mapOf(t)),
              ],

              // 7) المدونة.
              if (blogs.isNotEmpty) ...[
                const SizedBox(height: 20),
                SectionTitle(tr('المجلة'),
                    action: tr('كل المقالات'),
                    onAction: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const BlogView()))),
                const SizedBox(height: 8),
                for (final b in blogs.take(3)) _blogRow(context, mapOf(b)),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _heroButton(BuildContext context, String label, VoidCallback onTap,
      {bool outlined = false, bool wide = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        alignment: wide ? Alignment.center : null,
        padding: EdgeInsets.symmetric(horizontal: wide ? 18 : 16, vertical: 9),
        decoration: BoxDecoration(
          color: outlined ? Colors.transparent : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: outlined
              ? Border.all(color: Colors.white.withOpacity(0.6))
              : null,
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: outlined ? Colors.white : Theme2.primary)),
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
          color: Colors.white,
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
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Theme2.border),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 117,
                child: MasarCourseCard(course: c, cacheWidth: 360),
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

  Widget _featureRow(Map<String, dynamic> f) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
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
          color: Colors.white,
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
        color: Colors.white,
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
            color: Colors.white,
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
  const _AdsStrip();

  @override
  State<_AdsStrip> createState() => _AdsStripState();
}

class _AdsStripState extends State<_AdsStrip> {
  List<BannerAd> _ads = const [];
  int _seconds = 5;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    try {
      await Api.loadSettings();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _ads = bannerAdsFromSettings(Api.settings);
      _seconds = bannerIntervalFromSettings(Api.settings);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_ads.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: BannerCarousel(ads: _ads, seconds: _seconds),
    );
  }
}
