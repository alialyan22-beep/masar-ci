import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../platform.dart';

import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../ui.dart';
import '../i18n.dart';
import '../screens/blog.dart';
import '../screens/books.dart';
import '../main.dart' show openWhatsApp, openUrl;
import '../screens/certificates.dart';
import '../screens/contact.dart';
import '../screens/library.dart';
import '../screens/live.dart';
import '../screens/messages.dart';
import '../screens/notifications.dart';
import '../screens/platform_home.dart';
import '../screens/orders.dart';
import '../screens/tools.dart';
import 'shell.dart';

/// The banner in use: the short one. The tall shape stays behind this flag so
/// both can be rendered side by side for the comparison shot.
const bool kBannerCompact = true;

/// The shape in use (short). The comparison shots flip it to show the old one.
bool kBannerShort = true;

/// The comparison shots need the ad on the first frame, before any scrolling.
bool kBannerAlwaysOn = false;

/// One announcement written in the owner panel (إعدادات البنر). Everything the
/// banner shows comes from there: nothing is written in the app.
class BannerAd {
  const BannerAd({
    required this.title,
    required this.line,
    required this.image,
    required this.buttonText,
    required this.buttonUrl,
    this.badge = '',
    this.mode = 'card',
    this.order = 0,
  });

  /// `card` draws the photo with our own title and line under it; `poster` is
  /// a photo that already carries all the words, so those two are hidden and
  /// only the button stays (and only when the panel gives it one).
  final String mode;

  bool get isPoster => mode.toLowerCase() == 'poster';

  /// The small yellow pill above the title, e.g. «موسم الامتحانات».
  final String badge;

  final String title;
  final String line;
  final String image;
  final String buttonText;
  final String buttonUrl;
  final int order;

  bool get isEmpty =>
      title.isEmpty && line.isEmpty && image.isEmpty && badge.isEmpty;
}

/// One line of the owner panel's moving strip (إعدادات البنر ← نصوص): the red
/// marquee the platform shows above everything on its home page. The words are
/// the owner's own; the app only draws them.
class BannerText {
  const BannerText({
    this.text = '',
    this.url = '',
    this.font = 'ruqaa',
    this.image = '',
  });
  final String text;
  final String url;
  final String font;

  /// A course picture in the strip; empty on a text line.
  final String image;

  bool get isImage => image.isNotEmpty;
}

/// The strip's lines, in the order the owner saved them. `bannerItems` is the
/// newer key; `bannerTexts` is what the older panel saved.
List<BannerText> bannerTextsFromSettings(Map<String, dynamic> settings) {
  dynamic raw = settings['bannerItems'] ?? settings['bannerTexts'];
  if (raw is String) {
    final t = raw.trim();
    if (t.isEmpty) return const [];
    try {
      raw = jsonDecode(t);
    } catch (_) {
      return const [];
    }
  }
  if (raw is! List) return const [];
  final out = <BannerText>[];
  for (final m in raw) {
    if (m is! Map) continue;
    final kind =
        (m['kind'] ?? m['type'] ?? 'text').toString().trim().toLowerCase();
    final on = m['on'] ?? m['enabled'] ?? true;
    if (on == false || on == 'false' || on == 0 || on == '0') continue;
    final img =
        (m['img'] ?? m['image'] ?? m['pic'] ?? m['src'] ?? m['cover'] ?? '')
            .toString()
            .trim();
    final t = (m['t'] ?? m['text'] ?? m['title'] ?? '').toString().trim();
    final url = (m['url'] ?? m['link'] ?? m['btnLink'] ?? '').toString().trim();
    // `image` and `course` both carry a picture; a course slide also carries
    // its own words and its link, so it is drawn the same way.
    if (img.isNotEmpty &&
        (kind == 'image' || kind == 'course' || kind != 'text')) {
      out.add(BannerText(image: img, url: url, text: t));
      continue;
    }
    if (kind == 'course' && t.isNotEmpty) {
      // A course slide with no picture still shows its name and opens its link.
      out.add(BannerText(text: t, url: url));
      continue;
    }
    if (kind.isNotEmpty && kind != 'text') continue;
    if (t.isEmpty) continue;
    out.add(BannerText(
      text: t,
      url: url,
      font: (m['font'] ?? 'ruqaa').toString().trim(),
    ));
  }
  return out;
}

