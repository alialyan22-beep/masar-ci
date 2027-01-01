import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../main.dart' show openUrl;
import '../platform.dart';
import '../push.dart';
import '../session.dart';
import '../ui.dart';
import 'book_detail.dart';
import 'books.dart';
import 'catalog.dart';
import 'certificates.dart';
import 'courses.dart';
import 'exams.dart';
import 'live.dart';
import 'day_tools.dart';
import 'search.dart';
import 'tools_study.dart';
import '../widgets/banner.dart';
import '../widgets/book_card.dart';
import '../widgets/course_card.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

/// «لوحة التحكم» — the same eleven blocks, in the same order, as the student
/// dashboard on app-alielian.com (sthome.js): hero + four chips, مهامك
/// النهارده, امتحاناتك ودرجاتك, كمّل من حيث وقفت, الجلسة القادمة, تقدمك في
/// الكورسات, تقويم الشهر, شاراتك وإنجازاتك, لوحة المتصدرين, then the four
/// stat cards at the end.
class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> with WidgetsBindingObserver {
  static List<String> get _lines => [
        tr('كل درس بتخلصه بيقربك من حلمك 🌟'),
        tr('أنت أقوى مما تتخيل، كمّل! 💪'),
        tr('خطوة صغيرة النهاردة، نجاح كبير بكرة 🚀'),
        tr('المذاكرة المنتظمة أحلى من المذاكرة الكتير مرة واحدة 😉'),
        tr('فخورين بيك، استمر! 🎉'),
        tr('ابتسم وابدأ، اللغة العربية حلوة 💛'),
        tr('درس واحد بس النهاردة وهتحس بالفرق ✨'),
        tr('التعلم رحلة، وأنت ماشي صح 🧭'),
        tr('كل يوم بتتعلم فيه هو يوم مكسوب 🌈'),
        tr('اجتهادك النهاردة هيفرحك بكرة 🥳'),
        tr('أنت قدها! 🔥'),
        tr('راجع شوية وارتاح شوية، وهتنجح 🌿'),
        tr('حماسك هو سر تفوقك ⚡'),
        tr('يوم جديد، فرصة جديدة للتفوق 🌞'),
      ];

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

  Map<String, dynamic>? _stats;
  List<dynamic> _courses = [];
  List<dynamic> _exams = [];
  bool _loading = true;
  String? _error;

  /// The id of the session being opened from today's banner, so a double tap
  /// cannot fire two join requests.
  String? _joiningLive;

  /// «تحدي النحو اليومي» — the same payload the tool itself reads, so the card
  /// on the dashboard and the screen behind it show the same question.
  Map<String, dynamic>? _grammar;

  /// The platform's one-shot summary of the day's blocks (`/api/student/
  /// day-blocks`): which of تحدي النحو / بطاقة اليوم / فيديو اليوم / أخطائي
  /// exist for this student right now.
  Map<String, dynamic>? _dayBlocks;

  /// The real courses behind «الكورسات المقترحة» on the dashboard.
  List<Map<String, dynamic>> _suggested = [];

  /// The books behind «الكتب المقترحة» — the platform's own products from the
  /// same public home answer (Ali, 1 Jan).
  List<Map<String, dynamic>> _suggestedBooks = [];

  /// The owner panel's banner list and its rotation speed.
  List<BannerAd> _ads = const [];
  int _bannerSeconds = 5;

  /// The owner panel's moving strip (the platform's red marquee) and its
  /// support button.
  List<BannerText> _marquee = const [];
  double _marqueeSize = 19;
  Color? _marqueeColor;
  String _marqueeBg = '';
  String _marqueeInk = '';
  String _marqueeBorder = '';
  String _marqueeSupportText = '';
  String _marqueeSupportUrl = '';

  /// The banner's height and its hairline, both set in the owner panel
  /// (`bannerHeight`, `bannerBorderWidth`). Ali (1 Jan): the banner is a big
  /// one now, not the thin 56 strip.
  double _marqueeHeight = 112;
  double _marqueeBorderW = 0;

  /// The pictures and the course cards the owner put in the banner
  /// (`bannerImages`, `bannerCourses`); the app draws the platform's own card
  /// for each course.
  List<String> _bannerImages = const [];
  List<String> _bannerCourseIds = const [];

  /// `bannerDirection`: `right` (the platform's direction) or `left`.
  String _bannerDir = 'right';

  /// `bannerMarquee` — the panel's «تحريك» switch.
  bool _bannerRotate = true;

  /// «لاحقاً» on the notification card: the student said not now, so the card
  /// stays closed and nothing else waits on notifications (Ali, 1 Jan).
  bool _notifLater = false;

  /// `notif_prompt_v2`: '' until the student answers the notification card,
  /// then 'asked' or 'dismissed'. Reading the phone's permission alone was not
  /// reliable enough (Ali, 1 Jan), so this local key is what decides whether
  /// the card shows.
  String _notifFlag = 'loading';

  static const String _notifKey = 'notif_prompt_v2';

