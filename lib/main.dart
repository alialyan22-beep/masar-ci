import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:media_kit/media_kit.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:screen_protector/screen_protector.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'platform.dart';
import 'screens/account.dart';
import 'screens/books.dart';
import 'screens/catalog.dart';
import 'screens/courses.dart';
import 'screens/exams.dart';
import 'screens/leaderboard.dart';
import 'screens/notifications.dart';
import 'screens/pdf_view.dart';
import 'screens/platform_home.dart';
import 'screens/tools.dart';
import 'screens/menu.dart';
import 'screens/login.dart';
import 'screens/main_tabs.dart';
import 'screens/update_blocked.dart';
import 'push.dart';
import 'screen_guard.dart';
import 'session.dart';
import 'ui.dart';
import 'widgets/shell.dart';
import 'i18n.dart';
import 'theme.dart';

/// Must stay equal to `version:` in pubspec.yaml (the APK's versionName), so the
/// forced-update check compares the same number the store sees.
/// A build-time switch used only by the Windows screenshot job: it opens one
/// page straight away so the runner can photograph it without signing in.
/// It is empty in every shipped build, so nothing there changes.
const String kShotPage = String.fromEnvironment('SHOT_PAGE');
/// The same job signs in with the academy's own test student so the pages that
/// sit behind a login (dashboard, كورساتي, exams...) can be photographed too.
/// Both are empty in every shipped build.
const String kShotLogin = String.fromEnvironment('SHOT_LOGIN');
const String kShotPass = String.fromEnvironment('SHOT_PASS');
/// How far down the photographed page is scrolled before the camera goes off,
/// so a section that sits low on a long page can be a picture of its own.
const int kShotScroll = int.fromEnvironment('SHOT_SCROLL');
/// The id the photographed page needs (an exam, a lesson file).
const String kShotId = String.fromEnvironment('SHOT_ID');
/// Fallback only: the update gate reads the version the app was actually
/// installed with (Ali, 2 Jan: a hard-coded number kept an older build on the
/// forced-update screen even when the file itself was newer).
const String kAppVersion = '1.5.22';
// Ali (30 Dec): the academy's number, the same one the platform's own settings
// carry (/api/public/lookups -> settings.whatsapp = 201143982522).
const String kWhatsApp = '201143982522';
// Telegram is a different account from the WhatsApp one and keeps its own
// number, which is the platform's settings.telegram.
const String kTelegram = '+201126529544';
const String kMessenger = 'ali.alyan.92';
// The rest of the contact details match the platform's public settings
// (GET /api/public/lookups -> settings): email, messenger.
const String kEmail = 'info@app-alielian.com';

Future<void> openUrl(String url) async {
  final uri = Uri.parse(url);
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
}