/// The red strip at the top of the dashboard: the owner's lines (and any
/// course picture he adds) scrolling sideways in one line, with the support
/// button the panel puts beside them.
class BannerMarquee extends StatefulWidget {
  const BannerMarquee({
    super.key,
    required this.items,
    this.supportText = '',
    this.supportUrl = '',
    this.color,
    this.fontSize = 20,
    this.bgColor = '',
    this.textColor = '',
    this.borderColor = '',
    this.height = 112,
    this.borderWidth = 0,
    this.direction = 'right',
    this.seconds = 5,
    this.rotate = true,
  });

  final List<BannerText> items;
  final String supportText;
  final String supportUrl;
  final Color? color;

  /// The panel's own text size (`bannerFontSize`); kept small enough for one
  /// line on a phone.
  final double fontSize;

  /// `bannerBgColor` — a colour, `transparent` for a strip with no background
  /// at all (the page shows through and the items float on it), or empty for
  /// the platform red.
  final String bgColor;

  /// `bannerTextColor` — empty keeps white on a colour and the navy of the page
  /// on a transparent strip.
  final String textColor;

  /// `bannerBorderColor` — a hairline around the strip; empty draws none.
  final String borderColor;

  /// `bannerHeight` — the banner's height in pixels, set in the owner panel.
  /// Ali (1 Jan): the thin 56 strip is gone; the default is twice that (112)
  /// and the owner can make it any height from the panel.
  final double height;

  /// `bannerBorderWidth` — the hairline's width in pixels; 0 draws none.
  final double borderWidth;

  /// `bannerDirection` — `right` (the platform's own direction) or `left`.
  final String direction;

  /// `bannerInterval` — how long each slide stays before the next one.
  final int seconds;

  /// `bannerMarquee` from the owner panel: true rotates the slides, false
  /// keeps the banner still — the same switch that moves the platform's own
  /// strip. Reading it the other way round is what made the app static while
  /// the panel was on (Ali, 1 Jan).
  final bool rotate;

  @override
  State<BannerMarquee> createState() => _BannerMarqueeState();
}