  Future<void> _readNotifFlag() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final v = prefs.getString(_notifKey) ?? '';
      if (mounted) setState(() => _notifFlag = v);
    } catch (_) {
      if (mounted) setState(() => _notifFlag = '');
    }
  }

  Future<void> _setNotifFlag(String value) async {
    setState(() => _notifFlag = value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_notifKey, value);
    } catch (_) {}
  }

  /// The card shows whenever the phone does not allow notifications, and
  /// «لاحقاً» only closes it for this session — so a student who refused, or
  /// turned them off later, always sees it again on the next open (Ali, 1 Jan).
  bool get _showNotifCard =>
      !Push.permissionGranted && !_notifLater && _notifFlag == '';

  /// Where the next lesson sits inside its course (real course structure).
  int? _contIndex;
  int? _contTotal;
  String _contDuration = '';

  /// The second the student stopped at in that lesson (the same value the
  /// player saves), and the course's own picture for the card.
  String _contPos = '';
  String _contImage = '';

  bool _lbJoined = false;
  List<dynamic> _lbRows = [];
  bool _lbBusy = false;
  String? _lbError;

  Timer? _tick;

  /// The ad is not the first thing on the screen: it slides in after the first
  /// small scroll, and stays from then on.
  bool _bannerOn = false;
  final ScrollController _scroll = ScrollController();

  /// Ali (1 Jan): the ad banner is the very first thing on the page, so it no
  /// longer waits for the first scroll — it is there as soon as the dashboard
  /// has the panel's banners.
  bool get _bannerShown => _ads.isNotEmpty && _blockShown('banner');

  @override
  void initState() {
    // Ali (1 Jan): the phone's answer is read again every time the app comes
    // back — the student may have turned notifications on in the settings page
    // the card sent him to.
    WidgetsBinding.instance.addObserver(this);
    _readNotifFlag();
    // Ali (1 Jan): the notification question is a card at the top of the
    // dashboard, asked once and answerable — a dialog whose buttons were dead
    // (the overlay swallowed the taps) is gone.
    super.initState();
    _load();
    // Ali (30 Dec): an exam result he never saw is celebrated with its sound
    // the first time the app opens again.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showUnseenResultIfAny(context);
    });
    _scroll.addListener(() {
      if (!_bannerOn && _scroll.hasClients && _scroll.offset > 24) {
        setState(() => _bannerOn = true);
      }
    });
    // The countdown under «الجلسة القادمة» refreshes every 30 seconds, like
    // the platform's own timer.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Push.refreshPermission().then((_) {
        if (mounted) setState(() {});
      });
      _readNotifFlag();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        Api.get('/api/student/home'),
        Api.get('/api/student/courses'),
        Api.get('/api/student/exams'),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = results[0];
        final c = listOf(results[1]['courses']);
        _courses = c.isNotEmpty ? c : listOf(results[0]['courses']);
        _exams = listOf(results[2]['exams']);
        _loading = false;
      });
      _loadGrammar();
      _loadDayBlocks();
      _readBanners();
      _loadLeaderboard();
      _loadSuggested();
      _loadContinueMeta();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : tr('مش قادر أحمّل بياناتك');
        _loading = false;
      });
    }
  }

  /// Fills «كورسات مقترحة» from the public catalogue: the student's own stage
  /// first, never a course he is already in. Six cards at most.
  Future<void> _loadSuggested() async {
    try {
      final d = await Api.publicGet('/api/public/courses');
      if (!mounted) return;
      final mine = {for (final c in _courses.map(mapOf)) strOf(c['id'])};
      final year = strOf((Session.i.user ?? {})['yearId']);
      final category = strOf((Session.i.user ?? {})['categoryId']);
      final all = listOf(d['courses'])
          .map(mapOf)
          .where((c) => c['active'] != false)
          // Ali (30 Dec): another grade's course is never suggested.
          .where((c) {
            final cy = strOf(c['yearId']);
            return cy.isEmpty || year.isEmpty || cy == year;
          })
          .where((c) => !mine.contains(strOf(c['id'])))
          .toList();
      final stage = all
          .where((c) =>
              (year.isEmpty || strOf(c['yearId']) == year) &&
              (category.isEmpty || strOf(c['categoryId']) == category))
          .toList();
      var pick = stage;
      // A stage can carry one or two courses; top the row up from the same
      // track so the block never looks empty.
      if (pick.length < 3) {
        final ids = {for (final c in pick) strOf(c['id'])};
        final sameTrack = all
            .where((c) =>
                !ids.contains(strOf(c['id'])) &&
                (category.isEmpty || strOf(c['categoryId']) == category))
            .toList();
        pick = [...pick, ...sameTrack];
      }
      if (pick.isEmpty) pick = all;
      setState(() => _suggested = pick.take(6).toList());
    } catch (_) {
      // Optional block: the dashboard stands without it.
    }
    // The books come from the same public home answer (`products`), and its
    // `courses` stand in when the catalogue call gave nothing (Ali, 1 Jan).
    try {
      final h = await Api.publicGet('/api/public/home');
      if (!mounted) return;
      // Ali (1 Jan): the suggested books are the student's own grade only — a
      // KG book stays open to everyone.
      final year =
          strOf((Session.i.user ?? const <String, dynamic>{})['yearId']);
      final books = listOf(h['products']).map(mapOf).where((p) {
        final py = strOf(p['yearId']);
        final name =
            '${strOf(p['gradeName'])} ${strOf(p['yearName'])}'.toUpperCase();
        if (name.contains('KG')) return true;
        if (py.isEmpty || year.isEmpty) return true;
        return py == year;
      }).toList();
      final courses = listOf(h['courses']).map(mapOf).toList();
      setState(() {
        _suggestedBooks = books.take(6).toList();
        if (_suggested.isEmpty) _suggested = courses.take(6).toList();
      });
    } catch (_) {}
  }

  Future<void> _loadLeaderboard() async {
    try {
      final r = await Api.get('/api/student/leaderboard');
      if (!mounted) return;
      setState(() {
        _lbJoined = boolOf(r['joined']) == true;
        _lbRows = listOf(r['rows']);
      });
    } catch (_) {
      // The leaderboard is optional; the rest of the dashboard stands without it.
    }
  }

  Future<void> _toggleLeaderboard() async {
    setState(() {
      _lbBusy = true;
      _lbError = null;
    });
    try {
      await Api.put('/api/student/leaderboard', {'joined': !_lbJoined});
      await _loadLeaderboard();
    } catch (e) {
      if (mounted) {
        setState(() => _lbError =
            e is ApiException ? e.message : tr('تعذر الحفظ، جرب تاني'));
      }
    }
    if (mounted) setState(() => _lbBusy = false);
  }

  // ---------------------------------------------------------------------
  // Data helpers
  // ---------------------------------------------------------------------

  List<Map<String, dynamic>> get _doneExams =>
      _exams.map(mapOf).where((e) => e['result'] != null).toList();

  int _pct(Map<String, dynamic> exam) {
    final r = exam['result'];
    if (r is! Map) return 0;
    final outOf = numOf(r['outOf']) ?? 0;
    if (outOf <= 0) return 0;
    return (((numOf(r['score']) ?? 0) / outOf) * 100).round();
  }

  int get _avgScore {
    final done = _doneExams;
    if (done.isEmpty) return 0;
    final sum = done.map(_pct).fold<int>(0, (a, b) => a + b);
    return (sum / done.length).round();
  }

  int get _bestScore {
    final done = _doneExams;
    if (done.isEmpty) return 0;
    return done.map(_pct).reduce((a, b) => a > b ? a : b);
  }

  /// The courses exactly as /api/student/home reports them: done/total/pct,
  /// the next lesson and whether the certificate is open. The platform's
  /// «تقدمك في الكورسات» block reads these, not /api/student/courses.
  List<Map<String, dynamic>> get _homeCourses => _stats == null
      ? const []
      : listOf(_stats!['courses']).map(mapOf).toList();

  List<Map<String, dynamic>> get _pendingExams {
    final fromHome =
        _stats == null ? const [] : listOf(_stats!['pendingExams']);
    if (fromHome.isNotEmpty) return fromHome.map(mapOf).toList();
    return _exams.map(mapOf).where((e) {
      final result = e['result'];
      if (result != null) return false;
      final max = intOf(e['maxAttempts']) ?? 0;
      final used = intOf(e['used']) ?? 0;
      if (max > 0 && used >= max) return false;
      return true;
    }).toList();
  }

  Map<String, dynamic>? get _nextLive {
    final s = _stats;
    if (s == null) return null;
    final live = s['nextLive'];
    return live is Map ? mapOf(live) : null;
  }

  /// `liveToday` (the platform's list of today's sessions for the student's
  /// grade, nearest first) is the second source for the banner.
  Map<String, dynamic>? get _firstLiveToday {
    final l = _stats == null ? null : listOf(_stats!['liveToday']);
    if (l == null || l.isEmpty) return null;
    return mapOf(l.first);
  }

  List<Map<String, dynamic>> get _upcoming => _stats == null
      ? const []
      : listOf(_stats!['upcoming']).map(mapOf).toList();

  Map<String, dynamic>? get _nextLessonCourse {
    for (final c in _homeCourses) {
      if (c['nextLesson'] is Map) return c;
    }
    return null;
  }

  // ---------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------

  /// The banner list comes from the owner panel only; when the panel has none
  /// the dashboard shows no banner at all.
  Future<void> _readBanners() async {
    // The dashboard reads the panel's own list every time it loads, so a new
    // ad shows up on pull-to-refresh without restarting the app.
    try {
      await Api.loadSettings();
    } catch (_) {}
    // The owner's slides live in the `settings` block of /api/public/home
    // (`bannerItems`, `bannerInterval`); /api/public/banners answers empty
    // today, so it is merged last only for the keys it actually carries.
    Map<String, dynamic> homeSettings = {};
    try {
      final h = await Api.publicGet('/api/public/home');
      homeSettings = mapOf(h['settings']);
    } catch (_) {}
    final live = await Api.publicBanners();
    final st = <String, dynamic>{
      ...Api.settings,
      ...homeSettings,
      ...live,
    };
    final ads = bannerAdsFromSettings(st);
    final secs = bannerIntervalFromSettings(st);
    final strip = bannerTextsFromSettings(st);
    final supportOn = st['bannerSupportOn'] != false &&
        '${st['bannerSupportOn']}'.toLowerCase() != 'false';
    if (!mounted) return;
    setState(() {
      _ads = ads;
      _bannerSeconds = secs;
      _marquee = strip;
      _marqueeSize = (double.tryParse('${st['bannerFontSize'] ?? ''}') ?? 19);
      _marqueeBg = strOf(st['bannerBgColor']).trim();
      _marqueeInk = strOf(st['bannerTextColor']).trim();
      _marqueeBorder = strOf(st['bannerBorderColor']).trim();
      final hex = strOf(st['bannerColor']).trim();
      if (hex.startsWith('#') && hex.length >= 7) {
        final v = int.tryParse(hex.substring(1, 7), radix: 16);
        if (v != null) _marqueeColor = Color(0xFF000000 | v);
      }
      _marqueeSupportText =
          supportOn ? strOf(st['bannerSupportText']).trim() : '';
      _marqueeSupportUrl =
          supportOn ? strOf(st['bannerSupportUrl']).trim() : '';
      _marqueeHeight = bannerHeightFromSettings(st);
      _marqueeBorderW = bannerBorderWidthFromSettings(st);
      _bannerImages = bannerImagesFromSettings(st);
      _bannerCourseIds = bannerCourseIdsFromSettings(st);
      _bannerDir = bannerDirectionFromSettings(st);
      _bannerRotate = bannerMarqueeFromSettings(st);
    });
  }

  /// Everything the banner shows, in the panel's order: the owner's lines,
  /// then the pictures he added, then a card for every course he put in the
  /// banner. Nothing is invented: a course the dashboard does not have is
  /// skipped.
  List<BannerText> get _bannerItems {
    if (_bannerImages.isEmpty && _bannerCourseIds.isEmpty) return _marquee;
    final out = <BannerText>[..._marquee];
    for (final img in _bannerImages) {
      out.add(BannerText(image: img));
    }
    for (final id in _bannerCourseIds) {
      Map<String, dynamic>? found;
      for (final e in _courses) {
        final m = mapOf(e);
        if (strOf(m['id']) == id) {
          found = m;
          break;
        }
      }
      if (found == null) continue;
      final img = strOf(found['image']).trim();
      final title = strOf(found['cardTitle']).isNotEmpty
          ? strOf(found['cardTitle'])
          : strOf(found['title']);
      if (img.isEmpty && title.isEmpty) continue;
      out.add(BannerText(image: img, text: title));
    }
    return out;
  }

  /// The lesson number inside its course, taken from the course's own sections
  /// so «الدرس 3 من 5» is the platform's structure, not a guess.
  Future<void> _loadContinueMeta() async {
    final cont = mapOf(_stats?['cont']);
    final courseId = strOf(cont['courseId']);
    final lessonId = strOf(cont['lessonId']);
    if (courseId.isEmpty) return;
    try {
      final c = await Api.get('/api/student/course/$courseId');
      final flat = <Map<String, dynamic>>[];
      for (final sec in listOf(c['sections'])) {
        for (final item in listOf(mapOf(sec)['items'])) {
          flat.add(mapOf(item));
        }
      }
      final i = flat.indexWhere((it) => strOf(it['id']) == lessonId);
      // The second the player saved for this lesson.
      var pos = '';
      try {
        final prefs = await SharedPreferences.getInstance();
        final at = prefs.getDouble('masar.video.pos.$lessonId') ?? 0;
        if (at > 1) {
          final d = Duration(milliseconds: (at * 1000).round());
          pos =
              '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
        }
      } catch (_) {}
      // The course's own picture, from the public catalogue.
      var image = '';
      for (final c in _suggested) {
        if (strOf(c['id']) == courseId) {
          image = strOf(c['image']);
          break;
        }
      }
      if (image.isEmpty) {
        try {
          final pub = await Api.publicGet('/api/public/courses');
          for (final x in listOf(pub['courses'])) {
            final m = mapOf(x);
            if (strOf(m['id']) == courseId) {
              image = strOf(m['image']);
              break;
            }
          }
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _contTotal = flat.isEmpty ? null : flat.length;
        _contIndex = i < 0 ? null : i + 1;
        _contDuration = i < 0 ? '' : strOf(flat[i]['duration']).trim();
        _contPos = pos;
        _contImage = image;
      });
    } catch (_) {}
  }

  double? get _contPct {
    final cont = mapOf(_stats?['cont']);
    final id = strOf(cont['courseId']);
    if (id.isEmpty) return null;
    for (final c in _courses) {
      final m = mapOf(c);
      if (strOf(m['id']) == id) {
        final p = numOf(m['pct']);
        if (p != null) return (p / 100).clamp(0.0, 1.0);
      }
    }
    // The course is not in «كورساتي» (a demo course, for example), so the ring
    // falls back to the lesson's place in the course structure itself.
    if (_contIndex != null && (_contTotal ?? 0) > 0) {
      return (_contIndex! - 1) / _contTotal!;
    }
    return null;
  }

  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        color: Theme2.primary,
        onRefresh: _load,
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 190),
          children: [
            // The owner's own picture banners: a strip across the page that
            // changes every `bannerInterval` seconds, the way the website
            // shows them (Ali, 1 Jan). Nothing is drawn when the panel has no
            // banner.
            if (_bannerShown) ...[
              BannerCarousel(ads: _ads, seconds: _bannerSeconds),
              const SizedBox(height: 12),
            ],
            // Ali (1 Jan): the moving ad strip is the first thing on the
            // page, above everything - the panel's image banner and the live
            // banner are not above it.
            if (_bannerItems.isNotEmpty && _blockShown('banner')) ...[
              BannerMarquee(
                items: _bannerItems,
                supportText: _marqueeSupportText,
                supportUrl: _marqueeSupportUrl,
                color: _marqueeColor,
                fontSize: _marqueeSize,
                bgColor: _marqueeBg,
                textColor: _marqueeInk,
                borderColor: _marqueeBorder,
                height: _marqueeHeight,
                borderWidth: _marqueeBorderW,
                direction: _bannerDir,
                seconds: _bannerSeconds,
                rotate: _bannerRotate,
              ),
              const SizedBox(height: 12),
            ],
            // Ali (1 Jan): the notification button was only on the
            // notifications screen, so he never saw it. It is on the dashboard
            // too, as soon as the phone does not (yet) allow notifications.

            // A live session scheduled for today comes right under the strip,
            // with its own title and one button that opens it.
            _liveTodayBanner(),
            // The four new tools in Ali's order — تحدي النحو اليومي، قاعدة
            // اليوم، فيديو اليوم، أخطائي — each only when the platform sends it.
            ..._newToolsBlocks(),
            // «بحث» is the first thing on the dashboard: the same box that used
            // to sit in the drawer, one tap from كورساتي وامتحاناتي.
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GestureDetector(
                onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SearchView())),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Theme2.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Theme2.border),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search, size: 20, color: Theme2.muted),
                      const SizedBox(width: 8),
                      Text(tr('دوّر على كورس أو امتحان'),
                          style:
                              TextStyle(fontSize: 13.5, color: Theme2.muted)),
                    ],
                  ),
                ),
              ),
            ),
            if (_loading) ...[
              const SizedBox(height: 16),
              const LoadingBox(),
            ] else if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: MessageView(
                  title: tr('مش قادر أحمّل بياناتك'),
                  detail: _error,
                  actionTitle: tr('جرب تاني'),
                  onAction: _load,
                ),
              )
            else ...[
              const SizedBox(height: 14),
              // The blocks, their order and their wording come from the
              // platform (app.homeBlocks).
              ..._orderedBlocks(),
            ],
          ],
        ),
      ),
    );
  }

  /// app.homeBlocks: the dashboard's own blocks — their wording, their order
  /// and whether they show. A key the platform does not send keeps the block
  /// exactly as the app ships it.
  Map<String, dynamic>? _blockDef(String key) {
    for (final b in Api.appHomeBlocks) {
      if (strOf(b['key']).trim() == key) return b;
    }
    return null;
  }

  bool _blockShown(String key) => boolOf(_blockDef(key)?['show']) != false;

  String _blockLabel(String key, String fallback) {
    final v = strOf(_blockDef(key)?['label']).trim();
    return v.isEmpty ? fallback : v;
  }

  int _blockOrder(String key, int fallback) =>
      intOf(_blockDef(key)?['order']) ?? fallback;

  /// The body blocks in the platform's order, with «تقدمك في الكورسات»،
  /// «التقويم» و«أرقامك» pinned where they always sit (the platform does not
  /// control those three).
  List<Widget> _orderedBlocks() {
    final blocks = <String, Widget>{
      'today': _tasksBlock(),
      'exams': _examsBlock(),
      'continue': _continueBlock(),
      'achievement': _achievementBlock(),
      'nextLive': _nextLiveBlock(),
      'badges': _badgesBlock(),
      'leaderboard': _leaderboardBlock(),
      'suggested': _suggestedBlock(),
    };
    final keys = blocks.keys.where(_blockShown).toList()
      ..sort((a, b) => _blockOrder(a, blocks.keys.toList().indexOf(a))
          .compareTo(_blockOrder(b, blocks.keys.toList().indexOf(b))));
    final out = <Widget>[];
    for (final k in keys) {
      out.add(blocks[k]!);
      if (k == 'nextLive') {
        out.add(const SizedBox(height: 14));
        out.add(_progressBlock());
        out.add(const SizedBox(height: 14));
        out.add(_calendarBlock());
      }
      if (k == 'leaderboard') {
        out.add(const SizedBox(height: 14));
        out.add(_statsGrid());
      }
      out.add(const SizedBox(height: 14));
    }
    return out;
  }

  /// «عرض الكل» under a desktop section: the way to the whole list, the same
  /// word the website uses (Ali, 1 Jan).
  Widget _seeAll(String label, VoidCallback onTap) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 14, top: 2),
          child: TextButton(
            onPressed: onTap,
            child: Text(label,
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Theme2.primary)),
          ),
        ),
      );

  Widget _blockTitle(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(title,
            textAlign: TextAlign.right,
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w800, color: Theme2.navy)),
      );

  Widget _emptyLine(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(text, style: TextStyle(fontSize: 13, color: Theme2.muted)),
      );

  /// «مفيش» never ends the road: a small icon, the line and one button that
  /// takes the student to the next sensible step.
  Widget _emptyBox(IconData glyph, String text,
      {String? action, VoidCallback? onAction}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(glyph, size: 22, color: Theme2.muted),
          const SizedBox(width: 10),
          Expanded(
            child:
                Text(text, style: TextStyle(fontSize: 13, color: Theme2.muted)),
          ),
          if (action != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(action,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Theme2.primary)),
            ),
        ],
      ),
    );
  }

  Widget _smallButton(String label, VoidCallback onTap, {bool filled = true}) {
    return SizedBox(
      height: 38,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: filled ? Theme2.primary : Colors.white,
          foregroundColor: filled ? Colors.white : Theme2.primary,
          elevation: 0,
          side: filled ? null : BorderSide(color: Theme2.primary, width: 1.4),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // 1 — hero + four chips
  // ---------------------------------------------------------------------

  Widget _hero() {
    final d = _stats;
    // Ali (31 Dec): «أهلاً <الاسم الأول>», no «صباح الخير».
    final name = Session.i.firstName;
    final day = DateTime.now().millisecondsSinceEpoch ~/ 86400000;
    final line = _lines[day % _lines.length];
    final streak = intOf(d?['streak']) ?? 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFE02B54), Color(0xFF5B1240)],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      // Desktop: a strip across the page, greeting on one side and the four
      // chips on the other, the way the website's dashboard draws it — not a
      // phone-shaped square (Ali, 1 Jan).
      child: kIsDesktop
          ? Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_blockShown('greeting'))
                        Text(tr(name.isEmpty ? 'أهلاً 👋' : 'أهلاً $name 👋'),
                            style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: Colors.white)),
                      const SizedBox(height: 6),
                      Text(line,
                          style: const TextStyle(
                              fontSize: 15, color: Color(0xEBFFFFFF))),
                    ],
                  ),
                ),
                if (d != null)
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _pill('⭐', tr('${intOf(d['points']) ?? 0} نقطة')),
                      _pill('🔥',
                          tr('$streak ${streak == 1 ? 'يوم' : 'أيام'} متواصلة')),
                      _pill('📖', tr('${intOf(d['lessonsDone']) ?? 0} درس')),
                      _pill('🎓', tr('شهاداتي'), onTap: () {
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const CertificatesView()));
                      }),
                    ],
                  ),
              ],
            )
          : Column(
              children: [
                if (_blockShown('greeting'))
                  Text(tr(name.isEmpty ? 'أهلاً 👋' : 'أهلاً $name 👋'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Colors.white)),
                const SizedBox(height: 8),
                Text(line,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 15, color: Color(0xEBFFFFFF))),
                if (d != null) ...[
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _pill('⭐', tr('${intOf(d['points']) ?? 0} نقطة')),
                      _pill('🔥',
                          tr('$streak ${streak == 1 ? 'يوم' : 'أيام'} متواصلة')),
                      _pill('📖', tr('${intOf(d['lessonsDone']) ?? 0} درس')),
                      _pill('🎓', tr('شهاداتي'), onTap: () {
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const CertificatesView()));
                      }),
                    ],
                  ),
                ],
              ],
            ),
    );
  }

  Widget _pill(String emoji, String text, {VoidCallback? onTap}) {
    final box = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 8),
          Text(text,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white)),
        ],
      ),
    );
    if (onTap == null) return box;
    return GestureDetector(
        onTap: onTap, behavior: HitTestBehavior.opaque, child: box);
  }

  // ---------------------------------------------------------------------
  // 2 — مهامك النهارده
  // ---------------------------------------------------------------------

  Widget _tasksBlock() {
    final exams = _pendingExams;
    final live = _nextLive;
    final lessonCourse = _nextLessonCourse;
    final rows = <Widget>[];
    // Ali (31 Dec): the card itself is a button too. Tapping anywhere that is
    // not a row opens the first thing inside it.
    VoidCallback? cardTap;
    for (final e in exams) {
      final open = () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ExamRouteView(
              examId: strOf(e['id']),
              kind: strOf(e['kind']).isEmpty ? 'electronic' : strOf(e['kind']),
              title: strOf(e['title']),
            ),
          ));
      cardTap ??= open;
      rows.add(_taskRow(strOf(e['title']), tr('ابدأ الامتحان'), open));
    }
    if (live != null) {
      final open = () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const LiveListView()));
      cardTap ??= open;
      rows.add(_taskRow(strOf(live['title']), tr('فتح الجلسة'), open));
    }
    if (lessonCourse != null) {
      final next = mapOf(lessonCourse['nextLesson']);
      final open = () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => CourseDetailView(
              courseId: strOf(lessonCourse['id']),
              title: strOf(lessonCourse['title']),
            ),
          ));
      cardTap ??= open;
      rows.add(_taskRow(strOf(next['title']), tr('افتح الدرس الجاي'), open));
    }
    return CardBox(
      onTap: cardTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _blockTitle(_blockLabel('today', tr('مواعيدك النهاردة'))),
          if (rows.isEmpty)
            _emptyLine(tr('كل مهامك مكتملة حالياً'))
          else
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Divider(height: 20, color: Theme2.border),
              rows[i],
            ],
        ],
      ),
    );
  }

  /// One task row: the icon in a soft square, the task and its detail, then a
  /// chevron. Tapping anywhere on the row opens it.
  Widget _taskRow(String title, String button, VoidCallback onTap,
      {IconData glyph = Icons.assignment_outlined, String? detail}) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Theme2.softBrand,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(glyph, size: 19, color: Theme2.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Theme2.navy)),
                if (detail != null && detail.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(detail,
                      style: TextStyle(fontSize: 12, color: Theme2.muted)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_left, size: 20, color: Theme2.muted),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------
  // 3 — امتحاناتك ودرجاتك
  // ---------------------------------------------------------------------

  Widget _examsBlock() {
    final es = _stats?['examStats'];
    final stats = es is Map ? mapOf(es) : <String, dynamic>{};
    final latest = stats['latest'] is Map ? mapOf(stats['latest']) : null;
    final average = numOf(stats['average']);
    // Ali (31 Dec): the card opens «امتحاناتي», the same as «كل الامتحانات».
    return CardBox(
      onTap: () => goBottomTab(2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _blockTitle(_blockLabel('exams', tr('امتحاناتك ودرجاتك'))),
          if (latest == null)
            _emptyBox(Icons.assignment_outlined, tr('لسه مفيش امتحانات متصححة'),
                action: tr('تصفح الكورسات'), onAction: () => goBottomTab(1))
          else ...[
            Text(tr('آخر نتيجة: ${strOf(latest['title'])}'),
                style: TextStyle(fontSize: 13.5, color: Theme2.text)),
            const SizedBox(height: 4),
            Text(
                '${Fmt.number(numOf(latest['score']))} / ${Fmt.number(numOf(latest['outOf']))}',
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    color: Theme2.navy)),
            const SizedBox(height: 2),
            Text(
                tr('متوسط درجاتك: ${average == null ? 0 : Fmt.number(average)}%'),
                style: TextStyle(fontSize: 13.5, color: Theme2.text)),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: _smallButton(tr('كل الامتحانات'), () => goBottomTab(2)),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------
  // 4 — كمّل من حيث وقفت
  // ---------------------------------------------------------------------

  /// «كمّل درسك» — the rose card from the mock-up: the play button, the lesson
  /// and its place in the course, and the progress ring.
  Widget _continueBlock() {
    final c = _stats == null ? null : mapOf(_stats!['cont']);
    if (c == null || strOf(c['lessonId']).isEmpty) {
      return CardBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _blockTitle(_blockLabel('continue', tr('كمّل من حيث وقفت'))),
            _emptyLine(tr(
                'لسه مابدأتش أي درس. ابدأ أول درس وهتلاقي هنا كمّل من حيث وقفت.')),
            Align(
              alignment: Alignment.centerRight,
              child: _smallButton(tr('ابدأ دلوقتي'), () => goBottomTab(1)),
            ),
          ],
        ),
      );
    }
    final pct = _contPct;
    final meta = <String>[
      if (_contIndex != null && _contTotal != null)
        tr('الدرس $_contIndex من $_contTotal'),
      if (_contPos.isNotEmpty) tr('وقفت عند $_contPos'),
    ].join(' · ');
    final title = strOf(c['courseTitle']).isEmpty
        ? strOf(c['title'])
        : strOf(c['courseTitle']);
    return CardBox(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => LessonView(
          lessonId: strOf(c['lessonId']),
          courseId: strOf(c['courseId']),
          title: strOf(c['title']),
        ),
      )),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The course's own picture, the same one the catalogue shows.
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 86,
              height: 86,
              child: _contImage.isEmpty
                  ? Container(
                      decoration: BoxDecoration(gradient: Theme2.heroGradient),
                      child: const Icon(Icons.play_circle_fill,
                          color: Colors.white, size: 34),
                    )
                  : SignedImage(path: _contImage, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('كمّل من حيث وقفت'),
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Theme2.muted)),
                const SizedBox(height: 3),
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800)),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: Theme2.muted)),
                ],
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                      value: pct ?? 0,
                      minHeight: 6,
                      backgroundColor: Theme2.bg,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(Theme2.primary)),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () =>
                        Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => LessonView(
                        lessonId: strOf(c['lessonId']),
                        courseId: strOf(c['courseId']),
                        title: strOf(c['title']),
                      ),
                    )),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme2.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(tr('كمّل الدرس'),
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The level line the reference shows. It appears only when the platform
  /// actually sends a level: `level`, `levelName` and `pointsToNext` on
  /// /api/student/home (or inside a `level` object). Nothing is invented, so
  /// with today's payload the row stays hidden.
  Map<String, dynamic>? get _levelInfo {
    final d = _stats;
    if (d == null) return null;
    final raw = d['level'];
    final nested = raw is Map ? mapOf(raw) : null;
    final n = intOf(nested != null ? (nested['n'] ?? nested['number']) : raw);
    final name = strOf(nested != null ? nested['name'] : d['levelName']).trim();
    final toNext = intOf(nested != null
        ? (nested['pointsToNext'] ?? nested['toNext'])
        : d['pointsToNext']);
    if (n == null || toNext == null) return null;
    return {'n': n, 'name': name, 'toNext': toNext};
  }

  /// «إنجازك»: the flame, the medal and the badges — every number straight from
  /// /api/student/home. No level line, because the platform has no level yet.
  Widget _achievementBlock() {
    final d = _stats;
    if (d == null) return const SizedBox.shrink();
    final points = intOf(d['points']) ?? 0;
    final streak = intOf(d['streak']) ?? 0;
    final badges = listOf(d['badges']);
    final earned =
        badges.where((b) => boolOf(mapOf(b)['earned']) == true).length;
    final total = badges.length;
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                  child: _blockTitle(_blockLabel('achievement', tr('إنجازك')))),
              TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const CertificatesView())),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(tr('شهاداتي'),
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Theme2.primary)),
              ),
            ],
          ),
          if (_levelInfo != null) ...[
            Text(tr('فاضل ${_levelInfo!['toNext']} نقطة للمستوى التالي'),
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Theme2.navy)),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: 0,
                minHeight: 6,
                backgroundColor: Theme2.border,
                valueColor: AlwaysStoppedAnimation<Color>(Theme2.accent),
              ),
            ),
            const SizedBox(height: 4),
            Text(
                tr('المستوى ${_levelInfo!['n']}${strOf(_levelInfo!['name']).isEmpty ? '' : ' · ${_levelInfo!['name']}'}'),
                style: TextStyle(fontSize: 11.5, color: Theme2.muted)),
            const SizedBox(height: 10),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  child: _achStat(
                      Icons.emoji_events_outlined, '$points', tr('نقطة'))),
              _achDivider(),
              Expanded(
                  child: _achStat(
                      Icons.local_fire_department_outlined,
                      '$streak',
                      streak == 1 ? tr('يوم متواصل') : tr('أيام متواصلة'))),
              _achDivider(),
              Expanded(
                child: Column(
                  children: [
                    Text(tr('$earned من $total'),
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Theme2.navy)),
                    const SizedBox(height: 2),
                    Text(tr('ميدالياتك'),
                        style: TextStyle(fontSize: 11.5, color: Theme2.muted)),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: total == 0 ? 0 : earned / total,
                        minHeight: 6,
                        backgroundColor: Theme2.border,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(Theme2.accent),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _achStat(IconData glyph, String value, String label) {
    return Column(
      children: [
        Icon(glyph, size: 22, color: Theme2.accent),
        const SizedBox(height: 2),
        Text(value,
            style: TextStyle(
                fontSize: 20, fontWeight: FontWeight.w800, color: Theme2.navy)),
        const SizedBox(height: 2),
        Text(label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: Theme2.muted)),
      ],
    );
  }

  Widget _achDivider() => Container(
        width: 1,
        height: 54,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        color: Theme2.border,
      );

  // ---------------------------------------------------------------------
  // 5 — الجلسة القادمة + العد التنازلي
  // ---------------------------------------------------------------------

  String _countdown(DateTime at) {
    final sec = at.difference(DateTime.now()).inSeconds;
    if (sec <= 0) return tr('الجلسة بدأت');
    final days = sec ~/ 86400;
    final hours = (sec % 86400) ~/ 3600;
    final minutes = (sec % 3600) ~/ 60;
    return tr(
        'باقي ${days > 0 ? '$days يوم و ' : ''}$hours ساعة و $minutes دقيقة');
  }

  /// The green banner for a session that is today. Everything it says comes
  /// from the platform's own `/api/student/home` (`nextLive`): the title and
  /// the time. The grade is the server's business — it sends a student only
  /// the sessions of his own grade.
  Future<void> _loadGrammar() async {
    try {
      final g = await Api.get('/api/student/grammar/today');
      if (!mounted) return;
      setState(() => _grammar = g);
    } catch (_) {
      // The card simply stays away when the platform does not answer.
    }
  }

  Future<void> _loadDayBlocks() async {
    try {
      final r = await Api.get('/api/student/day-blocks');
      if (!mounted) return;
      setState(() => _dayBlocks = r);
    } catch (_) {
      // The rows fall back to the grammar endpoint alone.
    }
  }

  /// The four daily tools in Ali's order — تحدي النحو اليومي، بطاقة اليوم،
  /// فيديو اليوم، أخطائي — as small stacked rows inside one compact card, each
  /// opening its own screen. A block the platform answers with `null` does not
  /// appear at all.
  List<Widget> _newToolsBlocks() {
    final b = _dayBlocks;
    final rows = <Widget>[];
    final hasGrammar = b == null
        ? (_grammar != null && boolOf(_grammar!['empty']) != true)
        : b['grammar'] != null;
    if (hasGrammar) {
      rows.add(_toolRow(
          Icon(Icons.spellcheck, size: 18, color: Theme2.primary),
          tr('تحدي النحو اليومي'),
          () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const GrammarView()))));
    }
    if (b?['rule'] != null) {
      rows.add(_toolRow(
          _dayCardIcon(),
          tr('بطاقة اليوم'),
          () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const RuleOfDayView()))));
    }
    if (b?['video'] != null) {
      rows.add(_toolRow(
          Icon(Icons.ondemand_video_outlined, size: 18, color: Theme2.primary),
          tr('فيديو اليوم'),
          () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const VideoOfDayView()))));
    }
    if (b?['mistakes'] != null) {
      final count = intOf(mapOf(b!['mistakes'])['count']) ?? 0;
      rows.add(_toolRow(
          Icon(Icons.error_outline, size: 18, color: Theme2.primary),
          tr('أخطائي'),
          () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const MistakesView())),
          badge: count > 0 ? '$count' : null));
    }
    if (rows.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: CardBox(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          child: Column(mainAxisSize: MainAxisSize.min, children: rows),
        ),
      ),
    ];
  }

  /// «بطاقة اليوم»'s own mark (Ali, 1 Jan): a card with two lines inside it,
  /// drawn at the same 18px box and weight as the other rows' icons.
  Widget _dayCardIcon() => SizedBox(
        width: 18,
        height: 18,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: Theme2.primary, width: 1.6),
            borderRadius: BorderRadius.circular(3.5),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4.5),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(height: 1.6, color: Theme2.primary),
              Container(height: 1.6, color: Theme2.primary),
            ],
          ),
        ),
      );

  /// One compact tool row: a small icon, the tool's own name, and a chevron.
  Widget _toolRow(Widget icon, String label, VoidCallback onTap,
          {String? badge}) =>
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              icon,
              const SizedBox(width: 10),
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Theme2.navy)),
              ),
              if (badge != null) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDE2E7),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(badge,
                      style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFB0203F))),
                ),
                const SizedBox(width: 6),
              ],
              Icon(Icons.chevron_left, size: 16, color: Theme2.muted),
            ],
          ),
        ),
      );

  /// «7:00 م» — the same 12-hour wording the rest of the app uses, without the
  /// weekday and the date.
  String _clockLabel(String raw) {
    final d = Fmt.date(raw);
    if (d == null) return '';
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${d.hour < 12 ? tr('ص') : tr('م')}';
  }

  Widget _liveTodayBanner() {
    final live = _nextLive ?? _firstLiveToday;
    if (live == null) return const SizedBox.shrink();
    // The platform sends both `at` and `startsAt`; either one is the start.
    final rawAt = strOf(live['startsAt']).isNotEmpty
        ? strOf(live['startsAt'])
        : strOf(live['at']);
    final at = Fmt.date(rawAt);
    final now = DateTime.now();
    if (at == null ||
        at.year != now.year ||
        at.month != now.month ||
        at.day != now.day) {
      return const SizedBox.shrink();
    }
    final id = strOf(live['id']);
    final title = strOf(live['title']);
    final busy = _joiningLive != null && _joiningLive == id;
    // `hasLink: false` means the platform has no meeting link yet, so the
    // button waits instead of opening nothing.
    final hasLink = boolOf(live['hasLink']) != false;
    return Padding(
      key: const ValueKey('liveBanner'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FDF4),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFBBF7D0)),
        ),
        child: Row(
          children: [
            // The green mark Ali asked for.
            Container(
              width: 9,
              height: 9,
              decoration: const BoxDecoration(
                  color: Color(0xFF16A34A), shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF14532D))),
                      ),
                      if (_clockLabel(rawAt).isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Text(
                            [
                              _clockLabel(rawAt),
                              if ((intOf(live['duration']) ?? 0) > 0)
                                '${intOf(live['duration'])} ${tr('دقيقة')}',
                            ].join(' · '),
                            maxLines: 1,
                            style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF15803D))),
                      ],
                    ],
                  ),
                  if (!hasLink)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(tr('لم يتم إضافة رابط الاجتماع بعد'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFF15803D))),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: id.isEmpty || !hasLink || _joiningLive != null
                  ? null
                  : () => _joinLive(id),
              icon: busy
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.video_camera_front_outlined, size: 16),
              label: Text(tr('دخول الجلسة'),
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w800)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFF86EFAC),
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The same join call the live list makes: the platform answers with the
  /// session's own link, and the app opens it.
  Future<void> _joinLive(String id) async {
    if (_joiningLive != null) return;
    setState(() => _joiningLive = id);
    try {
      final r = await Api.post('/api/student/live/$id/join');
      final meeting = strOf(r['meetingUrl']);
      if (meeting.isNotEmpty) {
        await openUrl(meeting);
      } else if (boolOf(r['pending']) == true) {
        _toast(tr('الجلسة محتاجة اشتراك — اسأل عن الاشتراك.'));
      } else {
        _toast(tr('لم يتم إضافة رابط الاجتماع بعد'));
      }
    } on ApiException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast(tr('تعذر فتح الجلسة'));
    } finally {
      if (mounted) setState(() => _joiningLive = null);
    }
  }

  void _toast(String message) {
    Push.messengerKey.currentState
        ?.showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _nextLiveBlock() {
    final live = _nextLive;
    final at = live == null ? null : Fmt.date(strOf(live['at']));
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _blockTitle(_blockLabel('nextLive', tr('الجلسة القادمة'))),
          if (live == null) ...[
            _emptyBox(Icons.videocam_outlined,
                tr('مفيش جلسات جاية دلوقتي، خد راحتك.'),
                action: tr('شوف الجلسات المتاحة'),
                onAction: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const LiveListView()))),
            Align(
              alignment: Alignment.centerRight,
              child: _smallButton(
                  tr('شوف الجلسات المتاحة'),
                  () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LiveListView()))),
            ),
          ] else ...[
            Text(strOf(live['title']),
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Theme2.navy)),
            const SizedBox(height: 4),
            Text('🕒 ${Fmt.dayTime(strOf(live['at']))}',
                style: TextStyle(fontSize: 13.5, color: Theme2.muted)),
            const SizedBox(height: 8),
            if (at != null)
              Text(_countdown(at),
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Theme2.primary)),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: _smallButton(
                  tr('تفاصيل الجلسة'),
                  () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LiveListView()))),
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------
  // 6 — تقدمك في الكورسات
  // ---------------------------------------------------------------------

  Widget _progressBlock() {
    final courses = _homeCourses;
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _blockTitle(tr('تقدمك في الكورسات')),
          if (courses.isEmpty)
            _emptyLine(kIsIOS
                ? tr('لسه مفيش كورسات على حسابك.')
                : tr('لسه مفيش كورسات. اشترك في أول كورس وابدأ رحلتك!'))
          else
            for (var i = 0; i < courses.length; i++) ...[
              if (i > 0) Divider(height: 22, color: Theme2.border),
              _courseProgress(courses[i]),
            ],
        ],
      ),
    );
  }

  /// The light course row from the reference: the book in a soft square, the
  /// name and its lesson count, a thin bar and the percentage.
  Widget _courseProgress(Map<String, dynamic> c) {
    final pct = intOf(c['pct']) ?? 0;
    final done = intOf(c['done']) ?? 0;
    final total = intOf(c['total']) ?? 0;
    final complete = total > 0 && done >= total;
    final next = c['nextLesson'] is Map ? mapOf(c['nextLesson']) : null;
    final hasCert = boolOf(c['certificate']) == true;
    var line = tr('$done من $total درس');
    if (complete) {
      line += tr(' • مكتمل');
    } else if (next != null) {
      line += tr(' • الدرس الجاي: ${strOf(next['title'])}');
    }
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => CourseDetailView(
          courseId: strOf(c['id']),
          title: strOf(c['title']),
        ),
      )),
      behavior: HitTestBehavior.opaque,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Theme2.softWarn,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.menu_book, size: 21, color: Theme2.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(strOf(c['title']),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: Theme2.navy)),
                    ),
                    const SizedBox(width: 8),
                    Text('$pct%',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Theme2.primary)),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: (pct / 100).clamp(0.0, 1.0),
                    minHeight: 4,
                    backgroundColor: Theme2.border,
                    valueColor: AlwaysStoppedAnimation(Theme2.primary),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(line,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: Theme2.muted)),
                    ),
                    if (complete && hasCert)
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const CertificatesView())),
                        child: Text(tr('عرض الشهادة'),
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Theme2.primary)),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _calendarBlock() {
    final now = DateTime.now();
    final year = now.year;
    final month = now.month;
    final firstWeekday = DateTime(year, month, 1).weekday; // 1 = Monday
    final daysInMonth = DateTime(year, month + 1, 0).day;
    // The platform's week starts on Sunday: أحد، اثنين … سبت.
    final headers = [
      tr('ح'),
      tr('ن'),
      tr('ث'),
      tr('ر'),
      tr('خ'),
      tr('ج'),
      tr('س')
    ];
    final offset = firstWeekday % 7; // Sunday -> 0
    final events = _upcoming.where((e) {
      final d = Fmt.date(strOf(e['at']));
      return d != null && d.year == year && d.month == month;
    }).toList();
    final cells = <Widget>[];
    for (var i = 0; i < offset; i++) {
      cells.add(const SizedBox());
    }
    for (var day = 1; day <= daysInMonth; day++) {
      final dayEvents = events.where((e) {
        final d = Fmt.date(strOf(e['at']));
        return d != null && d.day == day;
      }).toList();
      final isToday = day == now.day;
      cells.add(Container(
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isToday ? Theme2.tint : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: isToday ? Border.all(color: Theme2.softBrand) : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('$day',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                    color: isToday ? Theme2.primary : Theme2.text)),
            if (dayEvents.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final e in dayEvents.take(2))
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: strOf(e['type']) == 'live'
                              ? Theme2.primary
                              : Theme2.accent,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ));
    }
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _blockTitle('📅 ${_months[month - 1]} $year'),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
            childAspectRatio: 0.95,
            children: [
              for (final h in headers)
                Center(
                  child: Text(h,
                      style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Theme2.muted)),
                ),
              ...cells,
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _legendDot(Theme2.primary, tr('جلسة')),
              const SizedBox(width: 14),
              _legendDot(Theme2.accent, tr('امتحان')),
            ],
          ),
          const SizedBox(height: 10),
          if (events.isEmpty)
            _emptyBox(Icons.event_busy_outlined, tr('مفيش مواعيد جاية'),
                action: tr('تصفح الكورسات'), onAction: () => goBottomTab(1))
          else
            for (final e in events.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Text(strOf(e['type']) == 'live' ? '🎥' : '📝',
                        style: const TextStyle(fontSize: 15)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(strOf(e['title']),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: Theme2.navy)),
                          Text(Fmt.dayTime(strOf(e['at'])),
                              style: TextStyle(
                                  fontSize: 11.5, color: Theme2.muted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 11.5, color: Theme2.muted)),
      ],
    );
  }

  // ---------------------------------------------------------------------
  // 8 — شاراتك وإنجازاتك
  // ---------------------------------------------------------------------

  Widget _badgesBlock() {
    final badges =
        _stats == null ? const <dynamic>[] : listOf(_stats!['badges']);
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _blockTitle(_blockLabel('badges', tr('شاراتك وإنجازاتك'))),
          if (badges.isEmpty)
            _emptyLine(tr('لسه مفيش شارات'))
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final b in badges) _badgeCard(mapOf(b)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _badgeCard(Map<String, dynamic> b) {
    final earned = boolOf(b['earned']) == true;
    return Container(
      width: 104,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: earned ? Theme2.tint : Theme2.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: earned ? Theme2.softBrand : Theme2.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(earned ? strOf(b['icon']) : '🔒',
              style: const TextStyle(fontSize: 18)),
          const SizedBox(height: 4),
          Text(strOf(b['title']),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: earned ? Theme2.navy : Theme2.muted)),
          const SizedBox(height: 2),
          Text(strOf(b['desc']),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 9.5, color: Theme2.muted)),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------
  // 9 — لوحة المتصدرين
  // ---------------------------------------------------------------------

  Widget _leaderboardBlock() {
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _blockTitle(_blockLabel('leaderboard', tr('لوحة المتصدرين'))),
          Text(tr('المشاركة اختيارية. عند الانضمام يظهر اسمك الأول وصورتك ونقاطك للطلاب المشاركين.'),
              style:
                  TextStyle(fontSize: 12.5, color: Theme2.muted, height: 1.6)),
          const SizedBox(height: 10),
          if (_lbError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_lbError!,
                  style: TextStyle(fontSize: 12, color: Theme2.danger)),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: _lbBusy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : _smallButton(
                    _lbJoined
                        ? tr('إخفاء اسمي من اللوحة')
                        : tr('انضم للوحة المتصدرين'),
                    _toggleLeaderboard,
                    filled: !_lbJoined),
          ),
          const SizedBox(height: 10),
          if (!_lbJoined)
            _emptyLine(tr('انضم لعرض ترتيب المشاركين'))
          else if (_lbRows.isEmpty)
            _emptyLine(tr('لا يوجد مشاركون بعد'))
          else
            // Ali (1 Jan): one horizontal strip that keeps moving, each student
            // a photo with his name under it; a touch stops it and lets the
            // student drag it himself.
            LeaderStrip(rows: _lbRows.map(mapOf).toList()),
        ],
      ),
    );
  }

  /// The dashboard's notification card: the same words as the notifications
  /// screen, one tap to ask the phone, and «لاحقاً» to close it. Nothing here
  /// blocks the app: notifications are optional (Apple 4.5.4 / 5.1.2).
  Widget _notifyCard() {
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.notifications_active_outlined,
                  size: 20, color: Theme2.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(tr('فعّل الإشعارات ليصلك كل جديد'),
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Theme2.text)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
              Push.permissionKnown
                  ? tr(
                      'الإشعارات مقفولة في الموبايل. تقدر تفتحها من هنا في أي وقت.')
                  : tr(
                      'عشان يوصلك إشعار أول ما ينزل درس جديد أو نتيجة امتحان.'),
              style: TextStyle(fontSize: 12, height: 1.7, color: Theme2.muted)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: PrimaryButton(tr('فعّل الإشعارات ليصلك كل جديد'),
                      onTap: () async {
                    final ok = await Push.askPermission();
                    await _setNotifFlag('asked');
                    if (!mounted) return;
                    setState(() {});
                    if (ok) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(tr('الإشعارات اتفعّلت'))));
                    }
                  }),
                ),
              ),
              const SizedBox(width: 10),
              TextButton(
                onPressed: () async {
                  setState(() => _notifLater = true);
                  await _setNotifFlag('dismissed');
                },
                child: Text(tr('لاحقاً'),
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Theme2.muted)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _leaderRow(int rank, Map<String, dynamic> r) {
    final photo = strOf(r['photo']);
    final mine = boolOf(r['mine']) == true;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Text('$rank',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Theme2.navy)),
          ),
          const SizedBox(width: 6),
          photo.isEmpty
              ? const Text('👤', style: TextStyle(fontSize: 16))
              : RemoteImage(Api.abs(photo), height: 30, width: 30, corner: 15),
          const SizedBox(width: 10),
          Expanded(
            child: Text(tr('${strOf(r['firstName'])}${mine ? ' (أنت)' : ''}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: mine ? FontWeight.w800 : FontWeight.w600,
                    color: Theme2.text)),
          ),
          Text(tr('${intOf(r['points']) ?? 0} نقطة'),
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Theme2.primary)),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------
  // 10 — the platform's four stat cards, at the end of the page
  // ---------------------------------------------------------------------

  /// «كورسات مقترحة» at the end of the dashboard. Ali (25 Dec): it opened
  /// empty, so it now lists real courses from the platform — the student's own
  /// stage first, never the ones he is already in.
  Widget _suggestedBlock() {
    // Ali (1 Jan): «مقترح لك» is gone. Two named sections take its place, in
    // this order: the suggested courses, then the suggested books — the books
    // drawn with the very card «كتب والملازم» uses, opening the book page.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_suggested.isNotEmpty) ...[
          _blockTitle(tr('الكورسات المقترحة')),
          // Desktop: the same card grid the rest of the app uses, three across
          // on a wide window, instead of one card stretched to the full page
          // width with empty space either side (Ali, 1 Jan). The phone keeps
          // the single column it has.
          if (kIsDesktop)
            cardColumns([
              for (final c in _suggested)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: MasarCourseCard(
                    course: c,
                    onDetails: () => openCourse(context, c),
                    onPrimary: () => openCourse(context, c),
                  ),
                ),
            ])
          else
            for (final c in _suggested)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                // The platform's own card shape, the same one «كورساتي» and the
                // catalogue draw.
                child: MasarCourseCard(
                  course: c,
                  // A free course opens its content at once.
                  onDetails: () => openCourse(context, c),
                  onPrimary: () => openCourse(context, c),
                ),
              ),
          if (kIsDesktop) _seeAll(tr('عرض الكل'), () => goBottomTab(1)),
        ],
        if (_suggestedBooks.isNotEmpty) ...[
          _blockTitle(tr('الكتب المقترحة')),
          if (kIsDesktop)
            cardColumns(
              runGap: 0,
              [
                for (final b in _suggestedBooks)
                  BookCard(
                    product: b,
                    onTap: () => _openBook(b),
                    onDetails: () => _openBook(b),
                  ),
              ],
            )
          else
            for (final b in _suggestedBooks)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: BookCard(
                  product: b,
                  onTap: () => _openBook(b),
                  onDetails: () => _openBook(b),
                ),
              ),
          if (kIsDesktop)
            _seeAll(
                tr('عرض الكل'),
                () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BooksView()))),
        ],
      ],
    );
  }

  void _openBook(Map<String, dynamic> b) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => BookDetailView(product: b)));
  }

  Widget _statsGrid() {
    final cards = [
      _statCard(Icons.menu_book, const Color(0xFFE02B54), '${_courses.length}',
          tr('الكورسات النشطة')),
      _statCard(Icons.check_circle, Theme2.ok, '${_doneExams.length}',
          tr('الاختبارات المكتملة')),
      _statCard(Icons.show_chart, const Color(0xFF2563EB), '$_avgScore%',
          tr('متوسط الدرجات')),
      _statCard(
          Icons.emoji_events, Theme2.accent, '$_bestScore%', tr('أفضل نتيجة')),
    ];
    return Column(
      children: [
        Row(children: [
          Expanded(child: cards[0]),
          const SizedBox(width: 10),
          Expanded(child: cards[1]),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: cards[2]),
          const SizedBox(width: 10),
          Expanded(child: cards[3]),
        ]),
      ],
    );
  }

  Widget _statCard(IconData icon, Color color, String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Theme2.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
              color: Color(0x14000000), blurRadius: 18, offset: Offset(0, 6)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: Colors.white),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: Theme2.navy)),
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: Theme2.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// «لوحة المتصدرين» as a moving strip: the students sit side by side in one
/// row, the row slides on its own and never stops, and a finger on it pauses
/// the slide so it can be dragged by hand (Ali, 1 Jan).
class LeaderStrip extends StatefulWidget {
  const LeaderStrip({super.key, required this.rows});
  final List<Map<String, dynamic>> rows;

