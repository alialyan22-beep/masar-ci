import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'i18n.dart';

class ApiException implements Exception {
  ApiException(this.message, [this.status = 0]);
  final String message;
  final int status;
  @override
  String toString() => message;
}

/// Client for the platform API, mirroring the iOS app's MasarKit/API.swift:
/// a cookie session plus a persistent device cookie (mdv) and the MasarApp user agent.
class Api {
  static const String base = 'https://app-alielian.com';

  /// The last /api/public/app-config the update gate read. The platform keeps
  /// its own per-platform links and minimum versions there, so the share
  /// button and the gate both use this one copy.
  static Map<String, dynamic> appConfig = const {};
  static const String userAgent = 'MasarApp/2.0 (student)';

  /// The HTTP client. Tests swap in a mock; the app uses the default.
  static http.Client httpClient = http.Client();

  static final Map<String, String> _cookies = <String, String>{};
  static String deviceId = '';

  /// The platform's public settings (branding, banners, contact…), as the owner
  /// panel writes them. Loaded at start and refreshed with the dashboard.
  static Map<String, dynamic> settings = <String, dynamic>{};

  /// The app-specific block the platform serves beside the flat settings:
  /// `app.brand`, `app.contact`, `app.nav`, `app.homeBlocks`, `app.tools`,
  /// `app.texts`. Every reader falls back to the value the app ships with, so
  /// a missing or empty block changes nothing.
  static Map<String, dynamic> get appSettings => _asMap(settings['app']);

  /// The platform's card presets (`/api/public/card-presets`, also served in
  /// `app-config`): id → [c1, c2, cbg]. The owner can change them on the
  /// platform and the app follows without a new build; when the API has not
  /// answered, the values copied from `autocard.js` stand in.
  static Map<String, List<String>> cardPresets = Map<String, List<String>>.from(
      cardPresetFallback);

  /// The fifteen presets exactly as `autocard.js` ships them (name, c1, c2,
  /// cbg). Used only until the platform's own list arrives.
  static const Map<String, List<String>> cardPresetFallback = {
    'peach': ['#ea580c', '#fdba74', '#FBF1F2'],
    'red': ['#6c1e4a', '#d71e48', '#EE9EB0'],
    'blue': ['#1e3a8a', '#2f7bf0', '#8BB5F7'],
    'green': ['#14532d', '#22a559', '#6FC593'],
    'purple': ['#4c1d95', '#a24ee8', '#CFA3F3'],
    'orange': ['#9a3412', '#fbbf24', '#FBBF24'],
    'teal': ['#134e4a', '#14b8a6', '#45C7B9'],
    'dark': ['#111827', '#4b5563', '#B0B4BA'],
    'sky': ['#0284c7', '#7dd3fc', '#7DD3FC'],
    'pink': ['#db2777', '#f9a8d4', '#F9A8D4'],
    'gold': ['#d97706', '#fcd34d', '#FCD34D'],
    'mint': ['#059669', '#6ee7b7', '#6EE7B7'],
    'lavender': ['#7c3aed', '#c4b5fd', '#C4B5FD'],
    'lime': ['#65a30d', '#bef264', '#BEF264'],
    'aqua': ['#0891b2', '#67e8f9', '#67E8F9'],
  };

  static Map<String, dynamic> get appBrand => _asMap(appSettings['brand']);
  static Map<String, dynamic> get appContact => _asMap(appSettings['contact']);
  static Map<String, dynamic> get appTexts => _asMap(appSettings['texts']);

  static List<Map<String, dynamic>> get appNav =>
      _asList(appSettings['nav']);
  static List<Map<String, dynamic>> get appTools =>
      _asList(appSettings['tools']);
  static List<Map<String, dynamic>> get appHomeBlocks =>
      _asList(appSettings['homeBlocks']);

  static List<Map<String, dynamic>> _asList(dynamic v) => v is List
      ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : <Map<String, dynamic>>[];

  /// One contact value: the app block first, then the platform's flat
  /// settings, then whatever the caller passes as the shipped default.
  static String contactValue(String key, String fallback) {
    for (final v in [appContact[key], settings[key]]) {
      final t = '${v ?? ''}'.trim();
      if (t.isNotEmpty) return t;
    }
    return fallback;
  }

  static Future<void> loadSettings() async {
    try {
      final l = await publicGet('/api/public/lookups');
      final st = _asMap(l['settings']);
      if (st.isNotEmpty) settings = st;
      // The app block rides at the top level of the same answer.
      final app = _asMap(l['app']);
      if (app.isNotEmpty) settings['app'] = app;
      await loadCardPresets();
    } catch (_) {}
  }