class _BannerMarqueeState extends State<BannerMarquee> {
  final PageController _pc = PageController();
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A rebuild after the panel's items arrive must not leave the rotation
    // dead.
    _start();
  }

  @override
  void didUpdateWidget(covariant BannerMarquee old) {
    super.didUpdateWidget(old);
    if (old.items.length != widget.items.length ||
        old.seconds != widget.seconds) {
      if (widget.items.isNotEmpty) _page = _page % widget.items.length;
      _start();
    }
  }

  /// One slide at a time, the way the platform's own banner is built
  /// (`.sb-slide { flex: 0 0 100% }`): the whole line is inside the slide, so
  /// nothing is ever cut at the edge (Ali, 1 Jan). The change every
  /// `bannerInterval` seconds.
  /// The slides change on their own, one at a time, for as long as the banner
  /// is on screen. The next change is scheduled after each one lands (rather
  /// than a fixed periodic timer) so a slow frame or a rebuild can never stop
  /// the rotation (Ali, 1 Jan: it stopped flipping on the phone).
  void _start() {
    _timer?.cancel();
    if (!widget.rotate) return;
    if (widget.items.length < 2) return;
    _timer = Timer(Duration(seconds: widget.seconds), _advance);
  }

  void _advance() {
    if (!mounted || !widget.rotate) return;
    if (widget.items.length < 2) return;
    if (_pc.hasClients) {
      final at = (_pc.page ?? _page.toDouble()).round();
      _pc
          .animateToPage(at + 1,
              duration: const Duration(milliseconds: 520),
              curve: Curves.easeInOut)
          .whenComplete(() {
        if (!mounted) return;
        // Wrap onto the first slide without a visible rewind: the page count is
        // finite, so the last one jumps back once it has finished sliding.
        if (_pc.hasClients && (_pc.page ?? 0).round() >= widget.items.length) {
          _pc.jumpToPage(0);
        }
        setState(() => _page = 0);
        _start();
      });
      return;
    }
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.height;
    final bgRaw = widget.bgColor.trim().toLowerCase();
    final transparent = bgRaw == 'transparent' || bgRaw == 'none';
    final bg = _marqueeColor(bgRaw);
    final ink = _marqueeColor(widget.textColor.trim().toLowerCase()) ??
        (transparent ? Theme2.navy : Colors.white);
    final border = _marqueeColor(widget.borderColor.trim().toLowerCase());
    // The panel's `bannerColor`, or the platform's own banner gradient
    // (`.sb-slide` in site.css: 135deg from #f43f5e to #be123c).
    final gradient = (transparent || bg != null)
        ? null
        : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF43F5E), Color(0xFFBE123C)],
          );
    // The panel's `bannerFontSize`, kept inside what the height allows.
    final size = widget.fontSize.clamp(14.0, (h * 0.24).clamp(16.0, 34.0));
    final lineSize = (size * 0.62).clamp(11.0, 20.0);
    final buttonBg = transparent ? Colors.white : ink;
    final buttonInk = bg ?? const Color(0xFFBE123C);
    final items = widget.items;
    return Container(
      height: h,
      decoration: BoxDecoration(
        color: transparent ? Colors.transparent : bg,
        gradient: gradient,
        border: border == null
            ? null
            : Border.all(
                color: border,
                width: widget.borderWidth <= 0 ? 1 : widget.borderWidth),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: items.isEmpty
                  ? const SizedBox.shrink()
                  // Ali (1 Jan): the strip carries every ad at once and moves
                  // as a whole, the way the platform's own home page does it.
                  // A PageView put one ad on screen at a time, so a strip of
                  // five looked like a single ad sitting in the middle.
                  : _MarqueeRow(
                      items: items,
                      height: h,
                      reverse:
                          widget.direction.trim().toLowerCase() != 'left',
                      slot: kIsDesktop ? 420.0 : 320.0,
                      builder: (i) => _slide(
                          items[i % items.length], h, ink, size, lineSize),
                    ),
            ),
          ),
          // Ali (1 Jan): the banner's own button is «تواصل مع الدعم» and opens
          // the academy's WhatsApp, whatever the panel's link says.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: GestureDetector(
              onTap: openWhatsApp,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: buttonBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(tr('تواصل مع الدعم'),
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: buttonInk)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// One slide of the banner: the owner's line (a title and the lines under
  /// it), or one of his pictures. Everything is scaled down to fit, so no
  /// word is ever cut.
  Widget _slide(
      BannerText t, double h, Color ink, double size, double lineSize) {
    final body = _slideBody(t, h, ink, size, lineSize);
    final url = t.url.trim();
    if (url.isEmpty) return body;
    // A slide that carries a link opens it when pressed.
    return GestureDetector(
      onTap: () => openUrl(url),
      behavior: HitTestBehavior.opaque,
      child: body,
    );
  }

  Widget _slideBody(
      BannerText t, double h, Color ink, double size, double lineSize) {
    if (t.isImage) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: Row(
          children: [
            Flexible(
              flex: 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: _MarqueeImage(path: t.image),
              ),
            ),
            if (t.text.isNotEmpty)
              Flexible(
                flex: 4,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 12),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 240),
                      child: Text(
                        t.text.replaceAll('\n', ' '),
                        maxLines: 2,
                        style: TextStyle(
                            fontSize: lineSize,
                            fontWeight: FontWeight.w800,
                            color: ink),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }
    final parts = t.text
        .split('\n')
        .map((v) => v.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    final title = parts.isEmpty ? '' : parts.first;
    final rest = parts.length > 1 ? parts.sublist(1).join(' ') : '';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: t.font == 'cairo' ? 'Cairo' : 'Ruqaa',
                  fontSize: size,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
              if (rest.isNotEmpty)
                Text(
                  rest,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: lineSize,
                    fontWeight: FontWeight.w700,
                    color: ink.withOpacity(0.95),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `#rrggbb` (or `#aarrggbb`) from the panel; null when the value is empty or
/// is not a colour.
Color? _marqueeColor(String hex) {
  final h = hex.trim();
  if (!h.startsWith('#')) return null;
  final v = int.tryParse(h.substring(1), radix: 16);
  if (v == null) return null;
  if (h.length == 7) return Color(0xFF000000 | v);
  if (h.length == 9) return Color(v);
  return null;
}

/// A picture inside the strip, fetched through the signed-in client and shown
/// whole (`contain`), never cropped.
class _MarqueeImage extends StatefulWidget {
  const _MarqueeImage({required this.path});
  final String path;

  @override
  State<_MarqueeImage> createState() => _MarqueeImageState();
}

class _MarqueeImageState extends State<_MarqueeImage> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = widget.path;
      var src = raw;
      if (!raw.startsWith('http') && !raw.startsWith('/img/')) {
        final s = await Api.mediaUrl(raw);
        if (s.isNotEmpty) src = s;
      }
      final bytes = await Api.download(src);
      if (!mounted) return;
      setState(() => _bytes = Uint8List.fromList(bytes));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final b = _bytes;
    if (b == null) return const SizedBox.shrink();
    return Image.memory(b,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium);
  }
}

/// Reads the banner list out of the platform's public settings. The panel keeps
/// it as a JSON list; a plain list is accepted too. Switched-off ads and empty
/// ones are dropped, and the rest are ordered by their `order`.
List<BannerAd> bannerAdsFromSettings(Map<String, dynamic> settings) {
  dynamic raw = settings['banners'] ?? settings['bannerAds'];
  if (raw == null) return const [];
  if (raw is String) {
    final t = raw.trim();
    if (t.isEmpty) return const [];
    try {
      raw = jsonDecode(t);
    } catch (_) {
      return const [];
    }
  }
  if (raw is! List) return const [];
  final ads = <BannerAd>[];
  for (var i = 0; i < raw.length; i++) {
    final m = raw[i];
    if (m is! Map) continue;
    final on = m['on'] ?? m['enabled'] ?? m['active'] ?? true;
    if (on == false || on == 'false' || on == 0 || on == '0') continue;
    final ad = BannerAd(
      mode: (m['mode'] ?? m['type'] ?? 'card').toString().trim().toLowerCase(),
      badge: (m['badge'] ?? m['tag'] ?? '').toString().trim(),
      title: (m['title'] ?? '').toString().trim(),
      line: (m['line'] ?? m['subtitle'] ?? m['text'] ?? '').toString().trim(),
      image: (m['image'] ?? m['img'] ?? '').toString().trim(),
      buttonText: (m['btnText'] ?? m['buttonText'] ?? '').toString().trim(),
      // The panel saves the link as «btnLink»; older ads carry «btnUrl».
      buttonUrl: (m['btnUrl'] ??
              m['buttonUrl'] ??
              m['btnLink'] ??
              m['buttonLink'] ??
              '')
          .toString()
          .trim(),
      // The panel numbers its ads with «order» (0-based, renumbered when the
      // owner moves one up or down) and an ad with no number counts as 0, so
      // the app reads the list exactly the way the owner's list reads.
      order: int.tryParse('${m['order'] ?? 0}') ?? 0,
    );
    if (!ad.isEmpty) ads.add(ad);
  }
  // Ascending by «order», and two ads with the same number keep the order the
  // platform sent them in, so nothing is reshuffled on the way in.
  final sorted = ads.asMap().entries.toList()
    ..sort((a, b) {
      final byOrder = a.value.order.compareTo(b.value.order);
      return byOrder != 0 ? byOrder : a.key.compareTo(b.key);
    });
  return [for (final e in sorted) e.value];
}

/// The rotation speed set in the panel, in seconds (default 5).
int bannerIntervalFromSettings(Map<String, dynamic> settings) {
  // `interval` is what /api/public/banners sends; the other two are the older
  // keys the flat settings use.
  final v = settings['interval'] ??
      settings['bannerInterval'] ??
      settings['bannerSeconds'];
  final n = int.tryParse('${v ?? ''}') ?? 0;
  if (n < 2) return 5;
  if (n > 60) return 60;
  return n;
}

/// The banner's height in pixels, set in the owner panel (`bannerHeight`).
/// Ali (1 Jan): 2× the old 56 strip, so 112 when the panel has no number.
double bannerHeightFromSettings(Map<String, dynamic> settings) {
  final n = double.tryParse('${settings['bannerHeight'] ?? ''}'.trim()) ?? 0;
  if (n <= 0) return 112;
  return n.clamp(60.0, 400.0);
}

/// The movement's direction (`bannerDirection`): `right` like the platform,
/// or `left`. Anything else falls back to the platform's direction.
String bannerDirectionFromSettings(Map<String, dynamic> settings) {
  final v = '${settings['bannerDirection'] ?? ''}'.trim().toLowerCase();
  return v == 'left' ? 'left' : 'right';
}

/// All the ads side by side, drifting one way for good: the list is drawn twice
/// and wraps after one copy, so the movement never jumps back.
class _MarqueeRow extends StatefulWidget {
  const _MarqueeRow({
    required this.items,
    required this.height,
    required this.reverse,
    required this.slot,
    required this.builder,
  });
  final List<BannerText> items;
  final double height;
  final bool reverse;
  final double slot;
  final Widget Function(int) builder;

  @override
  State<_MarqueeRow> createState() => _MarqueeRowState();
}

class _MarqueeRowState extends State<_MarqueeRow>
    with SingleTickerProviderStateMixin {
  final ScrollController _c = ScrollController();
  Ticker? _ticker;
  Duration _last = Duration.zero;
  bool _held = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _c.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt =
        _last == Duration.zero ? 0.0 : (now - _last).inMicroseconds / 1000.0;
    _last = now;
    if (!mounted || _held || !_c.hasClients || dt <= 0) return;
    final copy = widget.items.length * widget.slot;
    if (copy <= 0) return;
    var next = _c.offset + dt * 0.035;
    if (next >= copy) next -= copy;
    if (next < 0) next = 0;
    _c.jumpTo(next);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _held = true,
      onPointerUp: (_) => _held = false,
      child: ListView.builder(
        controller: _c,
        scrollDirection:
            widget.reverse ? Axis.horizontal : Axis.horizontal,
        reverse: widget.reverse,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: widget.items.length * 2,
        itemBuilder: (context, i) => SizedBox(
          width: widget.slot,
          height: widget.height,
          child: widget.builder(i),
        ),
      ),
    );
  }
}

