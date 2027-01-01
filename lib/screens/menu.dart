import 'package:flutter/material.dart';

import '../api.dart';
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

/// True while the side menu page is on screen. The hamburger that opens it is
/// the same tap that closes it, in Arabic and in English (Ali, 1 Jan).
final ValueNotifier<bool> menuOpen = ValueNotifier<bool>(false);

Future<void> toggleMenu(
  BuildContext context, {
  VoidCallback? onHome,
  VoidCallback? onCourses,
  VoidCallback? onAccount,
}) async {
  if (menuOpen.value) {
    Navigator.of(context).maybePop();
    return;
  }
  menuOpen.value = true;
  final menu = MenuView(
    onHome: onHome,
    onCourses: onCourses,
    onAccount: onAccount,
  );
  try {
    // Ali (2 Jan): on a wide window the menu is a panel down the side, a
    // quarter of the page at most, and the page stays visible behind it. The
    // phone keeps the full page it had.
    if (!kIsDesktop) {
      await Navigator.of(context).push(PageRouteBuilder(
        opaque: true,
        pageBuilder: (_, __, ___) => menu,
      ));
      return;
    }
    await Navigator.of(context).push(PageRouteBuilder(
      opaque: false,
      barrierColor: Colors.black.withOpacity(0.35),
      barrierDismissible: true,
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (ctx, _, __) {
        final w = MediaQuery.sizeOf(ctx).width;
        final panelWidth = (w * 0.25).clamp(280.0, 380.0);
        return Stack(
          children: [
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: panelWidth,
              child: Material(
                color: Theme2.bg,
                child: SafeArea(child: menu),
              ),
            ),
          ],
        );
      },
    ));
  } finally {
    menuOpen.value = false;
  }
}

