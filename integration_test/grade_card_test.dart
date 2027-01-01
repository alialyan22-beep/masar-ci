// One store card: the course page of the account the run signs in with, so the
// same run can photograph grade 7 and grade 9 on their own accounts.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:ali_student/main.dart' as app;
import 'package:ali_student/widgets/course_card.dart';
import 'package:ali_student/widgets/auto_card.dart';

const String kLogin = String.fromEnvironment('SMOKE_LOGIN');
const String kPass = String.fromEnvironment('SMOKE_PASS');
const String kName = String.fromEnvironment('CARD_NAME', defaultValue: 'course');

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

  testWidgets('course card', (t) async {
    await binding.convertFlutterSurfaceToImage();
    app.main();
    await settle(t, 3000);

    if (kLogin.isEmpty || kPass.isEmpty) throw 'no credentials given';
    if (!await waitFor(t, find.text('تسجيل الدخول'), seconds: 40)) {
      throw 'login screen did not appear';
    }
    final f = find.byType(TextField);
    await t.enterText(f.at(0), kLogin);
    await settle(t, 400);
    await t.enterText(f.at(1), kPass);
    await settle(t, 400);
    await t.tap(find.widgetWithText(ElevatedButton, 'تسجيل الدخول'));
    await settle(t, 3000);
    // Every dashboard has the bottom tabs; «ملخص اليوم» is only on the grade 4
    // one, so waiting for it would call a good sign-in a failure.
    if (!await waitFor(t, find.text('كورساتي'), seconds: 60)) {
      throw 'still not signed in';
    }
    await settle(t, 2500);
    await dismiss(t);
    await settle(t, 900);

    await t.tap(find.text('كورساتي').last);
    await settle(t, 2500);
    if (anyCard().evaluate().isEmpty) throw 'no course cards';
    await t.tap(anyCard().first);
    await settle(t, 3500);
    await dismiss(t);
    await settle(t, 800);
    await binding.takeScreenshot(kName);
    debugPrint('SMOKE PASS shot $kName');
  });
}