/// Opens the app's own deep link when the app is installed and falls back to the
/// web link, so the user never has to go through a browser to reach us.
Future<void> openAppOrWeb(String appUrl, String webUrl) async {
  try {
    if (await launchUrl(Uri.parse(appUrl),
        mode: LaunchMode.externalApplication)) {
      return;
    }
  } catch (_) {}
  try {
    await launchUrl(Uri.parse(webUrl), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

/// The contact details are read from the platform on every tap (app.contact,
/// then the flat settings), and only fall back to the shipped numbers when the
/// platform sends nothing. Ali (30 Dec): change it on the platform and the app
/// follows.
String get academyWhatsApp {
  final raw = Api.contactValue('whatsapp', kWhatsApp);
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  return digits.isEmpty ? kWhatsApp : digits;
}

String get academyTelegram {
  final raw = Api.contactValue('telegram', kTelegram).trim();
  if (raw.isEmpty) return kTelegram;
  return raw.startsWith('+') ? raw : '+$raw';
}

/// The Messenger handle, cleaned to a plain username or numeric page id: the
/// platform may send a bare handle, an m.me link or a facebook.com link.
String get academyMessenger {
  final raw = Api.contactValue('messenger', kMessenger).trim().isEmpty
      ? kMessenger
      : Api.contactValue('messenger', kMessenger).trim();
  return messengerHandle(raw);
}

/// Strips whatever shape the platform sent down to the handle itself.
String messengerHandle(String raw) {
  var v = raw.trim();
  v = v.replaceAll(RegExp(r'^https?://'), '');
  v = v.replaceAll(
      RegExp(r'^(www\.)?(m\.me|m\.facebook\.com|facebook\.com|messenger\.com|www\.messenger\.com)/'),
      '');
  v = v.split('?').first.split('#').first;
  v = v.replaceAll(RegExp(r'/+$'), '');
  return v;
}

/// The two addresses a Messenger tap uses (Ali, 1 Jan). The app's own scheme
/// only understands a numeric page id; a username goes through m.me, which
/// Android opens in Messenger when it is installed and in the browser when it
/// is not, so the tap never dead-ends.
({String? app, String web}) messengerTargets(String handle) {
  final h = messengerHandle(handle);
  final numeric = RegExp(r'^[0-9]+$').hasMatch(h);
  return (
    app: numeric ? 'fb-messenger://user-thread/$h' : null,
    web: 'https://m.me/$h',
  );
}

String get academyEmail {
  final v = Api.contactValue('email', kEmail).trim();
  return v.isEmpty ? kEmail : v;
}

Future<void> openWhatsApp() => openAppOrWeb(
    'whatsapp://send?phone=$academyWhatsApp',
    'https://wa.me/$academyWhatsApp');

Future<void> openTelegram() => openAppOrWeb(
    'tg://resolve?phone=$academyTelegram', 'https://t.me/+$academyTelegram');

Future<void> openMessenger() async {
  final t = messengerTargets(academyMessenger);
  if (t.app != null) {
    await openAppOrWeb(t.app!, t.web);
    return;
  }
  try {
    if (await launchUrl(Uri.parse(t.web),
        mode: LaunchMode.externalApplication)) {
      return;
    }
  } catch (_) {}
  // Last resort: let the platform pick any handler, so the tap never dies.
  try {
    await launchUrl(Uri.parse(t.web));
  } catch (_) {}
}

Future<void> openEmail() => openAppOrWeb(
    tr('mailto:$academyEmail?subject=${Uri.encodeComponent('استفسار')}'),
    'mailto:$academyEmail');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  // One place decides how each system is asked to keep the screen private.
  await ScreenGuard.start();
  await I18n.init();
  await ThemeCtl.init();
  await Api.init();
  await Api.loadSettings();
  runApp(const MasarApp());
}

class MasarApp extends StatefulWidget {
  const MasarApp({super.key});

  @override
  State<MasarApp> createState() => _MasarAppState();
}

class _MasarAppState extends State<MasarApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Ten minutes in the background and the student is signed out, the same
  /// rule the platform's student pages follow on the web (Ali, 27 Dec). Coming
  /// back before that keeps the session untouched.
  static const Duration _idleLimit = Duration(minutes: 10);
  DateTime? _leftAt;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _leftAt = DateTime.now();
      return;
    }
    if (state != AppLifecycleState.resumed) return;
    final left = _leftAt;
    _leftAt = null;
    if (left == null) return;
    if (DateTime.now().difference(left) < _idleLimit) return;
    if (Session.i.user == null) return;
    Session.i.logout();
  }

  /// «حسب النظام» follows the phone's own light/dark setting while the app runs.
  @override
  void didChangePlatformBrightness() {
    ThemeCtl.platformBrightness.value =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable:
          Listenable.merge([I18n.lang, ThemeCtl.listenable, ThemeCtl.scale]),
      builder: (context, _) => _app(),
    );
  }

  Widget _app() {
    return MaterialApp(
      scaffoldMessengerKey: Push.messengerKey,
      title: tr('منصة علي عليان'),
      debugShowCheckedModeBanner: false,
      navigatorKey: appNavKey,
      theme: buildTheme(Pal.light).data,
      darkTheme: buildTheme(Pal.dark).data,
      themeMode: ThemeCtl.isDark ? ThemeMode.dark : ThemeMode.light,
      locale: I18n.locale,
      supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        // A desktop window reports logical pixels already divided by the
        // Windows display scale (200% gives a 960-wide window on a 1920
        // screen). Scaling the text on top of that doubled everything, so on
        // the desktop the text stays at 1.0 and only the window grows.
        final scale = kIsDesktop ? 1.0 : ThemeCtl.scale.value;
        final content = Directionality(
          textDirection: I18n.direction,
          // «حجم الخط» from «حسابي» scales every screen at once.
          child: MediaQuery.withClampedTextScaling(
            minScaleFactor: scale,
            maxScaleFactor: scale,
            child: child ?? const SizedBox.shrink(),
          ),
        );
        if (!kIsDesktop) return content;
        // Ali (1 Jan): no white bands down the sides of any page. The window
        // is the page; each screen keeps its own small inner padding, and the
        // tab pages take their width from the rail instead of a fixed column.
        // Ali (2 Jan): the السابق/التالي bar is chrome, not page content: it
        // sits here, outside every screen, so nothing pushed on top can cover
        // it.
        return ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: ListenableBuilder(
            listenable: Session.i,
            builder: (context, _) => Column(
              children: [
                Expanded(child: content),
                // Signed in only: the login screen carries no pager.
                if (Session.i.loggedIn) const MainPagerBar(),
              ],
            ),
          ),
        );
      },
      home: kShotPage.isEmpty || kShotPage == 'home'
          ? const RootView()
          : _ShotHost(child: _shotPage()),
    );
  }
}

