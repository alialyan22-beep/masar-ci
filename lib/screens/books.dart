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

  Widget _productCard(Map<String, dynamic> p) {
    final image = strOf(p['image']);
    final description = strOf(p['description']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CardBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (image.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child:
                        RemoteImage(image, height: 88, width: 66, corner: 10),
                  ),
                if (image.isNotEmpty) const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strOf(p['title']),
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700)),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(description,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 12,
                                color: Theme2.muted,
                                height: 1.7)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: openWhatsApp,
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  backgroundColor: const Color(0x1425D366),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.chat_bubble_outline,
                        size: 15, color: Color(0xFF128C4A)),
                    SizedBox(width: 6),
                    Text(tr('اسأل عن السعر'),
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF128C4A))),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
