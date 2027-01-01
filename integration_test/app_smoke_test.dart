// Real run of the Android build on an emulator: it signs in through the app's
// own login screen, then walks the student's path (home, courses, a course, a
// lesson, the video, notifications) and photographs each step.
//
// Every step is wrapped so one broken screen still leaves evidence for the
// others: the run reports PASS/FAIL per step and never stops at the first one.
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

  /// The app pops its own dialogs (an exam result, a notice) the moment a
  /// student signs in. They sit over the page and swallow the next tap, so
  /// every step starts by closing whatever is open.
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

  Future<bool> waitFor(WidgetTester t, Finder f,
      {int seconds = 30}) async {
    final end = DateTime.now().add(Duration(seconds: seconds));
    while (DateTime.now().isBefore(end)) {
      if (f.evaluate().isNotEmpty) return true;
      await t.pump(const Duration(milliseconds: 300));
    }
    return f.evaluate().isNotEmpty;
  }

  Finder anyCard() {
    final a = find.byType(MasarCourseCard);
    if (a.evaluate().isNotEmpty) return a;
    return find.byType(PlatformCourseCard);
  }

  testWidgets('student path', (t) async {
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

    final failures = <String>[];
    Future<void> step(String name, Future<void> Function() body) async {
      try {
        await dismiss(t);
        await body();
        debugPrint('SMOKE PASS step $name');
      } catch (e) {
        failures.add(name);
        debugPrint('SMOKE FAIL step $name :: $e');
      }
    }

    await step('login-screen', () async {
      if (!await waitFor(t, find.text('تسجيل الدخول'), seconds: 40)) {
        throw 'login screen did not appear';
      }
    });
    await shot('01-login');

    await step('sign-in', () async {
      if (kLogin.isEmpty || kPass.isEmpty) throw 'no credentials given';
      final f = find.byType(TextField);
      await t.enterText(f.at(0), kLogin);
      await settle(t, 400);
      await t.enterText(f.at(1), kPass);
      await settle(t, 400);
      await t.tap(find.widgetWithText(ElevatedButton, 'تسجيل الدخول'));
      await settle(t, 3000);
      final ok = await waitFor(t, find.text('ملخص اليوم'), seconds: 45) ||
          await waitFor(t, find.text('كورساتي'), seconds: 10);
      if (!ok) throw 'still not signed in';
    });
    await settle(t, 2500);
    await dismiss(t);
    await settle(t, 800);
    await shot('02-home');

    await step('courses-tab', () async {
      await t.tap(find.text('كورساتي').last);
      await settle(t, 2500);
      if (anyCard().evaluate().isEmpty) {
        await dismiss(t);
        await t.tap(find.text('كورساتي').last);
        await settle(t, 2500);
      }
      if (anyCard().evaluate().isEmpty) throw 'no course cards after tapping كورساتي';
    });
    await shot('03-courses');

    await step('open-course', () async {
      final card = anyCard();
      if (card.evaluate().isEmpty) throw 'no course card on the list';
      await t.tap(card.first);
      await settle(t, 3000);
    });
    await shot('04-course');

    await step('open-lesson', () async {
      final rows = find.byType(InkWell);
      if (rows.evaluate().isEmpty) throw 'no lesson rows';
      await t.tap(rows.first);
      await settle(t, 3000);
    });
    await shot('05-lesson');

    await step('play-video', () async {
      final play = find.byIcon(Icons.play_arrow);
      if (play.evaluate().isEmpty) throw 'no play button';
      await t.tap(play.first);
      await settle(t, 6000);
    });
    await shot('06-video');

    await step('notifications', () async {
      await t.tap(find.text('لوحة التحكم').last);
      await settle(t, 2000);
      final bell = find.byIcon(Icons.notifications_none);
      if (bell.evaluate().isEmpty) throw 'no bell in the top bar';
      await t.tap(bell.first);
      await settle(t, 3000);
    });
    await shot('07-notifications');

    // The run fails loudly when a step did not work, so the workflow's status
    // is the answer and not only the printed lines.
    expect(failures, isEmpty, reason: 'failed steps: ${failures.join(', ')}');
  });
}
