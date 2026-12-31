import 'package:flutter/material.dart';

import '../main.dart' show openWhatsApp;
import '../ui.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

/// صفحة الكتاب: بتتفتح من كارت الكتاب في «الكتب والملازم».
///
/// Ali (31 Dec): صورة الكتاب واسمه وتفاصيله، وزرار «تواصل مع الدعم». مفيش سعر
/// ومفيش شراء جوه التطبيق، ومفيش أي نص من عندنا — كل اللي بيتعرض جاي من بيانات
/// الكتاب على المنصة.
class BookDetailView extends StatelessWidget {
  const BookDetailView(
      {super.key, required this.product, this.categoryName = ''});

  final Map<String, dynamic> product;

  /// The book's category name as the platform has it («النيـــل»، «I G C S E»…).
  final String categoryName;

  @override
  Widget build(BuildContext context) {
    final image = strOf(product['image']);
    final title = strOf(product['title']).trim();
    final description = strOf(product['description']).trim();
    final grade = strOf(product['cardGrade']).trim();
    final count = strOf(product['cardCount']).trim();
    final chips = listOf(product['cardChips'])
        .map((e) => strOf(e).trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final files = listOf(product['files'])
        .map(mapOf)
        .map((f) => strOf(f['name']).trim())
        .where((e) => e.isNotEmpty)
        .toList();

    Widget row(String label, String value) {
      if (value.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 96,
              child: Text(label,
                  style: TextStyle(fontSize: 12.5, color: Theme2.muted)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(value,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      height: 1.6,
                      color: Theme2.text)),
            ),
          ],
        ),
      );
    }

    return ShellScaffold(
      title: tr('الكتاب'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Theme2.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Theme2.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (image.isNotEmpty)
                          AspectRatio(
                            aspectRatio: 10 / 9,
                            child: RemoteImage(image,
                                height: double.infinity, fit: BoxFit.cover),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (title.isNotEmpty)
                                Text(title,
                                    style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        height: 1.4,
                                        color: Theme2.text)),
                              if (chips.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (var i = 0; i < chips.length; i++)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF1F5F9),
                                          borderRadius:
                                              BorderRadius.circular(99),
                                          border: Border.all(
                                              color: const Color(0xFFE2E8F0)),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                                i == 0
                                                    ? Icons.bookmark
                                                    : Icons.school,
                                                size: 12,
                                                color:
                                                    const Color(0xFF334155)),
                                            const SizedBox(width: 4),
                                            Text(chips[i],
                                                style: const TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        Color(0xFF334155))),
                                          ],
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
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    decoration: BoxDecoration(
                      color: Theme2.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Theme2.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        row(tr('الصف'), grade),
                        row(tr('التصنيف'), categoryName),
                        row(tr('الوصف'), description),
                        row(tr('المحتوى'), count),
                        row(tr('الملفات'), files.join(' · ')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                      height: 46,
                      child: PrimaryButton(tr('تواصل مع الدعم'),
                          onTap: openWhatsApp)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