/// One page of the app, opened straight away for the screenshot job.
Widget _shotPage() {
  switch (kShotPage) {
    case 'books':
      return const BooksView();
    case 'menu':
      return const MenuView();
    case 'platform-home':
      return const PlatformHomeView();
    case 'courses':
      return const CoursesView();
    case 'exams':
      return const ExamsView();
    case 'tools':
      return const ToolsView();
    case 'catalog':
      return const CatalogView();
    case 'notifications':
      return const NotificationsView();
    case 'account':
      return const AccountView();
    case 'leaderboard':
      return const LeaderboardView();
    case 'exam-question':
      return ExamRunnerView(examId: kShotId, title: '');
    case 'pdf':
      return const _PdfShot();
    default:
      return const MenuView();
  }
}

/// Opens a real lesson file of the signed-in student in the app's own viewer,
/// so the التالي / الرجوع buttons under the page are photographed as they are.
class _PdfShot extends StatefulWidget {
  const _PdfShot();

  @override
  State<_PdfShot> createState() => _PdfShotState();
}

class _PdfShotState extends State<_PdfShot> {
  Uint8List? _bytes;
  String _title = 'ملف الدرس';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final courses = await Api.get('/api/student/courses');
      for (final c in listOf(courses['courses'])) {
        final id = strOf(mapOf(c)['id']);
        if (id.isEmpty) continue;
        final detail = await Api.get('/api/student/courses/$id');
        for (final sec in listOf(detail['sections'])) {
          for (final it in listOf(mapOf(sec)['items'])) {
            final item = mapOf(it);
            if (strOf(item['type']) != 'file') continue;
            final lesson =
                await Api.get('/api/student/lesson/${strOf(item['id'])}');
            final path = strOf(mapOf(lesson['lesson'])['pdfUrl']);
            if (path.isEmpty) continue;
            final signed = await Api.mediaUrl(path);
            if (signed.isEmpty) continue;
            final bytes = await Api.download(signed);
            if (!mounted) return;
            setState(() {
              _bytes = Uint8List.fromList(bytes);
              _title = strOf(item['title']);
            });
            return;
          }
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final b = _bytes;
    if (b == null) return const SizedBox.shrink();
    return PdfViewScreen(bytes: b, title: _title);
  }
}

/// Signs the shot build in with the academy's test student, gives the page time
/// to load, then scrolls it by [kShotScroll]. Only ever reached from a build made
/// with SHOT_PAGE set, which no shipped build is.
class _ShotHost extends StatefulWidget {
  const _ShotHost({required this.child});
  final Widget child;

