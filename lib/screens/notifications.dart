import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import '../push.dart';
import '../widgets/shell.dart';
import '../i18n.dart';


/// The platform writes «يمكنك الآن حفظ شهادة الإتمام PDF», but the app saves the
/// certificate as an image and shares it — there is no PDF in the app. The last
/// sentence is rewritten here so the notification says what the app can do.
String _bodyText(Map<String, dynamic> n) {
  final body = strOf(n['body']);
  if (!body.contains('PDF')) return body;
  final cut = body.indexOf(tr('،'));
  final head = cut > 0 ? body.substring(0, cut + 1) : '';
  return tr('$head تقدر تحفظ شهادتك أو تشاركها من صفحة الشهادات.').trim();
}

class NotificationsView extends StatefulWidget {
  const NotificationsView({super.key});

  @override
  State<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<NotificationsView> {
  List<dynamic> _items = [];
  int _unread = 0;
  bool _loading = true;
  String? _error;
  bool _marking = false;
  bool _askedAgain = false;
  /// «لاحقاً»: the student said not now, so the card stays closed and nothing
  /// else in the app waits on notifications.
  bool _later = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Api.get('/api/me/notifications');
      if (!mounted) return;
      setState(() {
        _items = listOf(r['items']);
        _unread = intOf(r['unread']) ?? 0;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : tr('مش قادر أحمّل الإشعارات');
        _loading = false;
      });
    }
  }

  Future<void> _markAll() async {
    setState(() => _marking = true);
    try {
      await Api.post('/api/me/notifications/read', {
        'ids': _items.map((n) => strOf(mapOf(n)['id'])).toList(),
      });
    } catch (_) {}
    if (mounted) setState(() => _marking = false);
    await _load();
  }

  /// The banner shown when notifications are off: ask again, and if the phone
  /// keeps refusing, say where to turn them on.
  Widget _permissionCard() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme2.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Theme2.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.notifications_off_outlined,
                    size: 20, color: Theme2.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(tr('الإشعارات مقفولة'),
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Theme2.text)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
                _askedAgain
                    ? tr('افتح إعدادات الموبايل وفعّل الإشعارات لتطبيق المنصة، وبعدها ارجع هنا.')
                    : tr('عشان يوصلك إشعار أول ما ينزل درس جديد أو نتيجة امتحان.'),
                style: TextStyle(
                    fontSize: 12, height: 1.7, color: Theme2.muted)),
            const SizedBox(height: 10),
            // Ali (1 Jan): notifications are optional (Apple 4.5.4 / 5.1.2).
            // «لاحقاً» closes the card and the app keeps working as it is.
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: PrimaryButton(tr('فعّل الإشعارات ليصلك كل جديد'), onTap: () async {
                final ok = await Push.askPermission();
                if (!mounted) return;
                setState(() {
                  _askedAgain = !ok;
                });
                if (ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(tr('الإشعارات اتفعّلت'))));
                }
                    }),
                  ),
                ),
                const SizedBox(width: 10),
                TextButton(
                  onPressed: () => setState(() => _later = true),
                  child: Text(tr('لاحقاً'),
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Theme2.muted)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('الإشعارات'),
      child: RefreshIndicator(
        color: Theme2.primary,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
          children: [
            // Ali (1 Jan): if the phone refused notifications, the screen says
            // so and offers to ask again instead of staying silent.
            if (!Push.permissionGranted && !_later) _permissionCard(),
            if (_loading)
              const LoadingBox()
            else if (_error != null)
              MessageView(
                title: tr('مش قادر أحمّل الإشعارات'),
                detail: _error,
                actionTitle: tr('جرب تاني'),
                onAction: _load,
              )
            else ...[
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
                    // The header already says «الإشعارات»; the hero keeps the
                    // count only, so the title is written once (Ali, 31 Dec).
                    Text(
                        _unread > 0
                            ? tr('عندك $_unread إشعار جديد')
                            : tr('كل الإشعارات مقروءة'),
                        style: const TextStyle(
                            fontSize: 13, color: Color(0xE6FFFFFF))),
                    if (_unread > 0) ...[
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: _marking ? null : _markAll,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: Colors.white.withOpacity(0.5)),
                          ),
                          child: Text(_marking ? tr('جاري…') : tr('علّم الكل كمقروء'),
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (_items.isEmpty)
                MessageView(
                  icon: '🔔',
                  title: tr('مفيش إشعارات'),
                  detail: tr('هنا هتلاقي نتايج الامتحانات ورسايل المدرس.'),
                )
              else
                for (final item in _items) _notificationCard(mapOf(item)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _notificationCard(Map<String, dynamic> n) {
    final unread = boolOf(n['read']) != true;
    final link =
        strOf(n['link']).isNotEmpty ? strOf(n['link']) : strOf(n['url']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardBox(
        onTap: link.isEmpty ? null : () => Push.openLink(link),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (unread)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.only(left: 6),
                    decoration: BoxDecoration(
                        color: Theme2.primary, shape: BoxShape.circle),
                  ),
                Expanded(
                  child: Text(strOf(n['title']),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                ),
                Text(Fmt.shortDay(strOf(n['createdAt'])),
                    style:
                        TextStyle(fontSize: 11, color: Theme2.muted)),
              ],
            ),
            if (strOf(n['body']).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(_bodyText(n),
                    style: TextStyle(
                        fontSize: 13, color: Theme2.muted, height: 1.7)),
              ),
          ],
        ),
      ),
    );
  }
}
