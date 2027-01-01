import 'dart:io' show Platform;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../platform.dart';
import '../session.dart';
import '../ui.dart';
import 'shell.dart';
import 'student_avatar.dart';
import '../screens/blog.dart';
import '../screens/live.dart';
import '../screens/catalog.dart';
import '../screens/contact.dart';
import '../screens/menu.dart';
import '../i18n.dart';
import '../theme.dart';

/// The top bar from the current Android app (Ali's reference screenshot):
/// profile photo on the right, then the notification bell,
/// the share button and the menu button (the menu is the one filled with the
/// rose-to-navy gradient).
class MasarTopBar extends StatelessWidget implements PreferredSizeWidget {
  const MasarTopBar({
    super.key,
    this.title,
    this.onBack,
    this.onNotifications,
    this.onDashboard,
    this.onCourses,
    this.onExams,
    this.onAccount,
  });

  /// Screen name shown in the empty middle of the bar on pushed screens.
  /// The bar itself (menu, share, bell, photo) is the same on every screen.
  final String? title;
  final VoidCallback? onBack;
  final VoidCallback? onNotifications;
  final VoidCallback? onDashboard;
  final VoidCallback? onCourses;
  final VoidCallback? onExams;
  final VoidCallback? onAccount;

  @override
  Size get preferredSize => const Size.fromHeight(58);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme2.card,
      child: SafeArea(
        bottom: false,
        child: Container(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: Theme2.border)),
          ),
          child: Column(
            children: [
              SizedBox(
                height: 58,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      _avatar(context),
                      const SizedBox(width: 10),
                      Expanded(child: _titleArea(context)),
                      // Ali (1 Jan): one tap between the light and the dark
                      // direction; the choice is kept on the device.
                      _iconButton(
                          ThemeCtl.isDark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                          ThemeCtl.isDark
                              ? tr('الوضع النهاري')
                              : tr('الوضع الليلي'),
                          () => ThemeCtl.set(
                              ThemeCtl.isDark ? ThemeCtl.light : ThemeCtl.dark)),
                      const SizedBox(width: 8),
                      _iconButton(Icons.notifications_none, tr('الإشعارات'), () {
                        onNotifications?.call();
                      }),
                      const SizedBox(width: 8),
                      _iconButton(
                          Icons.share_outlined, tr('مشاركة التطبيق'), _share),
                      const SizedBox(width: 8),
                      _menuButton(context),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The three links the platform keeps in its header rather than its
  /// student menu.
  Widget _siteLinks(BuildContext context) {
    Widget link(String label, WidgetBuilder open) => Expanded(
          child: InkWell(
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: open)),
            child: SizedBox(
              height: 32,
              child: Center(
                child: Text(label,
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Theme2.navy)),
              ),
            ),
          ),
        );
    return SizedBox(
      height: 32,
      child: Row(
        children: [
          const SizedBox(width: 4),
          link(tr('الكورسات'), (_) => const CatalogView()),
          _linkDivider(),
          link(tr('الجلسات المباشرة'),
              (_) => const LiveListView(allPlatform: true)),
          _linkDivider(),
          link(tr('تواصل معنا'), (_) => const ContactView()),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _linkDivider() => Container(
        width: 1,
        height: 14,
        color: Theme2.border,
      );

  /// The greeting from the dashboard moved here: «أهلاً 👋 <الاسم الأول>» on
  /// the root screens (Ali, 31 Dec: no «صباح الخير», first name only; 1 Jan:
  /// the hand right after «أهلاً» and the name after it), the screen name on a
  /// pushed one.
  String get _greeting => tr('أهلاً');

  Widget _titleArea(BuildContext context) {
    final t = (title ?? '').trim();
    if (t.isEmpty && onBack == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_greeting,
                maxLines: 1,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Theme2.navy)),
            const SizedBox(width: 4),
            // Ali (1 Jan): a small hand right after «أهلاً», waving once when
            // the screen opens and then keeping still, then the student's name.
            const WaveHand(),
            if (Session.i.firstName.isNotEmpty) ...[
              const SizedBox(width: 6),
              Flexible(
                child: Text(Session.i.firstName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Theme2.navy)),
              ),
            ],
          ],
        ),
      );
    }
    return Row(
      children: [
        if (onBack != null)
          InkResponse(
            onTap: onBack,
            radius: 22,
            child: Padding(
              padding: EdgeInsets.all(6),
              // The back arrow points the way the language reads: right in
            // Arabic, left in English (Ali, 1 Jan).
            child: Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.arrow_forward
                    : Icons.arrow_back,
                size: 22,
                color: Theme2.navy),
            ),
          ),
        Expanded(
          child: Text(
            t,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Theme2.navy),
          ),
        ),
      ],
    );
  }

  /// The avatar opens «حسابي», the same tab as the account row in the menu.
  Widget _avatar(BuildContext context) {
    final u = Session.i.user ?? <String, dynamic>{};
    final photo = strOf(u['photo']);
    return InkWell(
      onTap: onAccount ?? () => openAccount(context),
      customBorder: const CircleBorder(),
      child: _avatarImage(photo),
    );
  }

  // The header shows the student's own photo, and the first letter of his
  // name when the account has none - never the owner's picture (Ali, 1 Jan).
  Widget _avatarImage(String photo) => StudentAvatar(size: 42, photo: photo);

  Widget _iconButton(IconData icon, String tooltip, VoidCallback onTap) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 22, color: Theme2.navy.withOpacity(0.75)),
        ),
      ),
    );
  }

  Widget _menuButton(BuildContext context) {
    // Ali (1 Jan): the button keeps its three bars whether the menu is open or
    // not - it opens and closes, but the icon never turns into ✕.
    return Tooltip(
      message: tr('القائمة'),
      child: InkWell(
        onTap: () => _menuSheet(context),
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(Icons.menu, size: 23, color: Theme2.navy.withOpacity(0.75)),
        ),
      ),
    );
  }

  void _share() {
    // Each store gets its own link, straight from the platform's app-config:
    // Android → Play, Windows → Microsoft Store, mac → its own link. The iOS
    // build never points at another platform's store (App Review 2.3.10), and
    // a platform with no link yet shares the platform's own site.
    final links = mapOf(Api.appConfig['links']);
    String link;
    if (kIsIOS) {
      link = kSiteUrl;
    } else if (Platform.isWindows) {
      link = strOf(links['windows']).trim();
    } else if (Platform.isMacOS) {
      link = strOf(links['mac']).trim();
    } else {
      link = strOf(links['android']).trim();
    }
    if (link.isEmpty) {
      link = Platform.isAndroid
          ? 'https://play.google.com/store/apps/details?id=com.alielian.app'
          : kSiteUrl;
    }
    Share.share(
      tr('تطبيق منصة علي عليان الدولية — اللغة العربية للمناهج الدولية\n$link'),
      subject: tr('منصة علي عليان الدولية'),
    );
  }


  /// The side menu from the Android app: four card rows, then «حسابي» and
  /// «تسجيل الخروج». Everything it opens stays inside the app.
  void _menuSheet(BuildContext context) => toggleMenu(
        context,
        onHome: onDashboard,
        onCourses: onCourses,
        onAccount: onAccount,
      );
}


/// 👋 next to the greeting: three small waves when it first appears, then it
/// rests. Nothing moves after that, so it never distracts from the name.
class WaveHand extends StatefulWidget {
  const WaveHand({super.key, this.size = 15});
  final double size;

  @override
  State<WaveHand> createState() => _WaveHandState();
}

class _WaveHandState extends State<WaveHand>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        // Three swings that die out: sin over the run, damped to zero.
        final t = _c.value;
        final damp = (1 - t).clamp(0.0, 1.0);
        final angle = t >= 1 ? 0.0 : 0.28 * damp * math.sin(t * math.pi * 6);
        return Transform.rotate(angle: angle, child: child);
      },
      child: Text('👋', style: TextStyle(fontSize: widget.size)),
    );
  }
}
