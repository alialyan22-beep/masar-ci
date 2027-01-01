import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'api.dart';
import 'i18n.dart';
import 'theme.dart';
import 'platform.dart';

/// The palette every screen draws with. The colours themselves live in
/// theme.dart (one light direction, one dark); these names stay because the
/// screens already use them everywhere.
class Theme2 {
  static Pal get _p => Pal.current;

  static Color get primary => _p.primary;
  static Color get primaryDeep => _p.primaryDeep;
  static Color get secondary => _p.secondary;
  static Color get accent => _p.accent;
  static Color get bg => _p.bg;
  static Color get card => _p.card;
  static Color get cardAlt => _p.cardAlt;
  static Color get tint => _p.tint;
  static Color get text => _p.text;
  static Color get muted => _p.muted;
  static Color get danger => _p.danger;
  static Color get ok => _p.ok;
  static Color get border => _p.border;
  static Color get softBrand => _p.softBrand;
  static Color get softOk => _p.softOk;
  static Color get softWarn => _p.softWarn;
  static Color get softDanger => _p.softDanger;
  static Color get navy => _p.navy;
  static Color get shadow => _p.shadow;
  static bool get isDark => _p.isDark;

  static LinearGradient get heroGradient => _p.heroGradient;
  static LinearGradient get headerGradient => _p.headerGradient;
  static LinearGradient get continueGradient => _p.continueGradient;
}

const brand = Color(0xFFBE123C);
const brandDeep = Color(0xFF9F1239);

MaterialAppTheme buildTheme([Pal pal = Pal.light]) => MaterialAppTheme(pal);

class MaterialAppTheme {
  const MaterialAppTheme([this.pal = Pal.light]);
  final Pal pal;

  ThemeData get data => ThemeData(
        useMaterial3: false,
        brightness: pal.brightness,
        scaffoldBackgroundColor: pal.bg,
        canvasColor: pal.bg,
        cardColor: pal.card,
        dividerColor: pal.border,
        colorScheme: ColorScheme.fromSeed(
          seedColor: pal.primary,
          brightness: pal.brightness,
          primary: pal.primary,
          secondary: pal.secondary,
          surface: pal.card,
        ),
        fontFamily: 'Cairo',
        appBarTheme: AppBarTheme(
          backgroundColor: pal.card,
          foregroundColor: pal.navy,
          elevation: 0,
          centerTitle: true,
          iconTheme: IconThemeData(color: pal.navy),
          titleTextStyle: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: pal.navy),
        ),
        textTheme: const TextTheme().apply(
          bodyColor: pal.text,
          displayColor: pal.text,
          fontFamily: 'Cairo',
        ),
        dialogTheme: DialogTheme(backgroundColor: pal.card),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: pal.isDark ? pal.cardAlt : pal.navy,
          contentTextStyle:
              TextStyle(color: pal.isDark ? pal.text : Colors.white),
        ),
      );
}

class CardBox extends StatelessWidget {
  const CardBox({super.key, required this.child, this.onTap, this.padding});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme2.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Theme2.shadow, blurRadius: 10, offset: const Offset(0, 3)),
        ],
      ),
      child: child,
    );
    if (onTap == null) return box;
    return GestureDetector(
        onTap: onTap, behavior: HitTestBehavior.opaque, child: box);
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(title,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Theme2.navy)),
          ),
          if (action != null)
            TextButton(
              onPressed: onAction,
              child: Text(action!,
                  style: TextStyle(
                      color: Theme2.primary, fontWeight: FontWeight.w600)),
            ),
        ],
      ),
    );
  }
}

