import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One central colour system for the whole app: every screen reads its colours
/// from [Pal] (through `Theme2`, which stays as the short name the screens
/// already use), so switching between the light and the dark direction changes
/// one object instead of 38 files.
///
/// Light is the default («الواو الفاتح», bold-light); dark is the option Ali
/// approved for «حسابي».
class Pal {
  const Pal({
    required this.name,
    required this.brightness,
    required this.bg,
    required this.card,
    required this.cardAlt,
    required this.tint,
    required this.text,
    required this.muted,
    required this.border,
    required this.navy,
    required this.primary,
    required this.primaryDeep,
    required this.secondary,
    required this.accent,
    required this.danger,
    required this.ok,
    required this.softBrand,
    required this.softOk,
    required this.softWarn,
    required this.softDanger,
    required this.shadow,
    required this.heroGradient,
    required this.headerGradient,
    required this.continueGradient,
  });

  final String name;
  final Brightness brightness;

  /// Page background.
  final Color bg;

  /// Cards and sheets.
  final Color card;

  /// A slightly different surface: chips, inputs, image placeholders.
  final Color cardAlt;

  /// Soft brand tint (the circle behind a page icon).
  final Color tint;

  final Color text;
  final Color muted;
  final Color border;

  /// Headings: navy on the light direction, near-white on the dark one.
  final Color navy;

  final Color primary;
  final Color primaryDeep;
  final Color secondary;
  final Color accent;
  final Color danger;
  final Color ok;

  /// Soft surfaces behind chips and labels (rose, green, amber, red).
  final Color softBrand;
  final Color softOk;
  final Color softWarn;
  final Color softDanger;
  final Color shadow;

  /// The dashboard hero: rose into plum.
  final LinearGradient heroGradient;

  /// Bars and buttons.
  final LinearGradient headerGradient;

  /// «كمّل درسك» card.
  final LinearGradient continueGradient;

  bool get isDark => brightness == Brightness.dark;

  static const Pal light = Pal(
    name: 'light',
    brightness: Brightness.light,
    // Ali (1 Jan): the platform's own very light rose page, not plain white.
    bg: Color(0xFFFFF1F2),
    card: Color(0xFFFFFFFF),
    cardAlt: Color(0xFFF6F7F9),
    tint: Color(0xFFFDF2F5),
    text: Color(0xFF111827),
    muted: Color(0xFF6B7280),
    border: Color(0xFFE5E7EB),
    navy: Color(0xFF1E1B4B),
    primary: Color(0xFFBE123C),
    primaryDeep: Color(0xFF9F1239),
    secondary: Color(0xFFF43F5E),
    accent: Color(0xFFF59E0B),
    danger: Color(0xFFDC2626),
    ok: Color(0xFF059669),
    softBrand: Color(0xFFFDF2F5),
    softOk: Color(0xFFECFDF5),
    softWarn: Color(0xFFFFF7ED),
    softDanger: Color(0xFFFEF2F2),
    shadow: Color(0x0D000000),
    heroGradient: LinearGradient(
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
      colors: [Color(0xFFE02B54), Color(0xFF5B1240)],
    ),
    headerGradient: LinearGradient(
      colors: [Color(0xFFF43F5E), Color(0xFFBE123C)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    continueGradient: LinearGradient(
      begin: Alignment.centerRight,
      end: Alignment.centerLeft,
      colors: [Color(0xFFD81B45), Color(0xFF8E1338)],
    ),
  );

  /// «الواو الداكن»: near-black pages, lifted cards, the same rose brand.
  static const Pal dark = Pal(
    name: 'dark',
    brightness: Brightness.dark,
    // Ali (1 Jan): dark, not black - a deep plum charcoal that stays easy on
    // the eye and keeps the rose as the one bright thing on the page.
    bg: Color(0xFF16121B),
    card: Color(0xFF1F1A26),
    cardAlt: Color(0xFF272130),
    tint: Color(0xFF2A1622),
    text: Color(0xFFF5F1F7),
    muted: Color(0xFFA79FB3),
    border: Color(0xFF332C3D),
    navy: Color(0xFFEDEAF3),
    primary: Color(0xFFF43F5E),
    primaryDeep: Color(0xFFBE123C),
    secondary: Color(0xFFFB7185),
    accent: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    ok: Color(0xFF34D399),
    softBrand: Color(0xFF2A1622),
    softOk: Color(0xFF12271F),
    softWarn: Color(0xFF2A2213),
    softDanger: Color(0xFF2B1618),
    shadow: Color(0x66000000),
    heroGradient: LinearGradient(
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
      colors: [Color(0xFFB3123C), Color(0xFF2A0A22)],
    ),
    headerGradient: LinearGradient(
      colors: [Color(0xFFD81B45), Color(0xFF8E1338)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    continueGradient: LinearGradient(
      begin: Alignment.centerRight,
      end: Alignment.centerLeft,
      colors: [Color(0xFFC2153C), Color(0xFF6E0F2E)],
    ),
  );

  /// The palette every widget draws with right now.
  static Pal get current => ThemeCtl.isDark ? dark : light;
}

/// «مظهر التطبيق»: فاتح (الافتراضي) / داكن / حسب النظام, kept on the device.
class ThemeCtl {
  static const String prefKey = 'masar.theme';
  static const String light = 'light';
  static const String dark = 'dark';
  static const String system = 'system';

  /// The student's choice. The light direction is the default (Ali, 2 Jan,
  /// his final word); whoever changes it to the dark one keeps his choice.
  static final ValueNotifier<String> mode = ValueNotifier<String>(light);

  /// «حجم الخط»: 1.0 عادي، 1.15 كبير، 1.3 أكبر. Applies to the whole app.
  static const String scaleKey = 'masar.textScale';
  static final ValueNotifier<double> scale = ValueNotifier<double>(1.0);

  /// The phone's own setting, so «حسب النظام» follows it live.
  static final ValueNotifier<Brightness> platformBrightness =
      ValueNotifier<Brightness>(Brightness.light);

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(prefKey) ?? '';
    if (saved == light || saved == dark || saved == system) {
      mode.value = saved;
    } else {
      // First run: the light direction, as Ali's final word.
      mode.value = light;
    }
    platformBrightness.value =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    final savedScale = prefs.getDouble(scaleKey);
    if (savedScale != null && savedScale >= 1.0 && savedScale <= 1.3) {
      scale.value = savedScale;
    }
  }

  static Future<void> setScale(double value) async {
    if (value < 1.0 || value > 1.3) return;
    scale.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(scaleKey, value);
  }

  static Future<void> set(String value) async {
    if (value != light && value != dark && value != system) return;
    mode.value = value;
    // The screens read the palette through plain getters, not through an
    // inherited theme, so a colour change has to rebuild them itself.
    WidgetsBinding.instance.reassembleApplication();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefKey, value);
  }

  static bool get isDark {
    if (mode.value == dark) return true;
    if (mode.value == system) {
      return platformBrightness.value == Brightness.dark;
    }
    return false;
  }

  /// Every widget that shows the palette listens to this.
  static Listenable get listenable =>
      Listenable.merge([mode, platformBrightness]);
}