/// `bannerMarquee` — the owner panel's «تحريك» switch: true means the banner
/// moves (so the app rotates its slides), false means it stays still. Missing
/// counts as on, the way the platform treats it.
bool bannerMarqueeFromSettings(Map<String, dynamic> settings) {
  final v = settings['bannerMarquee'];
  if (v == null) return true;
  final s = '$v'.trim().toLowerCase();
  return s != 'false' && s != '0';
}

/// The hairline's width in pixels (`bannerBorderWidth`); 0 draws none.
double bannerBorderWidthFromSettings(Map<String, dynamic> settings) {
  final n =
      double.tryParse('${settings['bannerBorderWidth'] ?? ''}'.trim()) ?? 0;
  if (n <= 0) return 0;
  return n.clamp(0.0, 6.0);
}

/// The pictures the owner put in the banner (`bannerImages`): a list of paths,
/// or of objects with an image field. Nothing is drawn for a value we cannot
/// read, so the banner never shows a broken block.
List<String> bannerImagesFromSettings(Map<String, dynamic> settings) {
  dynamic raw = settings['bannerImages'];
  if (raw is String) {
    final t = raw.trim();
    if (t.isEmpty) return const [];
    try {
      raw = jsonDecode(t);
    } catch (_) {
      return const [];
    }
  }
  if (raw is! List) return const [];
  final out = <String>[];
  for (final m in raw) {
    if (m is Map) {
      final v = (m['img'] ?? m['image'] ?? m['src'] ?? m['url'] ?? '')
          .toString()
          .trim();
      if (v.isNotEmpty) out.add(v);
    } else {
      final v = m.toString().trim();
      if (v.isNotEmpty) out.add(v);
    }
  }
  return out;
}