/// The platform's page banner: the screen name and the one line under it.
/// app-alielian.com draws «كورساتي» / «الكورسات المشترك فيها» above every
/// student page, with that page's icon on the far side.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon,
    this.glyph,
  });

  final String title;
  final String subtitle;
  final String? icon;

  /// A Material glyph, used instead of the emoji so the header icon never
  /// shows as an empty box.
  final IconData? glyph;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Theme2.card,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
              color: Theme2.shadow, blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Theme2.navy)),
                const SizedBox(height: 3),
                Text(subtitle,
                    style: TextStyle(fontSize: 12.5, color: Theme2.muted)),
              ],
            ),
          ),
          if (glyph != null || icon != null) ...[
            const SizedBox(width: 12),
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Theme2.tint,
                shape: BoxShape.circle,
              ),
              child: glyph != null
                  ? Icon(glyph, size: 21, color: Theme2.primary)
                  : Text(icon!, style: const TextStyle(fontSize: 20)),
            ),
          ],
        ],
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.title,
      {super.key, this.onTap, this.enabled = true, this.busy = false});
  final String title;
  final VoidCallback? onTap;
  final bool enabled;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final on = enabled && !busy && onTap != null;
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: on ? onTap : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: on ? Theme2.primary : Theme2.muted.withOpacity(0.4),
          foregroundColor: Colors.white,
          disabledBackgroundColor: Theme2.muted.withOpacity(0.4),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white))
            : Text(title,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class LoadingBox extends StatelessWidget {
  const LoadingBox({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator(color: Theme2.primary)),
      );
}

class MessageView extends StatelessWidget {
  const MessageView(
      {super.key,
      this.icon = '⚠️',
      required this.title,
      this.detail,
      this.actionTitle,
      this.actionIcon,
      this.onAction});
  final String icon;
  final String title;
  final String? detail;
  final String? actionTitle;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return CardBox(
      child: Column(
        children: [
          Text(icon, style: const TextStyle(fontSize: 38)),
          const SizedBox(height: 8),
          Text(title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Theme2.text)),
          if (detail != null && detail!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(detail!,
                textAlign: TextAlign.center,
                style:
                    TextStyle(fontSize: 13, color: Theme2.muted, height: 1.7)),
          ],
          if (actionTitle != null) ...[
            const SizedBox(height: 12),
            actionIcon == null
                ? TextButton(
                    onPressed: onAction,
                    child: Text(actionTitle!,
                        style: TextStyle(
                            color: Theme2.primary,
                            fontWeight: FontWeight.w700)),
                  )
                : TextButton.icon(
                    onPressed: onAction,
                    icon: Icon(actionIcon, size: 20),
                    label: Text(actionTitle!,
                        style: TextStyle(
                            color: Theme2.primary,
                            fontWeight: FontWeight.w700)),
                  ),
          ],
        ],
      ),
    );
  }
}

/// Pictures kept on the phone: the first visit downloads them, the next ones
/// open from the disk at once (Ali, 1 Jan). A file older than [_imgTtl] is
/// fetched again, and a failed fetch keeps the copy that is already there. The
/// platform gives a new name to a picture it replaces, so a new address is a
/// new file here.
const Duration _imgTtl = Duration(hours: 6);
Directory? _imgDirCache;
Future<Directory?> _imgDir() async {
  if (_imgDirCache != null) return _imgDirCache;
  try {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/img_cache');
    if (!d.existsSync()) d.createSync(recursive: true);
    return _imgDirCache = d;
  } catch (_) {
    return null;
  }
}

String _imgKey(String url) {
  // djb2 — stable across runs, and short enough for a file name.
  var h = 5381;
  for (final c in url.codeUnits) {
    h = ((h << 5) + h + c) & 0x7fffffff;
  }
  return h.toRadixString(16);
}

@immutable
class DiskImage extends ImageProvider<DiskImage> {
  const DiskImage(this.url, {this.cacheWidth});
  final String url;
  final int? cacheWidth;

  @override
  Future<DiskImage> obtainKey(ImageConfiguration configuration) async => this;

  @override
  ImageStreamCompleter loadImage(DiskImage key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(
      codec: _load(key, decode),
      scale: 1,
      debugLabel: url,
    );
  }

