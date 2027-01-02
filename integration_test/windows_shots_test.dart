// The 18 screenshots Ali asks for, taken from the real Windows build running on
// the runner: the app signs in with the training student, walks to each screen
// and the frame is written to build/screenshots as 01-…png … 18-…png.
//
// Run on a Windows runner with:
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/windows_shots_test.dart -d windows \
//     --dart-define=SMOKE_LOGIN=… --dart-define=SMOKE_PASS=…
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:ali_student/main.dart' as app;
import 'package:ali_student/widgets/course_card.dart';
import 'package:ali_student/widgets/auto_card.dart';
import 'package:ali_student/screens/home.dart' show LeaderStrip;
import 'package:ali_student/widgets/shell.dart' show goBottomTab;

const String kLogin = String.fromEnvironment('SMOKE_LOGIN');
const String kPass = String.fromEnvironment('SMOKE_PASS');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester t, [int ms = 1200]) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  Future<bool> waitFor(WidgetTester t, Finder f, {int seconds = 40}) async {
    final end = DateTime.now().add(Duration(seconds: seconds));
    while (DateTime.now().isBefore(end)) {
      if (f.evaluate().isNotEmpty) return true;
      await t.pump(const Duration(milliseconds: 300));
    }
    return f.evaluate().isNotEmpty;
  }

  Future<void> dismiss(WidgetTester t) async {
    for (var round = 0; round < 3; round++) {
      var tapped = false;
      for (final label in const [
        'تمام',
        'لاحقاً',
        'لاحقا',
        'إغلاق',
        'متابعة',
        'موافق'
      ]) {
        final b = find.text(label);
        if (b.evaluate().isNotEmpty) {
          await t.tap(b.first);
          await settle(t, 700);
          tapped = true;
          break;
        }
      }
      if (!tapped) break;
    }
  }

  /// Writes what the app is showing right now, at the window's own size.
  Future<void> shot(WidgetTester t, String name) async {
    try {
      await t.pump(const Duration(milliseconds: 200));
      final view = t.binding.renderViews.first;
      final layer = view.debugLayer;
      if (layer is! OffsetLayer) throw 'no layer';
      final size = view.size;
      final img = await layer.toImage(Offset.zero & size, pixelRatio: 1.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('build/screenshots')..createSync(recursive: true);
      File('${dir.path}/$name.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
      debugPrint('SHOT OK $name ${size.width}x${size.height}');
    } catch (e) {
      debugPrint('SHOT FAIL $name :: $e');
    }
  }

  /// Moves the page's scroll view down by [dy].
  Future<void> scroll(WidgetTester t, double dy) async {
    void visit(Element e) {
      if (e is StatefulElement && e.state is ScrollableState) {
        final st = e.state as ScrollableState;
        if (!st.position.hasContentDimensions) return;
        st.position.jumpTo(
            (st.position.pixels + dy).clamp(0.0, st.position.maxScrollExtent)
                .toDouble());
        return;
      }
      e.visitChildren(visit);
    }

    t.binding.rootElement?.visitChildren(visit);
    await settle(t, 900);
  }

  /// The dashboard is a lazy list: a section that is off screen is not built,
  /// so it is not found until the page is walked down to it.
  Future<bool> scrollUntil(WidgetTester t, Finder f,
      {int steps = 14, double dy = 400}) async {
    for (var i = 0; i < steps; i++) {
      if (f.evaluate().isNotEmpty) return true;
      await scroll(t, dy);
    }
    return f.evaluate().isNotEmpty;
  }

  Future<void> rail(WidgetTester t, IconData icon) async {
    await dismiss(t);
    final f = find.byIcon(icon);
    if (f.evaluate().isEmpty) throw 'no rail icon';
    await t.tap(f.first);
    await settle(t, 2600);
  }

  /// Brings a section to the top of the page, so each picture frames the thing
  /// it is about instead of landing wherever a fixed scroll happened to stop.
  Future<void> scrollTo(WidgetTester t, String label) async {
    final f = find.textContaining(label);
    if (f.evaluate().isEmpty) {
      // Not on this page (a section the account has no data for): take the
      // picture where the page is instead of losing the shot.
      debugPrint('SHOT NOTE no "$label" on this page');
      return;
    }
    // The animation only advances while frames are pumped, so the future is
    // waited on alongside settle() instead of before it (awaiting it alone
    // hangs the whole run).
    final done = Scrollable.ensureVisible(
      f.first.evaluate().first,
      alignment: 0.08,
      duration: const Duration(milliseconds: 400),
    );
    await settle(t, 900);
    await done.timeout(const Duration(seconds: 3), onTimeout: () {});
    await settle(t, 500);
  }

  Finder anyCard() {
    final a = find.byType(MasarCourseCard);
    if (a.evaluate().isNotEmpty) return a;
    return find.byType(PlatformCourseCard);
  }

  Future<void> back(WidgetTester t) async {
    for (final icon in const [Icons.arrow_forward, Icons.arrow_back]) {
      final b = find.byIcon(icon);
      if (b.evaluate().isNotEmpty) {
        await t.tap(b.first);
        await settle(t, 1200);
        return;
      }
    }
  }

  Future<bool> openMenu(WidgetTester t) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      await dismiss(t);
      final m = find.byIcon(Icons.menu);
      if (m.evaluate().isNotEmpty) {
        await t.tap(m.first);
        await settle(t, 1600);
        if (find.text('الأدوات').evaluate().isNotEmpty ||
            find.text('تسجيل الخروج').evaluate().isNotEmpty) {
          return true;
        }
      }
      await back(t);
      await settle(t, 800);
    }
    return false;
  }

  Future<void> openMenuItem(WidgetTester t, String label) async {
    if (!await openMenu(t)) throw 'the side menu did not open';
    final b = find.text(label);
    if (b.evaluate().isEmpty) throw 'no $label in the menu';
    await t.tap(b.first);
    await settle(t, 3200);
  }

  testWidgets('windows shots', (t) async {
    // The desktop build lays itself out from the view size; this asks for the
    // 1920x1080 the store and Ali's review both use.
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    app.main();
    await settle(t, 3000);

    // sign in with the training student
    if (await waitFor(t, find.text('تسجيل الدخول'), seconds: 40)) {
      final f = find.byType(TextField);
      await t.enterText(f.at(0), kLogin);
      await settle(t, 400);
      await t.enterText(f.at(1), kPass);
      await settle(t, 400);
      await t.tap(find.widgetWithText(ElevatedButton, 'تسجيل الدخول'));
      await settle(t, 3000);
      await waitFor(t, find.text('ملخص اليوم'), seconds: 45);
    }
    await settle(t, 2500);
    await dismiss(t);

    // 17 — the banner is a strip across the page
    await shot(t, '17-banner-strip');

    // 20 — the dark direction, from the same dashboard, one tap on the top bar
    try {
      final moon = find.byIcon(Icons.dark_mode_outlined);
      if (moon.evaluate().isEmpty) throw 'no theme toggle in the top bar';
      await t.tap(moon.first);
      await settle(t, 1800);
      await shot(t, '20-dashboard-dark');
      final sun = find.byIcon(Icons.light_mode_outlined);
      if (sun.evaluate().isNotEmpty) {
        await t.tap(sun.first);
        await settle(t, 1500);
      }
    } catch (e) {
      debugPrint('SHOT FAIL 20 :: $e');
    }

    // 10 — the dashboard's suggested courses and books, three across
    try {
      await scrollTo(t, 'الكورسات المقترحة');
      await shot(t, '10-dashboard-3-3');
    } catch (e) {
      debugPrint('SHOT FAIL 10 :: $e');
    }

    // 14 — بطاقة اليوم zoom
    try {
      await scrollTo(t, 'بطاقة اليوم');
      await shot(t, '14-day-card-zoom');
    } catch (e) {
      debugPrint('SHOT FAIL 14 :: $e');
    }
    await scroll(t, -5000);

    // 12 — the side menu
    try {
      await openMenu(t);
      await shot(t, '12-side-menu');
      await back(t);
    } catch (e) {
      debugPrint('SHOT FAIL 12-side-menu :: $e');
    }

    // 2 — كورساتي, three across
    try {
      await t.tap(find.text('كورساتي').last);
      await settle(t, 2600);
      await shot(t, '02-courses-grid');
    } catch (e) {
      debugPrint('SHOT FAIL 02 :: $e');
    }

    // 22 — الجلسات المباشرة: its three sections
    try {
      await openMenuItem(t, 'الجلسات المباشرة');
      await settle(t, 3000);
      await shot(t, '22-live-sections');
      await back(t);
    } catch (e) {
      debugPrint('SHOT FAIL 22 :: $e');
    }

    // 23 — the exam screen: the fixed bar under the page
    try {
      // A pushed page keeps its own copy of the tab bar offstage, so tapping
      // the label could hit a stale one. Go to the tab through the app's own
      // switch, which pops to the root first.
      goBottomTab(2);
      await settle(t, 4000);
      var exam = find.textContaining('امتحان ');
      if (exam.evaluate().isEmpty) {
        await scrollUntil(t, find.textContaining('امتحان'), steps: 12, dy: 300);
        exam = find.textContaining('امتحان ');
      }
      if (exam.evaluate().isEmpty) throw 'no exam row on the exams tab';
      await t.tap(exam.first);
      await settle(t, 4500);
      await shot(t, '23-exam-bar');
      await back(t);
      goBottomTab(1);
      await settle(t, 2500);
    } catch (e) {
      debugPrint('SHOT FAIL 23 :: $e');
    }

    // 21 — the course page itself: small card, lessons, content pane
    try {
      final card = anyCard();
      if (card.evaluate().isEmpty) throw 'no course card to open';
      await t.tap(card.first);
      await settle(t, 4000);
      await shot(t, '21-course-page');
      await back(t);
    } catch (e) {
      debugPrint('SHOT FAIL 21 :: $e');
    }

    // 3 — كتبي, three across
    try {
      await openMenuItem(t, 'كتبي');
      await shot(t, '03-books-grid');
      await back(t);
    } catch (e) {
      debugPrint('SHOT FAIL 03 :: $e');
    }

    // 8 — الأدوات, two across
    try {
      await openMenuItem(t, 'الأدوات');
      await shot(t, '08-tools-2');
      await back(t);
    } catch (e) {
      debugPrint('SHOT FAIL 08 :: $e');
    }

    // 7 — the catalogue (free courses), three across
    try {
      await openMenuItem(t, 'الكورسات المجانية');
      // The page opens on its header with the first row of free courses right
      // under it, so nothing is scrolled away before the picture.
      await settle(t, 3500);
      await shot(t, '07-free-courses-3');
      await back(t);
    } catch (e) {
      debugPrint('SHOT FAIL 07 :: $e');
    }

    // 16 — the leaderboard strip across the page. The strip only exists once
    // the account has joined, so it is found by its widget, never by the text
    // (the side menu carries the same label and used to steal the shot).
    try {
      await scroll(t, -5000);
      // The dashboard is long and lazy: walk it down until the strip is built.
      await scrollUntil(t, find.byType(LeaderStrip), steps: 45, dy: 500);
      final strip = find.byType(LeaderStrip);
      if (strip.evaluate().isEmpty) {
        debugPrint('SHOT NOTE no leaderboard strip: this account has not joined');
      } else {
        final vis = Scrollable.ensureVisible(
          strip.first.evaluate().first,
          alignment: 0.1,
          duration: const Duration(milliseconds: 400),
        );
        await settle(t, 900);
        await vis.timeout(const Duration(seconds: 3), onTimeout: () {});
        await settle(t, 600);
        await shot(t, '16-leaderboard-full');
        await scroll(t, -5000);
      }
    } catch (e) {
      debugPrint('SHOT FAIL 16 :: $e');
    }

    // 19 — فيديو اليوم playing inside the app, no page in between. It is a
    // row on the dashboard, not an entry in the side menu.
    try {
      await scroll(t, -5000);
      await scrollUntil(t, find.text('فيديو اليوم'), steps: 20, dy: 400);
      final row = find.text('فيديو اليوم');
      if (row.evaluate().isEmpty) throw 'no فيديو اليوم row on the dashboard';
      await t.tap(row.first);
      await settle(t, 14000);
      await shot(t, '19-video-of-day');
      await back(t);
    } catch (e) {
      debugPrint('SHOT FAIL 19 :: $e');
    }

    // 1, 4, 5, 6, 9 — the platform home: courses, teachers, عرض الكل, the icons
    // and the magazine, each a picture of its own.
    try {
      await openMenuItem(t, 'الرئيسية');
      await settle(t, 2500);
      await shot(t, '01-home-cards');
      await scrollUntil(t, find.textContaining('الكورسات'), steps: 20, dy: 400);
      await shot(t, '05-see-all');
      await scrollUntil(t, find.textContaining('المعلمون المتميزون'),
          steps: 40, dy: 400);
      await shot(t, '04-teachers-3');
      await scrollUntil(t, find.textContaining('المجلة'), steps: 40, dy: 400);
      await shot(t, '09-magazine-2');
      await scrollUntil(t, find.textContaining('المنصة الدولية'),
          steps: 40, dy: 400);
      await shot(t, '06-platform-icons');
      await back(t);
    } catch (e) {
      debugPrint('SHOT FAIL platform home :: $e');
    }

    // 11 — a page with no side gap
    try {
      await rail(t, Icons.assignment_outlined);
      await shot(t, '11-no-side-gap');
    } catch (e) {
      debugPrint('SHOT FAIL 11 :: $e');
    }

    // 13 — the lesson file viewer with التالي / الرجوع under the page
    try {
      await rail(t, Icons.menu_book_outlined);
      await t.tap(anyCard().first);
      await settle(t, 3200);
      final file = find.byIcon(Icons.picture_as_pdf);
      final anyFile = file.evaluate().isNotEmpty
          ? file
          : find.textContaining('ملف');
      if (anyFile.evaluate().isEmpty) throw 'no lesson file on the page';
      await t.tap(anyFile.first);
      await settle(t, 6000);
      await shot(t, '13-pdf-nav');
      await back(t);
      await back(t);
    } catch (e) {
      debugPrint('SHOT FAIL 13 :: $e');
    }

    // 18 — the exam question filling the page
    try {
      final title = find.textContaining('امتحان ');
      if (title.evaluate().isEmpty) throw 'no exam row';
      await t.tap(title.first);
      await settle(t, 3200);
      await shot(t, '18-exam-question');
    } catch (e) {
      debugPrint('SHOT FAIL 18 :: $e');
    }
  });
}