  /// The platform's own preset table; a failed call keeps the shipped copy, so
  /// a card always has colours.
  static Future<void> loadCardPresets() async {
    try {
      final l = await publicGet('/api/public/card-presets');
      final rawRows = l['presets'];
      final rows = rawRows is List ? rawRows : const [];
      final out = <String, List<String>>{};
      for (final r in rows) {
        final m = _asMap(r);
        final id = '${m['id'] ?? ''}'.trim();
        if (id.isEmpty) continue;
        out[id] = [
          '${m['c1'] ?? ''}'.trim(),
          '${m['c2'] ?? ''}'.trim(),
          '${m['cbg'] ?? ''}'.trim(),
        ];
      }
      if (out.isNotEmpty) cardPresets = out;
    } catch (_) {}
  }

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('masar.cookies.v1') ?? '';
    if (raw.isNotEmpty) {
      try {
        final map = jsonDecode(raw);
        if (map is Map) {
          map.forEach((k, v) => _cookies['$k'] = '$v');
        }
      } catch (_) {}
    }
    deviceId = prefs.getString('masar.device.id') ?? '';
    if (deviceId.isEmpty) {
      final rnd = Random.secure();
      final sb = StringBuffer();
      for (var i = 0; i < 32; i++) {
        sb.write('0123456789abcdef'[rnd.nextInt(16)]);
      }
      deviceId = sb.toString();
      await prefs.setString('masar.device.id', deviceId);
    }
  }

  /// «تذكرني»: when it is off the session lives in memory only, so closing the
  /// app asks for the password again (Ali, 25 Dec).
  static bool persistCookies = true;

  static Future<void> _saveCookies() async {
    final prefs = await SharedPreferences.getInstance();
    if (!persistCookies) {
      await prefs.remove('masar.cookies.v1');
      return;
    }
    await prefs.setString('masar.cookies.v1', jsonEncode(_cookies));
  }

  static Future<void> clearCookies() async {
    _cookies.clear();
    await _saveCookies();
  }

  static String get cookieHeader {
    final parts = <String>['mdv=$deviceId'];
    _cookies.forEach((k, v) => parts.add('$k=$v'));
    return parts.join('; ');
  }

  static Map<String, String> _headers({bool json = false}) {
    final h = <String, String>{
      'accept': 'application/json',
      'accept-language': 'ar',
      'user-agent': userAgent,
      'cookie': cookieHeader,
    };
    if (json) h['content-type'] = 'application/json';
    return h;
  }

  /// The headers a picture request needs: the same session cookie the API
  /// uses, because /uploads and /m sit behind the same login.
  static Map<String, String> get imageHeaders => {
        'accept': 'image/*',
        'user-agent': userAgent,
        'cookie': cookieHeader,
      };

  static void _capture(http.Response r) {
    final raw = r.headers['set-cookie'];
    if (raw == null || raw.isEmpty) return;
    for (final chunk in raw.split(RegExp(r',(?=[^;,]+=)'))) {
      final pair = chunk.split(';').first.trim();
      final eq = pair.indexOf('=');
      if (eq <= 0) continue;
      final name = pair.substring(0, eq).trim();
      final value = pair.substring(eq + 1).trim();
      if (name.isEmpty) continue;
      if (value.isEmpty || value == 'deleted') {
        _cookies.remove(name);
      } else {
        _cookies[name] = value;
      }
    }
    _saveCookies();
  }

  static Uri _uri(String path, [Map<String, String>? query]) {
    final full = path.startsWith('http') ? path : base + path;
    final u = Uri.parse(full);
    if (query == null || query.isEmpty) return u;
    return u.replace(queryParameters: query);
  }

  static dynamic _decode(http.Response r) {
    final txt = utf8.decode(r.bodyBytes);
    if (r.statusCode >= 400) {
      var msg = tr('حصل خطأ في الاتصال بالمنصة (${r.statusCode})');
      try {
        final j = jsonDecode(txt);
        if (j is Map) {
          final m = (j['error'] ?? j['message'] ?? '').toString();
          if (m.isNotEmpty) msg = m;
        }
      } catch (_) {}
      throw ApiException(msg, r.statusCode);
    }
    if (txt.trim().isEmpty) return <String, dynamic>{};
    try {
      return jsonDecode(txt);
    } catch (_) {
      throw ApiException(tr('رد غير متوقع من المنصة'));
    }
  }

  static Future<dynamic> raw(String path,
      {String method = 'GET',
      Map<String, String>? query,
      Map<String, dynamic>? json,
      bool anonymous = false,
      Duration? timeout}) async {
    final wait = timeout ?? const Duration(seconds: 30);
    final uri = _uri(path, query);
    final headers = _headers(json: json != null);
    if (anonymous) headers.remove('cookie');
    http.Response r;
    try {
      if (method == 'GET') {
        r = await httpClient
            .get(uri, headers: headers)
            .timeout(wait);
      } else if (method == 'DELETE') {
        // A real DELETE with no body: the platform's photo route reads a body
        // as an upload and refuses it (Ali, 1 Jan: «حذف الصورة» failed).
        r = await httpClient
            .delete(uri, headers: headers)
            .timeout(wait);
      } else if (method == 'PUT') {
        r = await httpClient
            .put(uri, headers: headers, body: jsonEncode(json ?? {}))
            .timeout(wait);
      } else {
        r = await httpClient
            .post(uri, headers: headers, body: jsonEncode(json ?? {}))
            .timeout(wait);
      }
    } catch (e) {
      throw ApiException(tr('مش قادر أوصل للمنصة. اتأكد من الإنترنت وجرب تاني.'));
    }
    if (!anonymous) _capture(r);
    return _decode(r);
  }

  static Future<Map<String, dynamic>> get(String path,
          {Map<String, String>? query, Duration? timeout}) async =>
      _asMap(await raw(path, query: query, timeout: timeout));

  static Future<Map<String, dynamic>> publicGet(String path,
          {Map<String, String>? query}) async =>
      _asMap(await raw(path, query: query, anonymous: true));

  static Future<Map<String, dynamic>> post(String path,
          [Map<String, dynamic>? body]) async =>
      _asMap(await raw(path, method: 'POST', json: body));

  static Future<Map<String, dynamic>> put(String path,
          [Map<String, dynamic>? body]) async =>
      _asMap(await raw(path, method: 'PUT', json: body));

  static Map<String, dynamic> _asMap(dynamic v) =>
      v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  /// Downloads bytes through the authenticated session (media needs the cookie).
  static Future<List<int>> download(String path) async {
    final uri = _uri(path);
    final r = await httpClient
        .get(uri, headers: _headers())
        .timeout(const Duration(seconds: 60));
    if (r.statusCode == 401 || r.statusCode == 403) {
      // The signed /m link only works with the student's own session cookie
      // (s_student). A 403 here means the session is missing or expired — a
      // different thing from a file that will not open, so it says so
      // (Ali, 1 Jan).
      _mediaCache.clear();
      throw ApiException(
          tr('انتهت الجلسة. سجّل الدخول تاني وبعدها افتح الملف.'), r.statusCode);
    }
    if (r.statusCode >= 400) {
      throw ApiException(tr('تعذر تحميل الملف'), r.statusCode);
    }
    return r.bodyBytes;
  }

  /// Card pictures the platform renders (`/card/:id.png?v=…`). The version in
  /// the address changes when the owner edits the card on the platform, and
  /// the ETag lets an unchanged picture answer 304 instead of sending the
  /// bytes again.
  static final Map<String, Uint8List> _imageCache = {};
  static final Map<String, String> _imageEtag = {};

  /// Where the pictures live on the phone: a card is downloaded once and stays
  /// on disk, so coming back to a screen never downloads it again (Ali, 1 Jan:
  /// the lists were slow because every card was fetched again).
  static Directory? _imageDir;
  static Future<Directory?> _picturesDir() async {
    if (_imageDir != null) return _imageDir;
    try {
      final base = await getApplicationCacheDirectory();
      final dir = Directory('${base.path}/masar_cards');
      if (!await dir.exists()) await dir.create(recursive: true);
      _imageDir = dir;
      return dir;
    } catch (_) {
      return null;
    }
  }

  static String _imageKey(String p) =>
      base64Url.encode(utf8.encode(p)).replaceAll('=', '');

  /// The picture already on disk, if it was saved before.
  static Future<Uint8List?> _imageFromDisk(String p) async {
    try {
      final dir = await _picturesDir();
      if (dir == null) return null;
      final f = File('${dir.path}/${_imageKey(p)}');
      if (!await f.exists()) return null;
      final bytes = await f.readAsBytes();
      if (bytes.isEmpty) return null;
      _imageCache[p] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _saveImageToDisk(String p, Uint8List bytes) async {
    try {
      final dir = await _picturesDir();
      if (dir == null) return;
      await File('${dir.path}/${_imageKey(p)}').writeAsBytes(bytes, flush: false);
    } catch (_) {}
  }

  /// One card picture, through the signed-in session: memory, then disk, then
  /// the network. Null when it cannot be had (offline, 404, an empty body), so
  /// the caller can fall back.
  static Future<Uint8List?> downloadImage(String path) async {
    final p = path.trim();
    if (p.isEmpty) return null;
    final hit = _imageCache[p];
    if (hit != null) return hit;
    final onDisk = await _imageFromDisk(p);
    if (onDisk != null) return onDisk;
    try {
      final uri = _uri(p);
      final headers = Map<String, String>.from(_headers());
      final etag = _imageEtag[p];
      if (hit != null && etag != null && etag.isNotEmpty) {
        headers['If-None-Match'] = etag;
      }
      final r = await httpClient
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 45));
      if (r.statusCode == 304 && hit != null) return hit;
      if (r.statusCode >= 400) return hit;
      final body = r.bodyBytes;
      if (body.isEmpty) return hit;
      final newTag = r.headers['etag'] ?? '';
      _imageCache[p] = body;
      if (newTag.isNotEmpty) _imageEtag[p] = newTag;
      await _saveImageToDisk(p, body);
      return body;
    } catch (_) {
      return hit;
    }
  }

  static final Map<String, String> _mediaCache = {};

  /// Signed /m/ links carry an expiry inside the token, so a cached link is
  /// reused only while it is still valid.
  static Future<String> mediaUrl(String path) async {
    if (path.isEmpty) return '';
    if (path.startsWith('http')) return path;
    // The platform now hands out an already-signed link (`/m/<token>`) in the
    // lesson's own `pdfUrl`. Signing it again is what broke the PDF button: the
    // answer carried no map, so the app fell through to a route that 404s
    // (Ali, 1 Jan). A signed link is used as it comes.
    if (path.startsWith('/m/')) {
      final full = base + path;
      _mediaCache[path] = full;
      return full;
    }
    final hit = _mediaCache[path];
    if (hit != null) {
      final exp = _signedExpiry(hit);
      if (exp == null ||
          DateTime.now().isBefore(exp.subtract(const Duration(minutes: 2)))) {
        return hit;
      }
      _mediaCache.remove(path);
    }
    final r = await post('/api/media/sign', {
      'files': [path]
    });
    final map = r['map'];
    if (map is! Map) return '';
    final signed = (map[path] ?? '').toString();
    if (signed.isEmpty) return '';
    final full = signed.startsWith('http') ? signed : base + signed;
    _mediaCache[path] = full;
    return full;
  }

  /// The platform's banner block: the slides, their interval and every
  /// appearance setting the owner controls. The dashboard reads this first and
  /// falls back to the flat settings when it is not there.
  static Future<Map<String, dynamic>> publicBanners() async {
    try {
      return _asMap(await publicGet('/api/public/banners'));
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  /// Signs several paths in **one** request (`files` is the field the platform
  /// reads) and returns path → signed link. A path the platform did not answer
  /// for is simply absent, so the caller can say so plainly.
  static Future<Map<String, String>> mediaUrls(List<String> paths) async {
    final want = paths
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && !e.startsWith('http') && !e.startsWith('/m/'))
        .toList();
    if (want.isEmpty) return const {};
    try {
      final r = await post('/api/media/sign', {'files': want});
      final map = r['map'];
      if (map is! Map) return const {};
      final out = <String, String>{};
      map.forEach((k, v) {
        final signed = '$v'.trim();
        if (signed.isEmpty) return;
        final full = signed.startsWith('http') ? signed : base + signed;
        out['$k'] = full;
        _mediaCache['$k'] = full;
      });
      return out;
    } catch (_) {
      return const {};
    }
  }

  /// Drops a cached signed link, e.g. after the player got a 403.
  static void forgetMedia(String path) => _mediaCache.remove(path);

  /// /m/<base64url("name|expiryMillis|sig")>.<sig>
  static DateTime? _signedExpiry(String url) {
    try {
      final segs = Uri.parse(url).pathSegments;
      if (segs.length < 2) return null;
      final payload = segs[1].split('.').first;
      final text = utf8.decode(base64Url.decode(base64Url.normalize(payload)));
      final parts = text.split('|');
      if (parts.length < 2) return null;
      final ms = int.tryParse(parts[1]);
      if (ms == null) return null;
      return DateTime.fromMillisecondsSinceEpoch(ms);
    } catch (_) {
      return null;
    }
  }

  static String abs(String path) {
    if (path.isEmpty) return '';
    if (path.startsWith('http')) return path;
    return base + path;
  }
}