/// The course cards the owner put in the banner (`bannerCourses`): the ids of
/// the courses, so the banner draws the platform's own card for each one.
List<String> bannerCourseIdsFromSettings(Map<String, dynamic> settings) {
  dynamic raw = settings['bannerCourses'];
  if (raw is String) {
    final t = raw.trim();
    if (t.isEmpty) return const [];
    try {
      raw = jsonDecode(t);
    } catch (_) {
      return const [];
    }
  }
  if (raw is! List) return const [];
  final out = <String>[];
  for (final m in raw) {
    final v = m is Map
        ? (m['id'] ?? m['courseId'] ?? '').toString().trim()
        : m.toString().trim();
    if (v.isNotEmpty) out.add(v);
  }
  return out;
}

/// «البنر الموسمي»: Ali's photo, the line and the button, exactly as the owner
/// panel writes them. Several announcements rotate; a single one sits still
/// with no dots. An empty list draws nothing at all.
class BannerCarousel extends StatefulWidget {
  const BannerCarousel({
    super.key,
    required this.ads,
    this.seconds = 5,
    this.compact = kBannerCompact,
  });

  final List<BannerAd> ads;
  final int seconds;

  /// The short banner (the one in use). The tall one is kept only so the two
  /// can be shown next to each other while the shape is being chosen.
  final bool compact;

  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

/// Every ad at once, moving slowly across the page: the platform's own banner
/// is a marquee of all the owner's slides, not one slide in the middle of an
/// empty strip (Ali, 1 Jan).
class _AdStrip extends StatefulWidget {
  const _AdStrip({required this.ads, required this.height});
  final List<BannerAd> ads;
  final double height;

  @override
  State<_AdStrip> createState() => _AdStripState();
}

class _AdStripState extends State<_AdStrip>
    with SingleTickerProviderStateMixin {
  final ScrollController _c = ScrollController();
  Ticker? _ticker;
  Duration _last = Duration.zero;
  bool _held = false;

  static const double _slot = 332; // one ad box plus the gap after it

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _c.dispose();
    super.dispose();
  }

