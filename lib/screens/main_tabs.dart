import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../platform.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import '../widgets/contact_fab.dart';
import '../widgets/top_bar.dart';
import 'courses.dart';
import 'exams.dart';
import 'home.dart';
import 'messages.dart';
import 'platform_home.dart';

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // The phone bottom bar is phone chrome: the desktop build navigates from
      // the top bar and the side menu, like the platform's own desktop layout.
      bottomNavigationBar: kIsDesktop ? null : const AppBottomBar(),
      body: Column(
        children: [
          MasarTopBar(
            onNotifications: () => openNotifications(context),
            onDashboard: () => goBottomTab(4),
            onCourses: () => goBottomTab(1),
            onExams: () => goBottomTab(2),
            onAccount: () => openAccount(context),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: ShellHost(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _onScroll,
                        child: IndexedStack(
                          index: _index,
                          children: const [
                            PlatformHomeView(),
                            CoursesView(),
                            ExamsView(),
                            MessagesView(activeTab: 3),
                            HomeView(),
                          ],
                        ),
                      ),
                    ),
                    // Only on لوحة التحكم: on other tabs it sat over the
                    // content (the exam buttons, the last course row).
                    if (_index == 4)
                      const Positioned(
                          right: 16, bottom: 20, child: ContactFab()),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
