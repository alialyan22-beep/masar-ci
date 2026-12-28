import 'package:flutter/material.dart';

import '../screens/account.dart';
import '../screens/notifications.dart';
import '../platform.dart';
import '../ui.dart';
import 'top_bar.dart';
import '../i18n.dart';

/// One bar only: the five tabs at the bottom, the same on every screen.
final GlobalKey<NavigatorState> appNavKey = GlobalKey<NavigatorState>();
final ValueNotifier<int> appBottomTab = ValueNotifier<int>(0);

/// The five tabs. English uses the short forms so nothing is cut on the bar.
const List<String> _enTabLabels = [
  'Home',
  'Courses',
  'Exams',
  'Chats',
  'Dashboard',
];

List<String> get kBottomLabels => I18n.isEn
    ? _enTabLabels
    : [
        tr('الرئيسية'),
        tr('كورساتي'),
        tr('امتحاناتي'),
        tr('محادثاتي'),
        tr('لوحة التحكم'),
      ];

const List<List<IconData>> kBottomIcons = [
  [Icons.home_outlined, Icons.home],
  [Icons.menu_book_outlined, Icons.menu_book],
  [Icons.assignment_outlined, Icons.assignment],
  [Icons.forum_outlined, Icons.forum],
  [Icons.dashboard_outlined, Icons.dashboard],
];

/// «حسابي» is a page now, not a tab: the drawer row and the top-bar avatar
/// both open it here.
void openAccount(BuildContext context) {
  Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => const AccountView()));
}

/// Switch to one of the five tabs and pop back to the root screen.
void goBottomTab(int i) {
  appBottomTab.value = i;
  final nav = appNavKey.currentState;
  if (nav != null) {
    nav.popUntil((r) => r.isFirst);
  }
}

void openNotifications(BuildContext context) {
  Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => const NotificationsView()));
}

/// Marks the area already inside the app chrome, so a screen that lives inside
/// the tabs does not draw a second bar.
class ShellHost extends InheritedWidget {
  const ShellHost({super.key, required super.child});

  static bool of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<ShellHost>() != null;

  @override
  bool updateShouldNotify(ShellHost oldWidget) => false;
}

/// Which icon treatment the bottom bar shows. Ali is choosing between three:
/// 1 soft pill behind the active icon, 2 a rounded chip for every tab, 3 a
/// lifted filled circle for the active tab. All three keep every icon coloured
/// instead of the faded grey it used to be.
final ValueNotifier<int> navStyle = ValueNotifier<int>(1);

/// How many exams the student still has to sit; drives the badge on the
/// «امتحاناتي» tab. Zero hides the badge.
final ValueNotifier<int> examBadge = ValueNotifier<int>(0);