  /// 40 pixels a second, one frame at a time, so the movement is even.
  void _tick(Duration now) {
    final dt =
        _last == Duration.zero ? 0.0 : (now - _last).inMicroseconds / 1000.0;
    _last = now;
    if (!mounted || _held || !_c.hasClients || dt <= 0) return;
    final copy = widget.ads.length * _slot;
    if (copy <= 0) return;
    var next = _c.offset + dt * 0.040;
    if (next >= copy) next -= copy;
    if (next < 0) next = 0;
    _c.jumpTo(next);
  }

  Widget _box(BannerAd a) {
    final text = [
      a.badge,
      a.title,
      a.line,
    ].where((x) => x.trim().isNotEmpty).join(' — ').trim();
    return Container(
      width: _slot - 12,
      margin: const EdgeInsets.only(left: 12),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: Theme2.softBrand,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme2.primary.withOpacity(0.25)),
      ),
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15,
            height: 1.4,
            fontWeight: FontWeight.w700,
            color: Theme2.primary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ads = widget.ads;
    return Listener(
      onPointerDown: (_) => setState(() => _held = true),
      onPointerUp: (_) => setState(() => _held = false),
      child: ListView.builder(
        controller: _c,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: ads.length * 2,
        itemBuilder: (context, i) => SizedBox(
          height: widget.height,
          child: _box(ads[i % ads.length]),
        ),
      ),
    );
  }
}

class _BannerCarouselState extends State<BannerCarousel> {
  /// The pages run on forever and every page shows an ad taken modulo the
  /// list, so «last → first» is one step forward like any other change: no
  /// rewind back through every ad. Starting far from zero leaves room to
  /// swipe backwards too.
  static const int _loops = 1000;

  late PageController _controller;

  int get _firstPage => widget.ads.isEmpty ? 0 : widget.ads.length * _loops;

  /// A poster is shown whole, so its height comes from its own proportions
  /// (width / ratio), capped so it never eats the screen.
  final Map<int, double> _ratios = {};
  Timer? _timer;
  int _page = 0;

  /// The system's «reduce motion» switch. When it is on the banner stops
  /// moving on its own and every change lands instantly: no slide, no fade.
  bool _reduce = false;

  Duration get _slide =>
      _reduce ? Duration.zero : const Duration(milliseconds: 450);

  Duration get _fade =>
      _reduce ? Duration.zero : const Duration(milliseconds: 220);