  @override
  State<LeaderStrip> createState() => _LeaderStripState();
}

class _LeaderStripState extends State<LeaderStrip>
    with SingleTickerProviderStateMixin {
  final ScrollController _c = ScrollController();
  Ticker? _ticker;
  Timer? _resume;
  bool _held = false;
  Duration _last = Duration.zero;

  /// One student's slot: the 64 box plus the 14 gap between two of them. The
  /// list is drawn twice, so a turn is exactly this many pixels per student.
  static const double _slot = 78;

  @override
  void initState() {
    super.initState();
    // Ali (1 Jan): «بيهتز يمين وشمال ومش بيتحرك». The old loop moved the strip
    // with a 40ms Timer calling jumpTo(offset + 1.1) and wrapped at the very
    // end of the doubled list, so the offset never matched a frame (visible
    // shake) and the wrap ran backwards through the whole list (the sideways
    // jolt). Now the movement is frame-synced and wraps after one copy.
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _resume?.cancel();
    _c.dispose();
    super.dispose();
  }

  /// 45 pixels a second, one frame at a time, so the movement is even.
  void _tick(Duration now) {
    final dt =
        _last == Duration.zero ? 0.0 : (now - _last).inMicroseconds / 1000.0;
    _last = now;
    if (!mounted || _held || !_c.hasClients || dt <= 0) return;
    final copy = widget.rows.length * _slot;
    if (copy <= 0) return;
    var next = _c.offset + dt * 0.045;
    if (next >= copy) next -= copy;
    if (next < 0) next = 0;
    _c.jumpTo(next);
  }

  void _pause() {
    _resume?.cancel();
    if (!_held) setState(() => _held = true);
  }

  void _resumeAfterTouch() {
    _resume?.cancel();
    _resume = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _held = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Twice the list, so the wrap from the end back to the start is not a jump
    // through empty space.
    final items = [...widget.rows, ...widget.rows];
    return Listener(
      onPointerDown: (_) => _pause(),
      onPointerUp: (_) => _resumeAfterTouch(),
      onPointerCancel: (_) => _resumeAfterTouch(),
      child: SizedBox(
        height: 96,
        child: ListView.separated(
          controller: _c,
          scrollDirection: Axis.horizontal,
          // No bounce: a bouncing strip springs back and forth instead of
          // moving (Ali, 1 Jan).
          physics: const ClampingScrollPhysics(),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 14),
          itemBuilder: (context, i) {
            final r = items[i];
            final photo = strOf(r['photo']);
            final mine = boolOf(r['mine']) == true;
            return SizedBox(
              width: 64,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  photo.isEmpty
                      ? Container(
                          height: 56,
                          width: 56,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Theme2.cardAlt,
                            shape: BoxShape.circle,
                          ),
                          child:
                              Icon(Icons.person, size: 26, color: Theme2.muted),
                        )
                      : RemoteImage(Api.abs(photo),
                          height: 56, width: 56, corner: 28),
                  const SizedBox(height: 6),
                  Text(tr('${strOf(r['firstName'])}${mine ? ' (أنت)' : ''}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: mine ? FontWeight.w800 : FontWeight.w600,
                          color: Theme2.text)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
