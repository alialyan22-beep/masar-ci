import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../platform.dart';
import '../ui.dart';
import '../i18n.dart';
import '../widgets/shell.dart';
import '../widgets/contact_fab.dart';
import '../widgets/top_bar.dart';
import 'account.dart';
import 'courses.dart';
import 'exams.dart';
import 'home.dart';
import 'messages.dart';

/// The five tabs of the app: لوحة التحكم، كورساتي، امتحاناتي، محادثاتي، حسابي.
class MainTabs extends StatefulWidget {
  const MainTabs({super.key});

  @override
  State<MainTabs> createState() => _MainTabsState();
}

class _MainTabsState extends State<MainTabs> {
  int _index = 0;
  Timer? _fabTimer;

  /// Scrolling down tucks the contact button away; it comes back when the page
  /// stops or the student scrolls back up.
  bool _onScroll(ScrollNotification n) {
    if (n is ScrollUpdateNotification) {
      final d = n.scrollDelta ?? 0;
      if (d > 2) {
        _fabTimer?.cancel();
        fabHidden.value = true;
      } else if (d < -2) {
        _fabTimer?.cancel();
        fabHidden.value = false;
      }
    } else if (n is ScrollEndNotification) {
      _fabTimer?.cancel();
      _fabTimer = Timer(const Duration(milliseconds: 450), () {
        fabHidden.value = false;
      });
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _index = appBottomTab.value;
    appBottomTab.addListener(_sync);
    _loadExamBadge();
  }

  /// The «امتحاناتي» tab carries the number of exams still to sit: the ones
  /// the platform returns without a result yet.
  Future<void> _loadExamBadge() async {
    try {
      final r = await Api.get('/api/student/exams');
      final list = listOf(r['exams']).map(mapOf).toList();
      examBadge.value = list.where((e) => e['result'] == null).length;
    } catch (_) {
      // No badge rather than a wrong one.
      examBadge.value = 0;
    }
  }

  @override
  void dispose() {
    _fabTimer?.cancel();
    appBottomTab.removeListener(_sync);
    super.dispose();
  }

  void _sync() {
    if (mounted) setState(() => _index = appBottomTab.value);
  }

  /// The phone's back button (Ali, 1 Jan): one step back through the screens
  /// the student opened, and on the root a «اضغط مرة تانية للخروج» instead of
  /// closing the app at the first tap.
  DateTime? _lastBack;

  Future<void> _handleBack(bool didPop) async {
    if (didPop) return;
    final now = DateTime.now();
    final last = _lastBack;
    if (last != null && now.difference(last) < const Duration(seconds: 2)) {
      await SystemNavigator.pop();
      return;
    }
    _lastBack = now;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(tr('اضغط مرة تانية للخروج')),
      duration: const Duration(seconds: 2),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Screens pushed on top of the tabs still pop normally; this only takes
      // over on the root.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) => _handleBack(didPop),
      child: _scaffold(context),
    );
  }