  Future<ui.Codec> _load(DiskImage key, ImageDecoderCallback decode) async {
    final bytes = await _bytes();
    if (bytes == null) throw Exception('no image: $url');
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  Future<Uint8List?> _bytes() async {
    final dir = await _imgDir();
    final file = dir == null ? null : File('${dir.path}/${_imgKey(url)}.img');
    final meta = dir == null ? null : File('${dir.path}/${_imgKey(url)}.at');
    if (file != null &&
        file.existsSync() &&
        meta != null &&
        meta.existsSync()) {
      final at = int.tryParse(meta.readAsStringSync().trim()) ?? 0;
      final age = DateTime.now().millisecondsSinceEpoch - at;
      if (age < _imgTtl.inMilliseconds) return file.readAsBytes();
    }
    try {
      final r =
          await Api.httpClient.get(Uri.parse(url), headers: Api.imageHeaders);
      if (r.statusCode >= 200 && r.statusCode < 300 && r.bodyBytes.isNotEmpty) {
        if (file != null) {
          try {
            file.writeAsBytesSync(r.bodyBytes, flush: true);
            meta?.writeAsStringSync('${DateTime.now().millisecondsSinceEpoch}');
          } catch (_) {}
        }
        return r.bodyBytes;
      }
    } catch (_) {}
    if (file != null && file.existsSync()) return file.readAsBytes();
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is DiskImage && other.url == url && other.cacheWidth == cacheWidth;

  @override
  int get hashCode => Object.hash(url, cacheWidth);
}

class RemoteImage extends StatelessWidget {
  const RemoteImage(this.path,
      {super.key,
      this.height = 100,
      this.width,
      this.corner = 12,
      this.fit = BoxFit.cover,
      this.align = Alignment.center,
      this.cacheWidth});
  final String path;
  final double height;
  final double? width;
  final double corner;
  final BoxFit fit;

  /// Where the picture sits when `fit` crops it.
  final Alignment align;

  /// The width the picture is decoded at. A list thumbnail does not need the
  /// full-size file in memory, so callers pass their own width here.
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    final url = Api.abs(path);
    final fallback = Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: Theme2.cardAlt,
        borderRadius: BorderRadius.circular(corner),
      ),
      child: Icon(Icons.image_outlined, color: Theme2.muted),
    );
    if (url.isEmpty) return fallback;
    // A soft skeleton until the picture arrives, so a slow connection shows a
    // quiet block instead of an empty hole (Ali, 28 Dec).
    Widget skeleton(BuildContext context, Widget child, int? frame,
        bool wasSynchronouslyLoaded) {
      if (frame != null) return child;
      return Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          color: Theme2.cardAlt,
          borderRadius: BorderRadius.circular(corner),
        ),
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 1.6,
              valueColor:
                  AlwaysStoppedAnimation<Color>(Theme2.muted.withOpacity(0.35)),
            ),
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(corner),
      child: Image(
        image: cacheWidth == null
            ? DiskImage(url)
            : ResizeImage(DiskImage(url), width: cacheWidth),
        height: height,
        width: width,
        fit: fit,
        alignment: align,
        frameBuilder: skeleton,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

class Pill extends StatelessWidget {
  Pill(this.text, {super.key, this.color, this.bg});
  final String text;
  final Color? color;
  final Color? bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg ?? Theme2.primary.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color ?? Theme2.primary)),
    );
  }
}

/// Loads one endpoint and shows the platform-style loading and error boxes.
class Loader extends StatefulWidget {
  Loader(
      {super.key,
      required this.load,
      required this.builder,
      this.errorTitle = 'مش قادر أحمّل البيانات',
      this.errorActionTitle,
      this.errorActionIcon,
      this.onErrorAction,
      this.errorActionWhen});
  final Future<dynamic> Function() load;
  final Widget Function(BuildContext, Map<String, dynamic>) builder;
  final String errorTitle;

  /// A different button for some errors instead of the «جرب تاني» retry
  /// (Ali, 1 Jan: a course the student is not subscribed to offers «تواصل مع
  /// الدعم»).
  final String? errorActionTitle;
  final IconData? errorActionIcon;
  final VoidCallback? onErrorAction;
  final bool Function(Object? error)? errorActionWhen;

  @override
  State<Loader> createState() => _LoaderState();
}

class _LoaderState extends State<Loader> {
  late Future<dynamic> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  void _retry() => setState(() => _future = widget.load());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<dynamic>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const LoadingBox();
        }
        if (snap.hasError) {
          final err = snap.error;
          final msg = err is ApiException ? err.message : '$err';
          final custom = widget.onErrorAction != null &&
              (widget.errorActionWhen?.call(err) ?? false);
          return MessageView(
            title: widget.errorTitle,
            detail: msg,
            actionTitle: custom
                ? (widget.errorActionTitle ?? tr('تواصل مع الدعم'))
                : tr('جرب تاني'),
            actionIcon: custom ? widget.errorActionIcon : null,
            onAction: custom ? widget.onErrorAction : _retry,
          );
        }
        final data = snap.data;
        return widget.builder(
            context, data is Map ? Map<String, dynamic>.from(data) : {});
      },
    );
  }
}

// ---------- JSON helpers ----------