/// The five bottom tabs, identical everywhere.
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({super.key, this.onTap});

  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: appBottomTab,
      builder: (context, index, _) => ValueListenableBuilder<int>(
        valueListenable: navStyle,
        builder: (context, style, __) => Container(
          decoration: BoxDecoration(
            color: Theme2.card,
            border: Border(top: BorderSide(color: Theme2.border)),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 64,
              child: Row(
                children: [
                  for (var i = 0; i < kBottomLabels.length; i++)
                    Expanded(child: _tab(i, i == index, style)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(int i, bool active, int style) {
    final label = kBottomLabels[i];
    final icon = active ? kBottomIcons[i][1] : kBottomIcons[i][0];
    // Never a washed-out grey: an inactive tab keeps the brand navy, just
    // lighter than the active one.
    final idle = Theme2.navy.withOpacity(0.66);

    Widget glyph(double size, Color color) =>
        Icon(icon, size: size, color: color);

    Widget caption(Color color, {bool bold = false}) => Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: I18n.isEn ? 9.5 : 10.5,
              height: 1.1,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: color,
            ),
          ),
        );

    Widget body;
    switch (style) {
      case 2:
        // A rounded chip for every tab: soft card for the idle ones, the brand
        // colour for the one in use.
        body = Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 34,
              height: 30,
              decoration: BoxDecoration(
                color: active ? Theme2.primary : Theme2.cardAlt,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                    color: active ? Theme2.primary : Theme2.border, width: 1),
                boxShadow: active
                    ? [
                        BoxShadow(
                            color: Theme2.primary.withOpacity(0.32),
                            blurRadius: 10,
                            offset: const Offset(0, 3)),
                      ]
                    : null,
              ),
              child: Center(
                  child: glyph(19, active ? Colors.white : idle)),
            ),
            caption(active ? Theme2.primary : idle, bold: active),
          ],
        );
        break;
      case 3:
        // The active tab lifts out of the bar as a filled circle; the rest stay
        // drawn in the brand navy.
        body = Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              transform: Matrix4.translationValues(0, active ? -7 : 0, 0),
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: active ? Theme2.primary : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                    color: active ? Colors.white : Colors.transparent,
                    width: 2),
                boxShadow: active
                    ? [
                        BoxShadow(
                            color: Theme2.primary.withOpacity(0.45),
                            blurRadius: 14,
                            offset: const Offset(0, 5)),
                      ]
                    : null,
              ),
              child: Center(child: glyph(active ? 21 : 23, active ? Colors.white : idle)),
            ),
            caption(active ? Theme2.primary : idle, bold: active),
          ],
        );
        break;
      default:
        // A soft brand pill behind the active icon; every icon stays coloured.
        body = Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: active ? Theme2.primary.withOpacity(0.14) : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: glyph(23, active ? Theme2.primary : idle),
            ),
            caption(active ? Theme2.primary : idle, bold: active),
          ],
        );
    }

    Widget tap(Widget child) => InkWell(
          onTap: () => (onTap ?? goBottomTab)(i),
          child: child,
        );

    if (i != 2) return tap(body);
    // «امتحاناتي» carries the count of exams still to sit, like the platform's
    // own reminder. Nothing is drawn when the count is zero. The badge hangs
    // on the icon itself, not on the tab's edge, so the five tabs keep exactly
    // the same space between them (Ali, 28 Dec).
    return ValueListenableBuilder<int>(
      valueListenable: examBadge,
      builder: (context, due, child) {
        if (due <= 0) return tap(child!);
        return tap(
          Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              child!,
              Positioned(
                top: 2,
                child: FractionalTranslation(
                  translation: const Offset(0.95, -0.15),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    constraints:
                        const BoxConstraints(minWidth: 16, minHeight: 16),
                    decoration: BoxDecoration(
                      color: Theme2.primary,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      '$due',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 10,
                          height: 1.3,
                          fontWeight: FontWeight.w800,
                          color: Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
      child: body,
    );
  }
}

/// Every pushed screen uses this so the bar never changes.
class ShellScaffold extends StatelessWidget {
  const ShellScaffold({
    super.key,
    required this.child,
    this.title,
    this.backgroundColor,
    this.tabs = true,
  });

  final Widget child;
  final String? title;
  final Color? backgroundColor;
  final bool tabs;

  @override
  Widget build(BuildContext context) {
    // A screen that is already inside the chrome (a tab body) draws no bar.
    if (ShellHost.of(context)) return child;
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: backgroundColor ?? Theme2.bg,
      bottomNavigationBar: (tabs && !kIsDesktop) ? const AppBottomBar() : null,
      body: Column(
        children: [
          MasarTopBar(
            title: title,
            onBack: canPop ? () => Navigator.of(context).maybePop() : null,
            onNotifications: () => openNotifications(context),
            onDashboard: () => goBottomTab(4),
            onCourses: () => goBottomTab(1),
            onExams: () => goBottomTab(2),
            onAccount: () => openAccount(context),
          ),
          // Breathing room so no screen's last row or button ends up flush
          // against the bottom bar.
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Stack(
                children: [
                  Positioned.fill(child: child),

                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