class _MenuItem {
  _MenuItem(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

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
          ..._rows(context),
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

  /// The menu rows, in the order the platform sends them (app.nav): a label, an
  /// icon name, an order and a show flag per id. Anything it does not send
  /// keeps the row exactly as the app ships it, so a missing block changes
  /// nothing.
  List<Widget> _rows(BuildContext context) {
    final items = <String, _MenuItem>{
      'home': _MenuItem(
        Icons.home_outlined,
        tr('الرئيسية'),
        () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const PlatformHomeView())),
      ),
      'freeCourses': _MenuItem(
        Icons.card_giftcard,
        tr('الكورسات المجانية'),
        () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const FreeCoursesView())),
      ),
      'live': _MenuItem(
        Icons.videocam_outlined,
        tr('الجلسات المباشرة'),
        () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const LiveListView(allPlatform: true))),
      ),
      'orders': _MenuItem(
        Icons.receipt_long,
        tr('طلباتي'),
        () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const OrdersView())),
      ),
      'store': _MenuItem(
        Icons.storefront,
        tr('كتبي'),
        () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const BooksView())),
      ),
      'tools': _MenuItem(
        Icons.handyman,
        tr('الأدوات'),
        () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ToolsView())),
      ),
      'blog': _MenuItem(
        Icons.article_outlined,
        tr('المجلة'),
        () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const BlogView())),
      ),
      'contact': _MenuItem(
        Icons.support_agent,
        tr('تواصل معنا'),
        () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ContactView())),
      ),
      // App Review 5.1.1(i) wants it inside the app on iOS; Ali (1 Jan) wants
      // the same row on every platform, not only there.
      'privacy': _MenuItem(
        Icons.privacy_tip_outlined,
        tr('سياسة الخصوصية'),
        () => openUrl(kPrivacyUrl),
      ),
      'account': _MenuItem(
        Icons.person,
        tr('حسابي'),
        () {
          final nav = Navigator.of(context);
          nav.pop();
          if (onAccount != null) {
            onAccount!();
          } else {
            nav.push(MaterialPageRoute(builder: (_) => const AccountView()));
          }
        },
      ),
    };

    // The platform's own list: order, wording, icon and visibility.
    final order = <String, int>{
      for (var i = 0; i < items.length; i++) items.keys.elementAt(i): i
    };
    final hidden = <String>{};
    final labels = <String, String>{};
    final icons = <String, IconData>{};
    // The block only counts as the app's menu when it carries ids that exist
    // only in the app (طلباتي / حسابي / الأدوات / تسجيل الخروج). Until then the
    // platform's public-site menu is left alone and the drawer keeps its own.
    const appOnly = {'orders', 'account', 'logout', 'freeCourses', 'tools'};
    final nav = Api.appNav;
    final isAppMenu = nav.any((r) => appOnly.contains(strOf(r['id']).trim()));
    for (final row in isAppMenu ? nav : const <Map<String, dynamic>>[]) {
      final id = strOf(row['id']).trim();
      if (id.isEmpty || !items.containsKey(id)) continue;
      if (boolOf(row['show']) == false) hidden.add(id);
      final label = strOf(row['label']).trim();
      if (label.isNotEmpty) labels[id] = label;
      final icon = _iconFor(strOf(row['icon']));
      if (icon != null) icons[id] = icon;
      final o = intOf(row['order']);
      if (o != null) order[id] = o;
    }

    final out = <Widget>[];
    final ids = items.keys.where((id) => !hidden.contains(id)).toList()
      ..sort((a, b) => (order[a] ?? 0).compareTo(order[b] ?? 0));
    for (final id in ids) {
      final item = items[id]!;
      // Arabic / English, one tap from anywhere: the same switch that lives in
      // «حسابي», put where the student actually looks.
      if (id == 'language') continue;
      out.add(_row(
          context, icons[id] ?? item.icon, _label(id, item, labels), item.onTap));
    }
    // The language row sits just before «حسابي», as it always has.
    final lang = _MenuItem(Icons.translate, tr('اللغة'), () {});
    final langRow = ValueListenableBuilder<String>(
      valueListenable: I18n.lang,
      builder: (context, langCode, _) => _row(
        context,
        icons['language'] ?? lang.icon,
        '${_label('language', lang, labels)}: '
        '${I18n.isEn ? tr('English') : tr('العربية')}',
        () async {
          await I18n.toggle();
          if (context.mounted) Navigator.of(context).maybePop();
        },
      ),
    );
    if (!hidden.contains('language')) {
      // Ali (1 Jan): the tail runs «تواصل معنا» → «اللغة» → «سياسة الخصوصية»
      // → «حسابي», so the language sits right before the privacy row when it
      // is there, and before «حسابي» otherwise.
      var at = ids.indexOf('privacy');
      if (at < 0) at = ids.indexOf('account');
      out.insert(at < 0 ? out.length : at, langRow);
    }
    return out;
  }

  /// The platform sends the Arabic wording only, so an English app would keep
  /// reading Arabic in the drawer (Ali, 1 Jan). In English the app's own
  /// translation wins; in Arabic the platform's wording is kept.
  String _label(String id, _MenuItem item, Map<String, String> labels) {
    final platform = (labels[id] ?? '').trim();
    if (!I18n.isEn && platform.isNotEmpty) return platform;
    return item.label;
  }

  /// The platform sends a Font Awesome name («fas fa-home») or a plain name
  /// («home»); both map onto the app's own Material icon.
  IconData? _iconFor(String raw) {
    if (raw.trim().isEmpty) return null;
    final name = raw
        .replaceAll('fas', '')
        .replaceAll('far', '')
        .replaceAll('fa-', '')
        .trim()
        .toLowerCase();
    const map = <String, IconData>{
      'home': Icons.home_outlined,
      'house': Icons.home_outlined,
      'gift': Icons.card_giftcard,
      'free': Icons.card_giftcard,
      'video': Icons.videocam_outlined,
      'receipt': Icons.receipt_long,
      'orders': Icons.receipt_long,
      'store': Icons.storefront,
      'book': Icons.storefront,
      'tools': Icons.handyman,
      'handyman': Icons.handyman,
      'pen': Icons.article_outlined,
      'article': Icons.article_outlined,
      'blog': Icons.article_outlined,
      'headset': Icons.support_agent,
      'support': Icons.support_agent,
      'envelope': Icons.support_agent,
      'shield': Icons.privacy_tip_outlined,
      'privacy': Icons.privacy_tip_outlined,
      'language': Icons.translate,
      'translate': Icons.translate,
      'user': Icons.person,
      'person': Icons.person,
      'account': Icons.person,
      'sign-out': Icons.logout,
      'logout': Icons.logout,
    };
    return map[name];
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
