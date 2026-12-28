import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import 'books.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

class OrdersView extends StatelessWidget {
  const OrdersView({super.key});

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('طلباتي'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          Loader(
            errorTitle: tr('مش قادر أحمّل الطلبات'),
            load: () => Api.get('/api/student/orders'),
            builder: (context, d) {
              final orders = listOf(d['orders']);
              if (orders.isEmpty) {
                return MessageView(
                  icon: '🧾',
                  title: tr('مفيش طلبات'),
                  detail: tr('لما تشترك في كورس هيظهر هنا.'),
                );
              }
              return Column(
                children: [
                  for (final o in orders) _card(mapOf(o)),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BooksView())),
            child: Text(tr('شوف الكتب والملازم'),
                style: TextStyle(
                    fontSize: 13,
                    color: Theme2.primary,
                    fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _card(Map<String, dynamic> o) {
    final status = strOf(o['status']);
    final paid = ['paid', 'approved', 'completed'].contains(status);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(tr('طلب ${strOf(o['number'])}'),
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700)),
                ),
                Pill(
                  _statusLabel(status),
                  color: paid ? Theme2.ok : Theme2.accent,
                  bg: (paid ? Theme2.ok : Theme2.accent).withOpacity(.12),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(strOf(o['content']),
                style: TextStyle(fontSize: 13, color: Theme2.text)),
            const SizedBox(height: 6),
            Row(
              children: [
                const Spacer(),
                Text(Fmt.shortDay(strOf(o['createdAt'])),
                    style:
                        TextStyle(fontSize: 11, color: Theme2.muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// The platform's own status words (app.js ordSt), so the app never shows a
  /// raw English status.
  String _statusLabel(String raw) {
    switch (raw.toLowerCase()) {
      case 'free':
        return tr('مجاني');
      case 'pending':
        return tr('قيد الانتظار');
      case 'paid':
        return tr('مدفوع');
      case 'failed':
        return tr('فاشل');
      case 'cancelled':
      case 'canceled':
        return tr('ملغي');
      case 'refunded':
        return tr('مسترد');
      case 'approved':
        return tr('مقبول');
      case 'completed':
        return tr('مكتمل');
      case 'rejected':
        return tr('مرفوض');
      default:
        return raw.isEmpty ? '—' : raw;
    }
  }
}