  @override
  void initState() {
    super.initState();
    _controller = PageController(initialPage: _firstPage);
    _start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduce != _reduce) {
      _reduce = reduce;
      _start();
    }
  }

  @override
  void didUpdateWidget(covariant BannerCarousel old) {
    super.didUpdateWidget(old);
    if (old.ads.length != widget.ads.length || old.seconds != widget.seconds) {
      if (widget.ads.isNotEmpty) _page = _page % widget.ads.length;
      _start();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _start() {
    _timer?.cancel();
    if (_reduce || widget.ads.length < 2) return;
    _timer =
        Timer.periodic(Duration(seconds: widget.seconds), (_) => _advance());
  }

  /// The next ad: always the page after the one on screen, never a jump back
  /// to the start.
  void _advance() {
    if (!mounted || !_controller.hasClients) return;
    final at = (_controller.page ?? _firstPage.toDouble()).round();
    _controller.animateToPage(at + 1, duration: _slide, curve: Curves.easeOut);
  }

  /// A finger on the banner pauses the rotation so nobody loses the ad they
  /// were reading; it resumes a few seconds after they let go.
  void _pause() => _timer?.cancel();

  void _resume() {
    if (_reduce || widget.ads.length < 2) return;
    _timer?.cancel();
    _timer = Timer(Duration(seconds: widget.seconds + 4), () {
      _advance();
      _resume();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ads = widget.ads;
    if (ads.isEmpty) return const SizedBox.shrink();
    // The height follows the ad itself: a card is the short banner; a poster
    // keeps the picture's own proportions, up to 260.
    final poster = ads[_page.clamp(0, ads.length - 1)].isPoster;
    return LayoutBuilder(builder: (context, cons) {
      final ratio = _ratios[_page] ?? 16 / 9;
      final posterH =
          math.min(260.0, cons.maxWidth / (ratio <= 0 ? 16 / 9 : ratio));
      return AnimatedContainer(
        duration: _fade,
        // With more than one ad the dots take the bottom strip, and the short
        // banner needs those few pixels back or the button is cut off.
        // On a desktop window the banner is a strip across the page, so it
        // keeps its own proportions instead of a phone-shaped 216 px box
        // (Ali, 1 Jan).
        height: poster
            ? posterH
            : (widget.compact
                ? (ads.length > 1 ? 158 : 150)
                : (kIsDesktop ? math.min(320.0, cons.maxWidth / 4.2) : 216)),
        child: Stack(
          children: [
            if (kIsDesktop && ads.length > 1)
              Positioned.fill(
                child: _AdStrip(
                  ads: ads,
                  height: (widget.compact ? 158.0 : 150.0),
                ),
              )
            else
            Positioned.fill(
              child: Listener(
                onPointerDown: (_) => _pause(),
                onPointerUp: (_) => _resume(),
                child: PageView.builder(
                  controller: _controller,
                  onPageChanged: (i) => setState(() => _page = i % ads.length),
                  itemBuilder: (context, i) => _ad(ads[i % ads.length]),
                ),
              ),
            ),
            // The dots live inside the banner, on the photo, a finger's width
            // above the bottom edge. One ad means no dots at all.
            if (ads.length > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 12,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < ads.length; i++)
                      AnimatedContainer(
                        duration: _fade,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _page ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == _page
                              ? Colors.white
                              : Colors.white.withOpacity(0.45),
                          borderRadius: BorderRadius.circular(3),
                          boxShadow: const [
                            BoxShadow(
                                color: Color(0x40000000),
                                blurRadius: 3,
                                offset: Offset(0, 1)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _ad(BannerAd ad) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // A card puts our words over the picture, so the picture is pushed
            // back: blurred and darkened until any writing in it stops being
            // readable. A poster is the picture itself, whole and untouched.
            if (ad.isPoster)
              ColoredBox(
                color: const Color(0xFF1A0A12),
                child: _image(ad, poster: true, onRatio: (r) {
                  final i = widget.ads.indexOf(ad);
                  if (i < 0 || _ratios[i] == r) return;
                  setState(() => _ratios[i] = r);
                }),
              )
            else
              ImageFiltered(
                imageFilter: ui.ImageFilter.blur(
                    sigmaX: 10, sigmaY: 10, tileMode: ui.TileMode.clamp),
                child: _image(ad),
              ),
            // The text stays readable over any photo Ali picks. A poster
            // brings its own words, so nothing is laid over it, and an ad with
            // no picture keeps the brand gradient clean instead of turning
            // black.
            if (!ad.isPoster && ad.image.isNotEmpty)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    colors: [Color(0xCC000000), Color(0xC0000000)],
                  ),
                ),
              ),
            Padding(
              padding: widget.compact
                  ? EdgeInsets.fromLTRB(
                      16, 10, 16, widget.ads.length > 1 ? 28 : 20)
                  : EdgeInsets.fromLTRB(
                      18, 18, 18, widget.ads.length > 1 ? 34 : 38),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  // No badge and no «إعلان» pill on the banner: the stores
                  // read that as an advertisement (Ali, 29 Dec). The panel's
                  // badge text is read but never drawn.
                  if (!ad.isPoster && ad.title.isNotEmpty)
                    Text(ad.title,
                        textAlign: TextAlign.start,
                        maxLines: widget.compact ? 1 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: widget.compact ? 17 : 22,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                  if (!ad.isPoster && ad.line.isNotEmpty) ...[
                    SizedBox(height: widget.compact ? 4 : 6),
                    Text(ad.line,
                        textAlign: TextAlign.start,
                        maxLines: widget.compact ? 1 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13.5, color: Color(0xEBFFFFFF))),
                  ],
                  ...[
                    SizedBox(height: widget.compact ? 6 : 12),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: 1,
                      heightFactor: 1,
                      child: GestureDetector(
                        // Ali (1 Jan): the banner's button is «تواصل مع الدعم»
                        // and opens the academy's WhatsApp - not the panel's
                        // «ابدأ خطة المراجعة» label.
                        onTap: openWhatsApp,
                        child: Container(
                          height: widget.compact ? 32 : 40,
                          padding: EdgeInsets.symmetric(
                              horizontal: widget.compact ? 14 : 18),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(tr('تواصل مع الدعم'),
                                  maxLines: 1,
                                  style: TextStyle(
                                      fontSize: widget.compact ? 12.5 : 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF1E1B4B))),
                              const SizedBox(width: 6),
                              Icon(Icons.arrow_back,
                                  size: widget.compact ? 14 : 16,
                                  color: const Color(0xFF1E1B4B)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _image(BannerAd ad,
      {bool poster = false, ValueChanged<double>? onRatio}) {
    if (ad.image.isEmpty) {
      return const DecoratedBox(
        decoration: BoxDecoration(gradient: kBannerFallback),
      );
    }
    return FutureBuilder<String>(
      future: Api.mediaUrl(ad.image),
      builder: (context, snap) {
        final url = snap.data ?? '';
        if (url.isEmpty) {
          return const DecoratedBox(
            decoration: BoxDecoration(gradient: kBannerFallback),
          );
        }
        if (poster) {
          return _WholeImage(url: url, onRatio: onRatio);
        }
        return Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const DecoratedBox(
            decoration: BoxDecoration(gradient: kBannerFallback),
          ),
        );
      },
    );
  }

  /// The panel writes its links the way the website writes them, such as
  /// «/user/exams». The last piece of the path is what names the screen, so
  /// every one of those opens inside the app. A link to another site opens in
  /// the browser, and a path the app does not know does nothing at all.
  void _open(BuildContext context, BannerAd ad) {
    final url = ad.buttonUrl.trim();
    if (url.isEmpty) return;
    if (url.toLowerCase().startsWith('http')) {
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)
          .catchError((_) => false);
      return;
    }
    final parts = (Uri.tryParse(url)?.path ?? url)
        .split('/')
        .where((s) => s.trim().isNotEmpty)
        .toList();
    // «/user/checkout/store~7»: the item's id rides on the last piece, so the
    // path still names the page it belongs to.
    final target =
        parts.isEmpty ? '' : parts.last.trim().toLowerCase().split('~').first;
    switch (target) {
      case 'courses':
      case 'catalog':
      case 'course':
        goBottomTab(1);
        break;
      case 'exams':
      case 'exam':
        goBottomTab(2);
        break;
      case 'library':
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const LibraryView()));
        break;
      case 'store':
      case 'books':
      case 'book':
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const BooksView()));
        break;
      case 'order':
      case 'orders':
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const OrdersView()));
        break;
      case 'checkout':
        // The platform's checkout page. Nothing is bought inside the app, so
        // the student lands where the thing itself is: the books, or the
        // course. A book checkout is «/user/checkout/store~<id>».
        if (url.toLowerCase().contains('store')) {
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const BooksView()));
        } else {
          goBottomTab(1);
        }
        break;
      case 'dashboard':
        goBottomTab(0);
        break;
      case 'home':
        // «الرئيسية» is a screen of its own now, opened from the side menu.
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const PlatformHomeView()));
        break;
      case 'account':
      case 'profile':
        goBottomTab(4);
        break;
      case 'live':
      case 'live-sessions':
      case 'sessions':
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const LiveListView()));
        break;
      case 'blog':
      case 'magazine':
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const BlogView()));
        break;
      case 'tools':
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const ToolsView()));
        break;
      case 'messages':
      case 'chats':
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const MessagesView()));
        break;
      case 'notifications':
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const NotificationsView()));
        break;
      case 'certificates':
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const CertificatesView()));
        break;
      case 'contact':
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const ContactView()));
        break;
      default:
        break;
    }
  }
}

