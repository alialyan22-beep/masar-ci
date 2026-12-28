import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../api.dart';
import '../platform.dart';
import '../ui.dart';
import 'books.dart';
import 'pdf_view.dart';
import 'contact.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

/// «كتبي» — the student's library from /api/student/library.
/// الكتب والملازم are never sold inside the app: the way to reach them is the site
/// and a direct line to the teacher.
class LibraryView extends StatelessWidget {
  const LibraryView({super.key});

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('كتبي'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          PageHeader(
            icon: '\u{1F4D6}',
            title: tr('كتبي'),
            subtitle: tr('متابعة طلبات الكتب وفتح الملفات الرقمية'),
          ),
          const SizedBox(height: 14),
          CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('الكتب والملازم موجودة جوه التطبيق.'),
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(
                    kIsIOS
                        ? tr('للاستفسار عن توفر الكتب، كلّم الدعم.')
                        : tr('لو محتاج كتاب أو ملزمة، كلّمنا ونقولك المتاح.'),
                    style: TextStyle(fontSize: 12, color: Theme2.muted)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: ElevatedButton(
                          onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const BooksView())),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme2.primary.withOpacity(0.10),
                            foregroundColor: Theme2.primary,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          child: Text(kIsIOS ? tr('الكتب والملازم') : tr('الموقع'),
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: ElevatedButton(
                          onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const ContactView())),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme2.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          child: Text(tr('تواصل معنا'),
                              style: TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Loader(
            errorTitle: tr('مش قادر أحمّل المكتبة'),
            load: () => Api.get('/api/student/library'),
            builder: (context, d) {
              final products = listOf(d['products']);
              if (products.isEmpty) {
                return MessageView(
                  icon: '📚',
                  title: tr('المكتبة فاضية'),
                  detail: tr('الكتب والملازم اللي تشترك فيها هتظهر هنا.'),
                );
              }
              return Column(
                children: [
                  for (final p in products)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _productCard(mapOf(p)),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _productCard(Map<String, dynamic> p) {
    return Builder(
      builder: (context) => CardBox(
        child: Row(
          children: [
            RemoteImage(strOf(p['image']), height: 70, width: 70, corner: 10),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strOf(p['title']),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600)),
                  if (strOf(p['description']).isNotEmpty)
                    Text(strOf(p['description']),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12, color: Theme2.muted)),
                  if (strOf(p['fileUrl']).isNotEmpty)
                    GestureDetector(
                      onTap: () => _openFile(context, mapOf(p)),
                      child: Text(tr('افتح الملف'),
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Theme2.primary)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Library files open inside the app, never in the browser.
  Future<void> _openFile(BuildContext context, Map<String, dynamic> p) async {
    final url = Api.abs(strOf(p['fileUrl']));
    if (url.isEmpty) return;
    final name = strOf(p['title']);
    final isPdf =
        url.toLowerCase().contains('.pdf') || strOf(p['kind']) == 'pdf';
    if (isPdf) {
      final messenger = ScaffoldMessenger.of(context);
      final navigator = Navigator.of(context);
      try {
        final bytes = await Api.download(url);
        if (!navigator.mounted) return;
        await openPdfInApp(navigator.context, Uint8List.fromList(bytes),
            title: name.isEmpty ? tr('ملف المكتبة') : name);
      } catch (_) {
        messenger.showSnackBar(
            SnackBar(content: Text(tr('تعذر فتح الملف'))));
      }
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ShellScaffold(
        title: name.isEmpty ? tr('ملف المكتبة') : name,
        backgroundColor: Colors.black,
        child: InteractiveViewer(
          child: Center(
            child: Image.network(url,
                headers: {
                  'cookie': Api.cookieHeader,
                  'user-agent': Api.userAgent,
                },
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Text(tr('تعذر عرض الملف'),
                    style: TextStyle(color: Colors.white70))),
          ),
        ),
      ),
    ));
  }
}