Map<String, dynamic> mapOf(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<dynamic> listOf(dynamic v) => v is List ? v : [];

String strOf(dynamic v) => v == null ? '' : v.toString();

/// The platform mixes plain numbers with {value: n} wrappers.
double? numOf(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  if (v is Map) {
    final inner = v['value'] ?? v['count'] ?? v['n'];
    if (inner is num) return inner.toDouble();
    if (inner is String) return double.tryParse(inner);
  }
  return null;
}

int? intOf(dynamic v) {
  final d = numOf(v);
  return d?.round();
}

bool? boolOf(dynamic v) {
  if (v is bool) return v;
  if (v is String) {
    if (v == 'true') return true;
    if (v == 'false') return false;
  }
  return null;
}

// ---------- formatting ----------

class Fmt {
  static List<String> get _months => [
        tr('يناير'),
        tr('فبراير'),
        tr('مارس'),
        tr('أبريل'),
        tr('مايو'),
        tr('يونيو'),
        tr('يوليو'),
        tr('أغسطس'),
        tr('سبتمبر'),
        tr('أكتوبر'),
        tr('نوفمبر'),
        tr('ديسمبر')
      ];
  static List<String> get _weekdays => [
        tr('الاثنين'),
        tr('الثلاثاء'),
        tr('الأربعاء'),
        tr('الخميس'),
        tr('الجمعة'),
        tr('السبت'),
        tr('الأحد')
      ];

  static DateTime? date(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toLocal();
  }

  static String dayTime(String? raw) {
    final d = date(raw);
    if (d == null) return raw ?? '';
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    final ap = d.hour < 12 ? tr('ص') : tr('م');
    return '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} - $h:$m $ap';
  }

  static String shortDay(String? raw) {
    final d = date(raw);
    if (d == null) return raw ?? '';
    return '${d.day} ${_months[d.month - 1]}';
  }

  static String number(num? v) {
    if (v == null) return '0';
    if (v == v.roundToDouble()) return v.round().toString();
    return v.toStringAsFixed(1);
  }
}

/// A value that reads left to right — an email, a link, a code — sitting inside
/// an Arabic line. Wrapping it keeps the characters in their own order instead
/// of letting the right-to-left paragraph flip them.
class LtrText extends StatelessWidget {
  const LtrText(this.text, {super.key, this.style, this.maxLines});
  final String text;
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: Text(
          text,
          style: style,
          maxLines: maxLines,
          overflow: maxLines == null ? null : TextOverflow.ellipsis,
          textAlign: TextAlign.right,
        ),
      );
}

/// How wide the page column gets on a desktop window. Ali (1 Jan): the page
/// fills the window next to the side rail instead of sitting in a narrow
/// column with empty space either side.
double desktopContentWidth(BuildContext context) {
  final window = MediaQuery.sizeOf(context).width;
  const rail = 196.0; // the extended navigation rail
  // No outer margin: the page starts at the rail and runs to the window edge
  // (Ali, 1 Jan: he saw a white band on both sides of every page).
  final room = window - rail;
  if (room < 320) return 320;
  return room > 2600 ? 2600 : room;
}

/// Cards across a wide window. Ali (1 Jan): four across a wide desktop
/// window, three in the middle, two from 700 px of content width, one on a
/// phone — and never a card squeezed below a width you can still read. The
/// column count comes from how many cards of [minCardWidth] fit, so the cards
/// keep their proportion and the block stays centred like the rest of the page.
Widget cardColumns(List<Widget> cards,
    {double maxCardWidth = 560,
    double gap = 12,
    double runGap = 12,
    double minCardWidth = 330,
    int? columns}) {
  if (cards.isEmpty) return const SizedBox.shrink();
  return LayoutBuilder(builder: (context, box) {
    final w = box.maxWidth;
    int fits(int n) => w >= minCardWidth * n + gap * (n - 1) ? n : 0;
    // Three across at most on a desktop window, like the website (Ali, 1 Jan);
    // a phone keeps its single column.
    final limit = kIsDesktop ? (columns ?? 3) : 1;
    var cols = limit;
    for (var n = limit; n >= 1; n--) {
      if (fits(n) != 0) {
        cols = n;
        break;
      }
    }
    // A phone keeps one column whatever its width; two only from 700 px, so a
    // narrow window never turns into two cramped cards.
    if (cols > 1 && w < 700) cols = 1;
    final cardW = cols == 1
        ? (w > maxCardWidth ? maxCardWidth : w)
        : (w - gap * (cols - 1)) / cols;
    // No Center: the row fills the page width and starts at the leading edge,
    // so a short row leaves its empty slot at the end, not a gap on both sides
    // (Ali, 1 Jan).
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        spacing: gap,
        runSpacing: runGap,
        // RTL: the row starts at the right edge, so a short row leaves its
        // empty slot at the end instead of gaps on both sides (Ali, 1 Jan).
        alignment: WrapAlignment.start,
        children: [
          for (final c in cards) SizedBox(width: cardW, child: c),
        ],
      ),
    );
  });
}

/// The platform's brand logo (app.brand.logo) with the drawing shipped in the
/// app as the fallback, so a missing or broken link never leaves an empty spot.
Widget brandLogo(double height) {
  final url = strOf(Api.appBrand['logo']).trim();
  if (url.isEmpty) {
    return Image.asset('assets/ali_gray.png',
        height: height, fit: BoxFit.contain);
  }
  return Image.network(
    Api.abs(url),
    height: height,
    fit: BoxFit.contain,
    errorBuilder: (_, __, ___) =>
        Image.asset('assets/ali_gray.png', height: height, fit: BoxFit.contain),
  );
}