/// A poster shown whole: the picture is never cropped, and its own
/// width-to-height ratio is reported so the banner can size itself to it.
class _WholeImage extends StatefulWidget {
  const _WholeImage({required this.url, this.onRatio});

  final String url;
  final ValueChanged<double>? onRatio;

  @override
  State<_WholeImage> createState() => _WholeImageState();
}

class _WholeImageState extends State<_WholeImage> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ui.Image? _image;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant _WholeImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _resolve();
  }

  void _resolve() {
    final old = _stream;
    if (old != null && _listener != null) old.removeListener(_listener!);
    final stream = NetworkImage(widget.url)
        .resolve(createLocalImageConfiguration(context));
    late final ImageStreamListener listener;
    listener = ImageStreamListener((info, _) {
      final w = info.image.width.toDouble();
      final h = info.image.height.toDouble();
      stream.removeListener(listener);
      // The picture is often already in memory, so this can land in the middle
      // of a build; both the size report and the swap wait for the frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (w > 0 && h > 0) widget.onRatio?.call(w / h);
        setState(() => _image = info.image);
      });
    }, onError: (_, __) {});
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  @override
  void dispose() {
    final s = _stream;
    if (s != null && _listener != null) s.removeListener(_listener!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    if (img == null) return const SizedBox.shrink();
    return RawImage(image: img, fit: BoxFit.contain);
  }
}

/// The brand gradient used behind a banner with no picture yet.
const kBannerFallback = LinearGradient(
  begin: Alignment.topRight,
  end: Alignment.bottomLeft,
  colors: [Color(0xFFE02B54), Color(0xFF5B1240)],
);