  Widget _scaffold(BuildContext context) {
    return Scaffold(
      // The phone bottom bar is phone chrome: the desktop build navigates from
      // the top bar and the side menu, like the platform's own desktop layout.
      bottomNavigationBar: kIsDesktop ? null : const AppBottomBar(),
      body: Row(
        children: [
          // Desktop keeps the phone's five tabs, but on a rail down the side
          // instead of a bar across the bottom of a 1280-wide window.
          if (kIsDesktop) _desktopRail(context),
          Expanded(
            child: Column(
              children: [
                MasarTopBar(
                  onNotifications: () => openNotifications(context),
                  onDashboard: () => goBottomTab(0),
                  onCourses: () => goBottomTab(1),
                  onExams: () => goBottomTab(2),
                  onAccount: () => goBottomTab(4),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: kIsDesktop ? 0 : 14),
                    child: ShellHost(
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: NotificationListener<ScrollNotification>(
                              onNotification: _onScroll,
                              child: Center(
                                child: ConstrainedBox(
                                  // A 1280 window keeps the reading column narrow:
                                  // the same page, not a stretched phone. A wide
                                  // window widens it in step, so four cards fit
                                  // across it instead of the page staying at 980
                                  // and squeezing them (Ali, 1 Jan).
                                  constraints: BoxConstraints(
                                      maxWidth: kIsDesktop
                                          ? desktopContentWidth(context)
                                          : double.infinity),
                                  child: IndexedStack(
                                    index: _index,
                                    children: const [
                                      HomeView(),
                                      CoursesView(),
                                      ExamsView(),
                                      MessagesView(activeTab: 3),
                                      AccountView(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // Only on لوحة التحكم: on other tabs it sat over the
                          // content (the exam buttons, the last course row).
                          if (_index == 0)
                            const Positioned(
                                right: 16, bottom: 20, child: ContactFab()),
                        ],
                      ),
                    ),
                  ),
                ),

              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The side rail: the same five tabs as the phone's bottom bar, with the
  /// same words and icons, so nothing moves between the two builds.
  Widget _desktopRail(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1180;
    return ValueListenableBuilder<int>(
      valueListenable: appBottomTab,
      builder: (context, index, _) => Container(
        decoration: BoxDecoration(
          color: Theme2.card,
          border: Border(left: BorderSide(color: Theme2.border)),
        ),
        child: NavigationRail(
          selectedIndex: index,
          onDestinationSelected: goBottomTab,
          extended: wide,
          minExtendedWidth: 196,
          labelType:
              wide ? NavigationRailLabelType.none : NavigationRailLabelType.all,
          backgroundColor: Colors.transparent,
          // A solid maroon pill behind the active item: the brand colour the
          // owner asked for, visible on the light panel.
          indicatorColor: Theme2.primary.withOpacity(0.14),
          // Smaller than Flutter's 24 px default (Ali, 1 Jan: «أيقونات شريط
          // التنقل كبيرة»). The label sizes move with it, so the rail keeps
          // the same proportion instead of turning into small icons beside
          // big text.
          selectedIconTheme: IconThemeData(color: Theme2.primary, size: 18),
          // Ali (1 Jan): the items were white on the light panel and could not
          // be read. The unselected ones are now the app's navy, and the
          // active one carries the brand maroon, so the main item is told from
          // the rest at a glance.
          unselectedIconTheme:
              IconThemeData(color: Theme2.navy.withOpacity(0.92), size: 18),
          // The labels keep the app's own font: only the weight changes, so
          // the rail and the phone bar never drift apart.
          selectedLabelTextStyle: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: Theme2.primary,
              fontFamily: 'Cairo'),
          unselectedLabelTextStyle: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Theme2.navy.withOpacity(0.92),
              fontFamily: 'Cairo'),
          destinations: [
            for (var i = 0; i < kBottomLabels.length; i++)
              NavigationRailDestination(
                icon: Icon(kBottomIcons[i][0]),
                selectedIcon: Icon(kBottomIcons[i][1]),
                label: Text(kBottomLabels[i]),
              ),
          ],
        ),
      ),
    );
  }
}

/// Ali (2 Jan): one bar, always at the bottom of the window like the header is
/// at the top, walking between the main screens. It sits outside every page,
/// so a screen pushed on top of it can never cover it.
class MainPagerBar extends StatelessWidget {
  const MainPagerBar({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: appBottomTab,
      builder: (context, index, _) {
        final last = kBottomLabels.length - 1;
        return Container(
          decoration: BoxDecoration(
            color: Theme2.card,
            border: Border(top: BorderSide(color: Theme2.border)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Row(
            children: [
              _pagerButton(
                tr('السابق'),
                Icons.chevron_right,
                index > 0 ? () => goBottomTab(index - 1) : null,
                filled: false,
              ),
              const Spacer(),
              Text(tr(kBottomLabels[index]),
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Theme2.muted)),
              const Spacer(),
              _pagerButton(
                tr('التالي'),
                Icons.chevron_left,
                index < last ? () => goBottomTab(index + 1) : null,
                filled: true,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _pagerButton(String label, IconData icon, VoidCallback? onTap,
      {required bool filled}) {
    final fg = onTap == null
        ? Theme2.muted
        : (filled ? Colors.white : Theme2.primary);
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 17, color: fg),
      label: Text(label,
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w800, color: fg)),
      style: ElevatedButton.styleFrom(
        elevation: 0,
        backgroundColor: filled ? Theme2.primary : Theme2.cardAlt,
        disabledBackgroundColor: Theme2.cardAlt,
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
