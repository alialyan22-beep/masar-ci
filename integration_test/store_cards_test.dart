// The ten Microsoft Store cards, photographed from the real Android build
// running on an emulator: the app signs in with the training student and each
// card is a screen of the app itself, not a drawing of it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:ali_student/main.dart' as app;
import 'package:ali_student/widgets/course_card.dart';
import 'package:ali_student/widgets/auto_card.dart';

const String kLogin = String.fromEnvironment('SMOKE_LOGIN');
const String kPass = String.fromEnvironment('SMOKE_PASS');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester t, [int ms = 1200]) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  Future<bool> waitFor(WidgetTester t, Finder f, {int seconds = 30}) async {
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
      for (final label in const ['تمام', 'لاحقاً', 'لاحقا', 'إغلاق', 'متابعة', 'موافق']) {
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

  /// Opens the side menu and says whether it really opened. The menu is the
  /// way to every screen that has no tab of its own; after a screen that was
  /// pushed on top, the first tap can land on the wrong arrow, so this retries
  /// instead of silently staying where it was (the tools card once came out as
  /// a second copy of the exams screen).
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
    await settle(t, 3000);
  }

  testWidgets('store cards', (t) async {
    await binding.convertFlutterSurfaceToImage();
    app.main();
    await settle(t, 3000);

    Future<void> shot(String name) async {
      try {
        await binding.takeScreenshot(name);
        debugPrint('SMOKE PASS shot $name');
      } catch (e) {
        debugPrint('SMOKE FAIL shot $name :: $e');
      }
    }

    Future<void> step(String name, Future<void> Function() body) async {
      try {
        await dismiss(t);
        await body();
        debugPrint('SMOKE PASS step $name');
      } catch (e) {
        debugPrint('SMOKE FAIL step $name :: $e');
      }
    }

    // 1 — الدخول
    await step('login-screen', () async {
      if (!await waitFor(t, find.text('تسجيل الدخول'), seconds: 40)) {
        throw 'login screen did not appear';
      }
    });
    await shot('01-login');

    // sign in with the training student
    await step('sign-in', () async {
      if (kLogin.isEmpty || kPass.isEmpty) throw 'no credentials given';
      final f = find.byType(TextField);
      await t.enterText(f.at(0), kLogin);
      await settle(t, 400);
      await t.enterText(f.at(1), kPass);
      await settle(t, 400);
      await t.tap(find.widgetWithText(ElevatedButton, 'تسجيل الدخول'));
      await settle(t, 3000);
      if (!await waitFor(t, find.text('ملخص اليوم'), seconds: 45)) {
        throw 'still not signed in';
      }
    });
    await settle(t, 2500);
    await dismiss(t);
    await settle(t, 900);

    // 2 — الرئيسية
    await shot('02-home');

    // 3 — كورساتي
    await step('courses', () async {
      await t.tap(find.text('كورساتي').last);
      await settle(t, 2500);
      if (anyCard().evaluate().isEmpty) throw 'no course cards';
    });
    await shot('03-courses');

    // 4 — صفحة كورس
    await step('course-page', () async {
      await t.tap(anyCard().first);
      await settle(t, 3000);
    });
    await shot('04-course');
    await step('back-from-course', () => back(t));

    // 5 — الامتحانات
    await step('exams', () async {
      await t.tap(find.text('امتحاناتي').last);
      await settle(t, 2500);
    });
    await shot('05-exams');

    // 6 — صفحة امتحان
    await step('exam-page', () async {
      final title = find.textContaining('امتحان ');
      if (title.evaluate().isEmpty) throw 'no exam row';
      await t.tap(title.first);
      await settle(t, 3000);
    });
    await shot('06-exam');
    await step('back-from-exam', () => back(t));

    // 7 — الكتب والملازم
    await step('books', () => openMenuItem(t, 'كتبي'));
    await shot('07-books');
    await step('back-from-books', () => back(t));

    // 8 — الإشعارات
    await step('notifications', () async {
      final bell = find.byIcon(Icons.notifications_none);
      if (bell.evaluate().isEmpty) throw 'no bell';
      await t.tap(bell.first);
      await settle(t, 2500);
    });
    await shot('08-notifications');
    await step('back-from-notifications', () => back(t));

    // 9 — أدوات المذاكرة
    await step('tools', () => openMenuItem(t, 'الأدوات'));
    await shot('09-tools');
    await step('back-from-tools', () => back(t));

    // 10 — حسابي
    await step('account', () => openMenuItem(t, 'حسابي'));
    await shot('10-account');
  });
}
