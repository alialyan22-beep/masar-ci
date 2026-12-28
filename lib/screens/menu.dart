import 'package:flutter/material.dart';

import '../main.dart' show openUrl;
import '../platform.dart';
import '../session.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import 'blog.dart';
import 'catalog.dart';
import 'tools.dart';
import 'library.dart';
import 'live.dart';
import 'contact.dart';
import 'orders.dart';
import 'leaderboard.dart';
import '../i18n.dart';

/// «القائمة الجانبية» — جلساتي المباشرة، تواصل معنا، الكورسات المجانية،
/// المجلة، طلباتي، كتبي، لوحة المتصدرين، محادثات المعلمين، الأدوات، تسجيل
/// الخروج. لوحة التحكم وامتحاناتي وحسابي والتقويم والبحث مش هنا: التلاتة
/// الأولى في الشريط اللي تحت، والبحث موجود جوه كورساتي وامتحاناتي.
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
        // The floating contact button sits over the bottom of the page: the
        // trailing space keeps «تسجيل الخروج» clear of it.
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 140),
        children: [
          // الجلسات المباشرة وتواصل معنا were the second row of the old top
          // bar; the bar is one row now, so they live here.
          _row(context, Icons.videocam_outlined, tr('الجلسات المباشرة'), () {
            Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const LiveListView(allPlatform: true)));
          }),
          _row(context, Icons.support_agent, tr('تواصل معنا'), () {
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const ContactView()));
          }),
          _row(context, Icons.card_giftcard, tr('الكورسات المجانية'), () {
            Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const FreeCoursesView()));
          }),
          _row(context, Icons.article_outlined, tr('المجلة'), () {
            Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BlogView()));
          }),
          _row(context, Icons.receipt_long, tr('طلباتي'), () {
            Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const OrdersView()));
          }),
          _row(context, Icons.storefront, tr('كتبي'), () {
            Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LibraryView()));
          }),
          _row(context, Icons.leaderboard, tr('لوحة المتصدرين'), () {
            Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LeaderboardView()));
          }),
          _row(context, Icons.forum, tr('محادثات المعلمين'), () {
            Navigator.of(context).pop();
            goBottomTab(3);
          }),
          _row(context, Icons.handyman, tr('الأدوات'), () {
            Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ToolsView()));
          }),
          // App Review 5.1.1(i): the privacy policy has to be reachable
          // inside the app, not only in App Store Connect.
          if (kIsIOS)
            _row(context, Icons.privacy_tip_outlined, tr('سياسة الخصوصية'), () {
              openUrl(kPrivacyUrl);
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
      padding: EdgeInsets.only(bottom: kIsIOS ? 10 : 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding:
              EdgeInsets.symmetric(horizontal: 18, vertical: kIsIOS ? 12 : 15),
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
