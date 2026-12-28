import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n_en.dart';

/// The app's two interface languages. Arabic is the default and stays exactly
/// as it was: when the language is Arabic `t()` returns the string it was
/// given, so nothing in the UI changes for the Arabic build.
///
/// Only interface text goes through `t()`. Platform content (course, lesson and
/// exam names) comes from the server and is never translated.
class I18n {
  static const String prefKey = 'masar.lang';
  static const String ar = 'ar';
  static const String en = 'en';

  /// The current language. Listeners rebuild the whole app, so switching is
  /// instant and the direction flips with it.
  static final ValueNotifier<String> lang = ValueNotifier<String>(ar);

  static bool get isEn => lang.value == en;
  static bool get isAr => !isEn;

  static Locale get locale =>
      isEn ? const Locale('en') : const Locale('ar', 'EG');

  static TextDirection get direction =>
      isEn ? TextDirection.ltr : TextDirection.rtl;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(prefKey) ?? ar;
    lang.value = saved == en ? en : ar;
  }

  static Future<void> set(String code) async {
    final next = code == en ? en : ar;
    if (lang.value == next) return;
    lang.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefKey, next);
  }

  static Future<void> toggle() => set(isEn ? ar : en);
}

/// Translates one interface string. Arabic comes back untouched; English looks
/// the exact string up first, then the patterns that carry numbers or names,
/// and falls back to the Arabic original if the string has no translation yet.
String tr(String ar) {
  if (!I18n.isEn || ar.isEmpty) return ar;
  final exact = kEn[ar];
  if (exact != null) return exact;
  final trimmed = ar.trim();
  if (trimmed != ar) {
    final inner = kEn[trimmed];
    if (inner != null) {
      final start = ar.indexOf(trimmed);
      return ar.substring(0, start) +
          inner +
          ar.substring(start + trimmed.length);
    }
  }
  // The UI renders Arabic-Indic digits, so normalise them before matching the
  // number patterns; the English side prints western digits.
  final plain = _plainDigits(ar);
  for (final p in kEnPatterns) {
    final m = p.pattern.firstMatch(plain);
    if (m != null) return p.build(m);
  }
  return ar;
}

String _plainDigits(String s) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    final a = arabic.indexOf(ch);
    if (a >= 0) {
      b.write(a);
      continue;
    }
    final p = persian.indexOf(ch);
    if (p >= 0) {
      b.write(p);
      continue;
    }
    b.write(ch);
  }
  return b.toString();
}

/// A translation that carries numbers or names, e.g. «السؤال 3 من 8».
class TPattern {
  const TPattern(this.pattern, this.build);
  final RegExp pattern;
  final String Function(RegExpMatch match) build;
}