  @override
  State<_ShotHost> createState() => _ShotHostState();
}

class _ShotHostState extends State<_ShotHost> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    if (kShotLogin.isNotEmpty && kShotPass.isNotEmpty) {
      try {
        await Session.i.login(kShotLogin, kShotPass, true);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _ready = true);
    if (kShotScroll > 0) {
      await Future<void>.delayed(const Duration(seconds: 6));
      _scrollBy(kShotScroll.toDouble());
      await Future<void>.delayed(const Duration(seconds: 2));
      _scrollBy(kShotScroll.toDouble());
    }
  }

  /// Walks the tree for the page's scroll view and moves it down, so a section
  /// low on a long page can be photographed on its own.
  void _scrollBy(double dy) {
    void visit(Element e) {
      if (e is StatefulElement && e.state is ScrollableState) {
        final st = e.state as ScrollableState;
        if (!st.position.hasContentDimensions) return;
        final target = (st.position.pixels + dy)
            .clamp(0.0, st.position.maxScrollExtent)
            .toDouble();
        st.position.jumpTo(target);
        return;
      }
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
  }

  @override
  Widget build(BuildContext context) =>
      _ready ? widget.child : const SizedBox.shrink();
}

class RootView extends StatefulWidget {
  const RootView({super.key});

  @override
  State<RootView> createState() => _RootViewState();
}

class _RootViewState extends State<RootView> {
  final _session = Session.i;
  bool _splashHeld = false;
  bool _gateChecked = false;
  String? _blockedMinVersion;
  String? _blockedStoreUrl;
  String _blockedMessage = '';

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _splashHeld = true);
    });
    // The screenshot job only: a real login through the app's own code, so the
    // screens it photographs are the ones a signed-in student sees.
    if (kShotLogin.isNotEmpty && kShotPass.isNotEmpty) {
      await _session.login(kShotLogin, kShotPass, true);
    }
    // Nothing at startup may hold the splash: every step is capped and the
    // boot as a whole falls through to the login screen / home.
    await Future.wait([
      _checkUpdateGate().timeout(const Duration(seconds: 6), onTimeout: () {
        if (mounted) setState(() => _gateChecked = true);
      }),
      _session.bootstrap().timeout(const Duration(seconds: 9), onTimeout: () {
        _session.endChecking();
      }),
    ]);
    // Notifications are set up as soon as the app opens: the permission prompt
    // and the general topic do not need an account. The token is linked to the
    // student again the moment they sign in.
    Push.init();
    _session.addListener(_maybeStartPush);
    _maybeStartPush();
  }

  /// The forced-update gate. The platform keeps its switch in the settings
  /// (`minVerAndroid` / `minVerIos` / `appForce` / `appUpdateMsg`), so those are
  /// read as well as /api/public/app-config: whatever Ali turns on there has to
  /// reach the app. Whichever source gives a higher minimum version wins.
  bool _pushStarted = false;

  void _maybeStartPush() {
    if (_pushStarted || !_session.loggedIn) return;
    _pushStarted = true;
    Push.registerToken();
  }

  @override
  void dispose() {
    _session.removeListener(_maybeStartPush);
    super.dispose();
  }

  /// The platform's own name for this build, the key it uses in `links` and
  /// `minVersions`: android, ios, mac, windows.
  static String get _platformKey => Platform.isWindows
      ? 'windows'
      : Platform.isMacOS
          ? 'mac'
          : Platform.isIOS
              ? 'ios'
              : 'android';

  Future<void> _checkUpdateGate() async {
    // The installed build's own version, straight from the package. The
    // constant above is only the fallback when the platform will not say.
    var appVersion = kAppVersion;
    try {
      final info = await PackageInfo.fromPlatform();
      final v = info.version.trim();
      if (v.isNotEmpty) appVersion = v;
    } catch (_) {}
    var minVersion = '';
    var forced = false;
    var storeUrl = '';
    var message = '';
    final key = _platformKey;
    final mobile = key == 'android' || key == 'ios';
    try {
      final config = await Api.get('/api/public/app-config',
          timeout: const Duration(seconds: 5));
      Api.appConfig = Map<String, dynamic>.from(config);
      // Each platform has its own floor: Windows is told 1.4.6 while Android
      // is told 1.5.9, and neither may hold the other back.
      minVersion = strOf(mapOf(config['minVersions'])[key]).trim();
      if (minVersion.isEmpty && mobile) {
        minVersion = strOf(config['minVersion']).trim();
      }
      forced = boolOf(config['forceUpdate']) ?? false;
      storeUrl = strOf(mapOf(config['links'])[key]).trim();
    } catch (_) {}
    try {
      final l = await Api.publicGet('/api/public/lookups');
      final st = mapOf(l['settings']);
      // The older settings keys only ever described the two phone stores.
      if (mobile) {
        final platMin =
            (key == 'ios' ? strOf(st['minVerIos']) : strOf(st['minVerAndroid']))
                .trim();
        if (platMin.isNotEmpty &&
            (minVersion.isEmpty || _compareVersions(platMin, minVersion) > 0)) {
          minVersion = platMin;
        }
      }
      if (boolOf(st['appForce']) == true) forced = true;
      final msg = strOf(st['appUpdateMsg']).trim();
      if (msg.isNotEmpty) message = msg;
      final play = strOf(st['googlePlayUrl']).trim();
      if (key == 'android' && play.isNotEmpty) storeUrl = play;
    } catch (_) {}
    final older =
        minVersion.isNotEmpty && _compareVersions(appVersion, minVersion) < 0;
    if (forced && older) {
      if (mounted) {
        setState(() {
          _blockedMinVersion = minVersion;
          _blockedStoreUrl = storeUrl.isEmpty ? null : storeUrl;
          _blockedMessage = message;
        });
      }
    }
    if (mounted) setState(() => _gateChecked = true);
  }

  static int _compareVersions(String a, String b) {
    final pa = a.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final pb = b.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final n = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < n; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x < y ? -1 : 1;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _session,
      builder: (context, _) {
        if (_blockedMinVersion != null) {
          // Forced means forced: no «متابعة» button, the old build stays
          // locked until the student updates.
          return UpdateBlockedScreen(
            minVersion: _blockedMinVersion!,
            storeUrl: _blockedStoreUrl,
            message: _blockedMessage,
            // App Review 2.1: on iOS there may be no App Store listing yet,
            // and a locked app with nowhere to send the student is a dead end.
            // Android keeps the hard block.
            onContinue: kIsIOS && _blockedStoreUrl == null
                ? () => setState(() => _blockedMinVersion = null)
                : null,
          );
        }
        if (!_gateChecked || !_splashHeld || _session.checking) {
          return const SplashView();
        }
        return _session.loggedIn ? const MainTabs() : const LoginScreen();
      },
    );
  }
}

