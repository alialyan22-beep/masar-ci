import 'package:flutter/material.dart';

import '../main.dart' show openUrl;
import '../platform.dart';
import '../session.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import 'platform_home.dart';
import 'account.dart';
import 'blog.dart';
import 'catalog.dart';
import 'tools.dart';
import 'books.dart';
import 'live.dart';
import 'contact.dart';
import 'orders.dart';
import '../i18n.dart';

/// «القائمة الجانبية» — الكورسات المجانية، الجلسات المباشرة، طلباتي، كتبي،
/// الأدوات، المجلة، تواصل معنا، حسابي، تسجيل الخروج. لوحة التحكم وامتحاناتي
/// ومحادثاتي في الشريط اللي تحت، والتقويم والبحث ولوحة المتصدرين جوه لوحة
/// التحكم.
class MenuView extends StatelessWidget {
  const MenuView({
    super.key,
    this.onHome,
    this.onCourses,
    this.onAccount,
  });

  final VoidCallback? onHome;
  final VoidCallback? onCourses;
  final VoidCallback? onAccount;

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      backgroundColor: Theme2.bg,
      child: ListView(
        // The whole menu, including «تسجيل الخروج», has to fit one screen:
        // rows sit tight on Android and only the small tail padding is left.
        padding: EdgeInsets.fromLTRB(20, kIsIOS ? 26 : 18, 20, kIsIOS ? 140 : 24),
        children: [
          // Ali's order (28 Dec): free courses, live sessions, orders, books,
          // tools, the magazine, contact, then logout. لوحة التحكم وامتحاناتي
          // وحسابي ومحادثاتي والتقويم والبحث ولوحة المتصدرين are not here:
          // the first four live in the bottom bar, the calendar, the search
          // and the leaderboard live inside لوحة التحكم.
          // «الرئيسية» moved here from the bottom bar (Ali, 30 Dec): the bar
          // now carries لوحة التحكم، كورساتي، امتحاناتي، محادثاتي، حسابي.
          _row(context, Icons.home_outlined, tr('الرئيسية'), () {
            Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const PlatformHomeView()));
          }),
          _row(context, Icons.card_giftcard, tr('الكورسات المجانية'), () {
            Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const FreeCoursesView()));
          }),
          _row(context, Icons.videocam_outlined, tr('الجلسات المباشرة'), () {
            Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const LiveListView(allPlatform: true)));
          }),
          _row(context, Icons.receipt_long, tr('طلباتي'), () {
            Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const OrdersView()));
          }),
          // Ali (30 Dec): «كتبي» follows the platform's /store — الكتب
          // والملازم plus the student's own library — not a library screen of
          // its own.
          _row(context, Icons.storefront, tr('كتبي'), () {
            Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BooksView()));
          }),
          _row(context, Icons.handyman, tr('الأدوات'), () {
            Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ToolsView()));
          }),
          _row(context, Icons.article_outlined, tr('المجلة'), () {
            Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BlogView()));
          }),
          _row(context, Icons.support_agent, tr('تواصل معنا'), () {
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const ContactView()));
          }),
          // App Review 5.1.1(i): the privacy policy has to be reachable
          // inside the app, not only in App Store Connect.
          if (kIsIOS)
            _row(context, Icons.privacy_tip_outlined, tr('سياسة الخصوصية'), () {
              openUrl(kPrivacyUrl);
            }),
          // Arabic / English, one tap from anywhere: the same switch that
          // lives in «حسابي», put where the student actually looks.
          ValueListenableBuilder<String>(
            valueListenable: I18n.lang,
            builder: (context, lang, _) => _row(
              context,
              Icons.translate,
              '${tr('اللغة')}: ${I18n.isEn ? tr('English') : tr('العربية')}',
              () async {
                await I18n.toggle();
                if (context.mounted) Navigator.of(context).maybePop();
              },
            ),
          ),
          _row(context, Icons.person, tr('حسابي'), () {
            final nav = Navigator.of(context);
            nav.pop();
            if (onAccount != null) {
              onAccount!();
            } else {
              nav.push(MaterialPageRoute(builder: (_) => const AccountView()));
            }
          }),
          SizedBox(height: kIsIOS ? 12 : 18),
          Divider(height: 1, color: Theme2.border),
          SizedBox(height: kIsIOS ? 12 : 18),
          _row(context, Icons.logout, tr('تسجيل الخروج'), () {
            Session.i.logout();
            Navigator.of(context).maybePop();
          }, danger: true),
        ],
      ),
    );
  }

  Widget _row(
      BuildContext context, IconData icon, String label, VoidCallback onTap,
      {bool danger = false}) {
    final color = danger ? Theme2.danger : Theme2.navy;
    return Padding(
      // iOS carries one more row (the privacy policy), so the rows sit a
      // little tighter there and the whole menu still fits one screen.
      padding: EdgeInsets.only(bottom: kIsIOS ? 10 : 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding:
              EdgeInsets.symmetric(horizontal: 18, vertical: kIsIOS ? 12 : 11),
          decoration: BoxDecoration(
            color: danger ? Colors.white : Theme2.cardAlt,
            borderRadius: BorderRadius.circular(14),
            border:
                danger ? Border.all(color: Theme2.danger, width: 1.4) : null,
          ),
          child: Row(
            children: [
              Icon(icon, size: 21, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label,
                    style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: color)),
              ),
              if (!danger)
                Icon(Icons.chevron_left, size: 17, color: Theme2.muted),
            ],
          ),
        ),
      ),
    );
  }
}