class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    // Small phones get a smaller mark and type so nothing looks oversized.
    final w = MediaQuery.of(context).size.width;
    final k = (w / 390).clamp(0.68, 1.0);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE8345F), Color(0xFF3D0B3F)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 3),
              Container(
                width: 252 * k,
                height: 252 * k,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: const [
                    BoxShadow(
                        color: Color(0x4DFFFFFF),
                        blurRadius: 40,
                        spreadRadius: 6),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset('assets/ali_circle.png', fit: BoxFit.cover),
              ),
              SizedBox(height: 34 * k),
              SizedBox(
                width: double.infinity,
                child: Text(tr('علي عليان'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontFamily: 'Ruqaa',
                        fontSize: 46 * k,
                        color: Colors.white,
                        fontWeight: FontWeight.w700)),
              ),
              SizedBox(height: 10 * k),
              SizedBox(
                width: double.infinity,
                child: Text(tr('مدرس المناهج الدولية'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontFamily: 'Ruqaa',
                        fontSize: 26 * k,
                        color: const Color(0xFFEBC57A),
                        fontWeight: FontWeight.w700)),
              ),
              const Spacer(flex: 4),
              SizedBox(
                width: 300 * k,
                child: const ClipRRect(
                  borderRadius: BorderRadius.all(Radius.circular(6)),
                  child: LinearProgressIndicator(
                    minHeight: 5,
                    backgroundColor: Color(0x4DFFFFFF),
                    valueColor: AlwaysStoppedAnimation(Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}
