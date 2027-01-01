import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../api.dart';
import '../session.dart';
import '../platform.dart';
import '../ui.dart';
import 'catalog.dart';
import 'exams.dart';
import 'pdf_view.dart';
import '../widgets/course_card.dart';
import '../widgets/shell.dart';
import '../i18n.dart';
import '../main.dart' show openWhatsApp;

/// Bumped when the student joins a course somewhere else in the app (the
/// catalogue's «اشترك مجاناً»), so the live «كورساتي» tab reloads its list.
final ValueNotifier<int> coursesRevision = ValueNotifier<int>(0);

class CoursesView extends StatefulWidget {
  const CoursesView({super.key});

  @override
  State<CoursesView> createState() => _CoursesViewState();
}

class _CoursesViewState extends State<CoursesView> {
  List<dynamic> _courses = [];

  /// Every active course on the platform, used only to fill in the card
  /// fields (cover, teacher, subject) the student payload does not carry.
  List<Map<String, dynamic>> _allCourses = [];
  List<dynamic> _years = [];
  List<dynamic> _cats = [];

  /// id → {pct, done, total} from /api/student/home, so «كورساتي» and the
  /// dashboard never disagree about a course's progress.
  Map<String, Map<String, dynamic>> _progress = {};

  /// Ali (29 Dec): الكل / مشترك / غير مشترك over the grade's courses, using
  /// the `enrolled` the student payload already carries.
  String _filter = 'all';

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    coursesRevision.addListener(_reload);
    _load();
  }

  @override
  void dispose() {
    coursesRevision.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (mounted) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Api.get('/api/student/courses');
      final courses = listOf(r['courses']);
      final progress = <String, Map<String, dynamic>>{};
      try {
        final home = await Api.get('/api/student/home');
        for (final c in listOf(home['courses'])) {
          final m = mapOf(c);
          final id = strOf(m['id']);
          if (id.isNotEmpty) progress[id] = m;
        }
      } catch (_) {}
      List<dynamic> years = [];
      List<dynamic> cats = [];
      try {
        final l = await Api.publicGet('/api/public/lookups');
        years = listOf(l['years']);
        cats = listOf(l['categories']);
      } catch (_) {}
      List<Map<String, dynamic>> all = [];
      try {
        final pub = await Api.publicGet('/api/public/courses');
        all = listOf(pub['courses'])
            .map(mapOf)
            .where((c) => c['active'] != false)
            .toList();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _courses = courses;
        _progress = progress;
        _allCourses = all;
        _years = years;
        _cats = cats;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : tr('مش قادر أحمّل الكورسات');
        _loading = false;
      });
    }
  }

  String? _name(String id, List<dynamic> list) {
    if (id.isEmpty) return null;
    for (final item in list) {
      final m = mapOf(item);
      if (strOf(m['id']) == id) return strOf(m['name']);
    }
    return null;
  }

  bool _isEnrolled(String id) =>
      _courses.any((c) => strOf(mapOf(c)['id']) == id);

  /// Every course of the student's own grade: the catalogue's list, with the
  /// student's copy merged in for the ones he is enrolled in. «كورساتي» then
  /// filters this by the subscription chips.
  List<Map<String, dynamic>> get _gradeCourses {
    final myYear = strOf((Session.i.user ?? const {})['yearId']);
    final out = <String, Map<String, dynamic>>{};
    for (final c in _allCourses) {
      // Ali (30 Dec): a course with no grade is open to everyone; one with a
      // grade other than the student's is never shown.
      if (!inMyGrade(c)) continue;
      out[strOf(c['id'])] = Map<String, dynamic>.from(c);
    }
    for (final c in _courses.map(mapOf)) {
      // The student's own list is filtered by the same rule (Ali, 1 Jan): a
      // KG1/KG2 course never shows up for a Grade 4 student.
      if (!inMyGrade(c)) continue;
      final id = strOf(c['id']);
      final base = out[id] ?? <String, dynamic>{};
      final merged = Map<String, dynamic>.from(base)..addAll(c);
      if (strOf(merged['image']).isEmpty) merged['image'] = base['image'];
      if (strOf(merged['title']).isEmpty) merged['title'] = base['title'];
      for (final k in const [
        'cardBadge',
        'cardTitle',
        'cardSubject',
        'cardTeacher',
        'cardTeacherDesc',
      ]) {
        if (strOf(merged[k]).isEmpty) merged[k] = base[k];
      }
      out[id] = merged;
    }
    final list = out.values.toList()
      ..sort((a, b) =>
          (intOf(a['order']) ?? 0).compareTo(intOf(b['order']) ?? 0));
    return list;
  }

  /// What the chosen chip leaves on screen.
  List<Map<String, dynamic>> get _shownCourses {
    final all = _gradeCourses;
    if (_filter == 'all') return all;
    return all.where((c) {
      final enrolled = _isEnrolled(strOf(c['id']));
      return _filter == 'sub' ? enrolled : !enrolled;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        color: Theme2.primary,
        onRefresh: _load,
        child: _loading
            ? ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 190),
                children: const [LoadingBox()],
              )
            : _error != null
                ? ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 190),
                    children: [
                      MessageView(
                        title: tr('مش قادر أحمّل الكورسات'),
                        detail: _error,
                        actionTitle: tr('جرب تاني'),
                        onAction: _load,
                      ),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 190),
                    children: [
                      PageHeader(
                        glyph: Icons.menu_book_outlined,
                        title: tr('كورساتي'),
                        subtitle: tr('الكورسات اللي أنت مشترك فيها'),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _filterChip('all', _chipText('chipAll', tr('الكل')),
                              Theme2.navy),
                          _filterChip(
                              'sub',
                              _chipText('chipSubscribed', tr('مشترك')),
                              Theme2.ok),
                          _filterChip('not',
                              _chipText('chipNotSubscribed', tr('غير مشترك')),
                              Theme2.primary),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ..._trackBodyChildren(),
                    ],
                  ),
      ),
    );
  }

  /// A chip label the platform controls (app.texts), with the app's own as
  /// the fallback.
  String _chipText(String key, String fallback) {
    final v = strOf(Api.appTexts[key]).trim();
    return v.isEmpty ? fallback : v;
  }

  /// One of the three chips: the chosen one is filled with its own colour,
  /// the others keep the bordered look of the cards.
  Widget _filterChip(String key, String label, Color color) {
    final on = _filter == key;
    return GestureDetector(
      onTap: () => setState(() => _filter = key),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: on ? color : color.withOpacity(0.07),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: on ? color : color.withOpacity(0.35)),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: on ? Colors.white : color)),
      ),
    );
  }

  List<Widget> _trackBodyChildren() {
    final courses = _shownCourses;
    if (courses.isEmpty) {
      return [
        MessageView(
          icon: '📚',
          title: tr('مفيش كورسات ليك دلوقتي'),
          detail: kIsIOS
              ? tr('شوف كل الكورسات على المنصة.')
              : tr('شوف كل الكورسات على المنصة واشترك في اللي تحبه.'),
          actionTitle: tr('شوف كل الكورسات'),
          onAction: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const CatalogView())),
        ),
      ];
    }
    // Two cards in a row on a desktop window, one on a phone (Ali, 1 Jan).
    return [
      cardColumns([
        for (final c in courses) _courseCard(c),
      ]),
    ];
  }

  /// Ali's card (28 Dec): the course's own picture on top — the same one the
  /// home page shows — then the name, the badge, the bordered chips (grade and
  /// category) and the progress bar. The small book icon is gone.
  /// Opening a course from its own card (the platform's «تفاصيل الكورس» and
  /// its call to action both lead there).
  VoidCallback _open(Map<String, dynamic> c) => () =>
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => CourseDetailView(
              courseId: strOf(c['id']), title: strOf(c['title']))));

  Widget _courseCard(Map<String, dynamic> c) {
    final enrolled = _isEnrolled(strOf(c['id']));
    final prog = _progress[strOf(c['id'])];
    final pct = numOf(prog?['pct']) ?? numOf(c['pct']);
    final grade = _name(strOf(c['yearId']), _years) ?? '';
    final cat = _name(strOf(c['categoryId']), _cats) ?? '';
    final free = numOf(c['price']) == 0 && strOf(c['price']).isNotEmpty;
    final badge = enrolled
        ? tr('مشترك')
        : free
            ? tr('مجاني')
            : tr('متاح للاشتراك');
    final badgeColor = enrolled || free ? Theme2.ok : Theme2.primary;
    final badgeBg = enrolled || free ? Theme2.softOk : Theme2.softBrand;
    return GestureDetector(
      onTap: () => enrolled
          ? Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => CourseDetailView(
                  courseId: strOf(c['id']),
                  title: strOf(c['title'])),
            ))
          // A free course opens itself; a paid one keeps its data page.
          : openCourse(context, c),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme2.card,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Theme2.shadow,
                blurRadius: 10,
                offset: const Offset(0, 3)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The course picture, cropped a little from the bottom so two
            // cards fit on one screen (Ali, 28 Dec: الكارت كبير). The picture
            // already carries the course name, so it is not written again.
            Stack(
              children: [
                MasarCourseCard(
                  course: c,
                  yearName: grade,
                  cacheWidth: 720,
                  ratio: 1.8,
                  pictureAlign: Alignment.topCenter,
                  showButtons: true,
                  onDetails: _open(c),
                  onPrimary: _open(c),
                ),
                // Ali (29 Dec): the progress is a small ring on the picture
                // itself, so the line under the card stays a quiet rule.
                Positioned(
                  top: 8,
                  left: 8,
                  child: _ProgressRing(
                      value: pct == null ? 0 : (pct / 100).clamp(0.0, 1.0),
                      label: '${pct == null ? 0 : pct.round()}%'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(badge,
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: badgeColor)),
                ),
                if (grade.isNotEmpty) _chip(grade, Theme2.navy),
                if (cat.isNotEmpty) _chip(cat, _categoryColor(cat)),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: pct == null ? 0 : (pct / 100).clamp(0.0, 1.0),
                minHeight: 2,
                backgroundColor: Theme2.border,
                valueColor: AlwaysStoppedAnimation<Color>(Theme2.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The bordered chip from the exam-card proposal (version A).
  Widget _chip(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.07),
          border: Border.all(color: color.withOpacity(0.35)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w700, color: color)),
      );

  /// The platform gives each category a colour on the site; the API only gives
  /// the order, so the palette follows it.
  Color _categoryColor(String name) {
    const palette = [
      Color(0xFF0E7490), // النيل
      Color(0xFF1E1B4B),
      Color(0xFFB45309),
      Color(0xFFBE123C),
      Color(0xFF0F766E),
      Color(0xFF6D28D9),
      Color(0xFF334155),
    ];
    final i = _cats.indexWhere((e) => strOf(mapOf(e)['name']) == name);
    return palette[(i < 0 ? 0 : i) % palette.length];
  }
}

class CourseDetailView extends StatefulWidget {
  const CourseDetailView(
      {super.key, required this.courseId, required this.title});
  final String courseId;
  final String title;

  @override
  State<CourseDetailView> createState() => _CourseDetailViewState();
}

class _CourseDetailViewState extends State<CourseDetailView> {
  /// Ali (2 Jan): on a desktop the course page is the platform's own shape -
  /// a small course card and the lessons down one side, the lesson itself in
  /// the pane beside it. The pane is its own navigator so a lesson opens there
  /// and its back arrow returns to the list.
  final GlobalKey<NavigatorState> _pane = GlobalKey<NavigatorState>();

  String get courseId => widget.courseId;
  String get title => widget.title;

  void _openLesson(Map<String, dynamic> lesson) {
    _pane.currentState?.push(MaterialPageRoute(
      builder: (_) => LessonView(
        lessonId: strOf(lesson['id']),
        courseId: courseId,
        title: strOf(lesson['title']),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (kIsDesktop) return _desktop(context);
    return ShellScaffold(
      title: title,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 190),
        children: [
          Loader(
            errorTitle: tr('مش قادر أفتح الكورس'),
            errorActionTitle: tr('تواصل مع الدعم'),
            errorActionIcon: Icons.support_agent,
            onErrorAction: openWhatsApp,
            errorActionWhen: (e) =>
                e is ApiException &&
                (e.status == 403 || e.message.contains('مشترك')),
            load: _loadCourse,
            builder: (context, d) {
              final c = mapOf(d['course']);
              final sections = listOf(d['sections']);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CardBox(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MasarCourseCard(
                          course: c,
                          yearName: strOf(c['year']),
                        ),
                        // The card carries the title, the subject and the
                        // teacher already, so nothing is written twice here.
                      ],
                    ),
                  ),
                  for (final section in sections) ...[
                    const SizedBox(height: 14),
                    SectionTitle(_sectionLabel(mapOf(section))),
                    for (final lesson in listOf(mapOf(section)['items']))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _lessonTile(mapOf(lesson)),
                      ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }


  /// The platform's course page on a wide window: the small course card and
  /// the lessons down one side, the lesson itself in the pane beside it.
  Future<Map<String, dynamic>> _loadCourse() async {
    await CourseDownload.load();
    final d = await Api.get('/api/student/course/$courseId');
    String fresh = '';
    try {
      final pub = await Api.publicGet('/api/public/courses');
      for (final x in listOf(pub['courses'])) {
        final m = mapOf(x);
        if (strOf(m['id']) == courseId) {
          fresh = strOf(m['image']);
          break;
        }
      }
    } catch (_) {}
    if (fresh.isNotEmpty) {
      final course = Map<String, dynamic>.from(mapOf(d['course']));
      course['image'] = fresh;
      return {...d, 'course': course};
    }
    return d;
  }

  Widget _desktop(BuildContext context) {
    return ShellScaffold(
      title: title,
      child: Loader(
        errorTitle: tr('مش قادر أفتح الكورس'),
        errorActionTitle: tr('تواصل مع الدعم'),
        errorActionIcon: Icons.support_agent,
        onErrorAction: openWhatsApp,
        errorActionWhen: (e) =>
            e is ApiException &&
            (e.status == 403 || e.message.contains('مشترك')),
        load: _loadCourse,
        builder: (context, d) {
          final c = mapOf(d['course']);
          final sections = listOf(d['sections']);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The list side: the course card, small, then the lessons.
              SizedBox(
                width: 380,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 8, 24),
                  children: [
                    _smallCourseCard(c),
                    for (final section in sections) ...[
                      const SizedBox(height: 14),
                      SectionTitle(_sectionLabel(mapOf(section))),
                      for (final lesson in listOf(mapOf(section)['items']))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _lessonTile(mapOf(lesson), onOpen: _openLesson),
                        ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 16, 16, 24),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Theme2.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Theme2.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Navigator(
                      key: _pane,
                      onGenerateRoute: (_) => MaterialPageRoute(
                        builder: (_) => Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.menu_book_outlined,
                                    size: 46, color: Theme2.muted),
                                const SizedBox(height: 12),
                                Text(tr('اختار درس من القائمة'),
                                    style: TextStyle(
                                        fontSize: 15, color: Theme2.muted)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The course in one small card: its picture, its name, its teacher.
  Widget _smallCourseCard(Map<String, dynamic> c) {
    final photo = strOf(c['image']);
    final name = strOf(c['title']);
    final teacher = strOf(c['teacherName']).isEmpty
        ? strOf(c['teacher'])
        : strOf(c['teacherName']);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme2.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme2.border),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 104,
              height: 74,
              child: photo.isEmpty
                  ? Container(color: Theme2.tint)
                  : RemoteImage(photo,
                      width: 104, height: 74, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Theme2.navy)),
                if (teacher.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(teacher,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: Theme2.muted)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The platform names its sections in English («Block 1»). The API carries
  /// the Arabic spelling for some courses, so it is written the platform's way.
  String _sectionLabel(Map<String, dynamic> section) {
    for (final k in const ['name', 'titleEn', 'title_en', 'en']) {
      final v = strOf(section[k]);
      if (v.isNotEmpty) return v;
    }
    var t = strOf(section['title']);
    if (!t.contains('بلوك')) return t;
    t = t.replaceAll('بلوك', 'Block');
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final sb = StringBuffer();
    for (final ch in t.split('')) {
      final i = ar.indexOf(ch);
      sb.write(i >= 0 ? '$i' : ch);
    }
    return sb.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  Widget _lessonTile(Map<String, dynamic> lesson,
      {void Function(Map<String, dynamic>)? onOpen}) {
    final type = strOf(lesson['type']);
    IconData icon;
    switch (type) {
      case 'video':
        icon = Icons.ondemand_video;
        break;
      case 'exam':
        icon = Icons.description;
        break;
      case 'file':
        icon = Icons.insert_drive_file;
        break;
      default:
        icon = Icons.format_align_right;
    }
    final canDownload = CourseDownload.canDownloadLesson(courseId, lesson);
    return Builder(
      builder: (context) => CardBox(
        onTap: () {
          // Ali (30 Dec): opening a lesson follows the server's entitlement,
          // not the «كورساتي» list, so the tap always goes through and the
          // lesson screen shows whatever the server answers.
          if (onOpen != null) {
            onOpen(lesson);
            return;
          }
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => LessonView(
                lessonId: strOf(lesson['id']),
                courseId: courseId,
                title: strOf(lesson['title']),
              ),
            ),
          );
        },
        child: Row(
          children: [
            Icon(icon, size: 20, color: Theme2.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strOf(lesson['title']),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Theme2.text)),
                  if (strOf(lesson['duration']).isNotEmpty)
                    Text(strOf(lesson['duration']),
                        style: TextStyle(fontSize: 11, color: Theme2.muted)),
                ],
              ),
            ),
            if (canDownload) _lessonDownloadButton(context, lesson),
            Icon(Icons.chevron_left, size: 16, color: Theme2.muted),
          ],
        ),
      ),
    );
  }

  /// The platform's small download button on a lesson row: a 26×26 grey square
  /// with a download arrow, the same one the web app puts beside every lesson
  /// that has a PDF. It saves the file without opening the lesson or the
  /// player.
  Widget _lessonDownloadButton(
      BuildContext context, Map<String, dynamic> lesson) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _downloadLesson(context, lesson),
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: Theme2.cardAlt,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(Icons.download, size: 15, color: Theme2.navy),
        ),
      ),
    );
  }

  /// Ali (30 Dec): the file opens inside the app. Nothing leaves it — no
  /// external viewer, no browser.
  Future<void> _downloadLesson(
      BuildContext context, Map<String, dynamic> lesson) async {
    if (strOf(lesson['id']).isEmpty && strOf(lesson['pdfUrl']).isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await downloadLessonFile(lesson);
      if (!context.mounted) return;
      await openPdfInApp(context, Uint8List.fromList(bytes),
          title: 'ملف الدرس');
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text(
              e is ApiException ? e.message : tr('تعذر تحميل الملف'))));
    }
  }
}


/// The lesson's own file, fetched exactly the way the platform fetches it
/// (Ali, 1 Jan): POST /api/media/sign for the path the lesson carries, then
/// GET /m/<token> with the session cookie. Never /uploads or /files - those
/// answer 404 (or the site's HTML), which is what «تعذر العرض» was.
Future<List<int>> downloadLessonFile(Map<String, dynamic> lesson) async {
  final pdf = strOf(lesson['pdfUrl']).trim();
  if (pdf.isNotEmpty) {
    final signed = await Api.mediaUrl(pdf);
    if (signed.isEmpty) {
      throw ApiException(tr('توقيع الملف رجع فاضي — كود 200'));
    }
    if (signed.isNotEmpty) {
      try {
        return await Api.download(signed);
      } on ApiException catch (e) {
        // A link that no longer matches this session: forget it, sign again
        // once, and only then give up (Ali, 1 Jan).
        if (e.status == 401 || e.status == 403) {
          Api.forgetMedia(pdf);
          final again = await Api.mediaUrl(pdf);
          if (again.isNotEmpty && again != signed) return Api.download(again);
        }
        rethrow;
      }
    }
  }
  final id = strOf(lesson['id']).trim();
  if (id.isNotEmpty) {
    return Api.download(CourseDownload.lessonDownloadPath(id));
  }
  throw ApiException(tr('تعذر تحميل الملف'));
}

/// The two buttons under the video: «الدرس السابق» and «الدرس التالي» walk the
/// course's own lesson order (Ali, 30 Dec: forward and back, not just forward).
class LessonNav extends StatefulWidget {
  const LessonNav({
    super.key,
    required this.courseId,
    required this.lessonId,
    required this.lessonTitle,
  });
  final String courseId;
  final String lessonId;
  final String lessonTitle;

  @override
  State<LessonNav> createState() => _LessonNavState();
}

class _LessonNavState extends State<LessonNav> {
  /// The course's lessons in order, kept for the session so moving between
  /// lessons does not reload the course every time.
  static final Map<String, List<Map<String, dynamic>>> _order = {};

  List<Map<String, dynamic>> _lessons = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cached = _order[widget.courseId];
    if (cached != null) {
      setState(() {
        _lessons = cached;
        _loading = false;
      });
      return;
    }
    try {
      final d = await Api.get('/api/student/course/${widget.courseId}');
      final flat = <Map<String, dynamic>>[];
      for (final section in listOf(d['sections'])) {
        for (final item in listOf(mapOf(section)['items'])) {
          final m = mapOf(item);
          if (strOf(m['id']).isNotEmpty) flat.add(m);
        }
      }
      _order[widget.courseId] = flat;
      if (!mounted) return;
      setState(() {
        _lessons = flat;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  int get _index =>
      _lessons.indexWhere((l) => strOf(l['id']) == widget.lessonId);

  void _go(int i) {
    if (i < 0 || i >= _lessons.length) return;
    final l = _lessons[i];
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => LessonView(
          lessonId: strOf(l['id']),
          courseId: widget.courseId,
          title: strOf(l['title']),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const SizedBox.shrink();
    final i = _index;
    if (i < 0) return const SizedBox.shrink();
    final prev = i > 0 ? _lessons[i - 1] : null;
    final next = i < _lessons.length - 1 ? _lessons[i + 1] : null;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Expanded(
            child: _NavButton(
              label: tr('الدرس السابق'),
              icon: Icons.arrow_back, // mirrors to «right» in RTL
              enabled: prev != null,
              onTap: prev == null ? null : () => _go(i - 1),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _NavButton(
              label: tr('الدرس التالي'),
              icon: Icons.arrow_forward, // mirrors to «left» in RTL
              enabled: next != null,
              onTap: next == null ? null : () => _go(i + 1),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.label,
    required this.icon,
    required this.enabled,
    this.onTap,
  });
  final String label;
  final IconData icon;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = enabled ? Theme2.primary : Theme2.muted;
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled ? Theme2.primary.withOpacity(.08) : Theme2.bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: enabled ? Theme2.primary.withOpacity(.35) : Theme2.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: fg)),
          ],
        ),
      ),
    );
  }
}

class LessonView extends StatelessWidget {
  const LessonView({super.key, this.lessonId, this.courseId, this.title});
  final String? lessonId;
  final String? courseId;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: title ?? tr('الدرس'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 190),
        children: [
          Loader(
            errorTitle: tr('مش قادر أفتح الدرس'),
            load: () => Api.get('/api/student/lesson/${lessonId ?? ''}'),
            builder: (context, d) {
              final lesson = mapOf(d['lesson']);
              final exam = d['exam'] == null ? null : mapOf(d['exam']);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  VideoBox(
                    videoUrl: strOf(lesson['videoUrl']),
                    videoFile: strOf(lesson['videoFile']),
                    resumeKey: lessonId ?? strOf(lesson['id']),
                  ),
                  if ((courseId ?? strOf(lesson['courseId'])).isNotEmpty)
                    LessonNav(
                      courseId: courseId ?? strOf(lesson['courseId']),
                      lessonId: lessonId ?? strOf(lesson['id']),
                      lessonTitle: strOf(lesson['title']),
                    ),
                  // Ali (31 Dec): the platform shows the lesson pages and the
                  // PDF together, so the app shows both — «صفحات الدرس» opens
                  // the page viewer, «ملف PDF» opens the PDF, one row each.
                  if (_pagePaths(lesson).isNotEmpty) ...[
                    const SizedBox(height: 12),
                    LessonFileRow(
                      pdfPath: '',
                      pages: _pagePaths(lesson),
                      label: 'صفحات الدرس',
                      icon: Icons.photo_library_outlined,
                    ),
                  ],
                  if (strOf(lesson['pdfUrl']).isNotEmpty) ...[
                    const SizedBox(height: 12),
                    LessonFileRow(
                      pdfPath: strOf(lesson['pdfUrl']),
                      pages: const [],
                      label: 'ملف PDF',
                      icon: Icons.picture_as_pdf,
                    ),
                  ],
                  const SizedBox(height: 12),
                  MegaQuizDownload(
                    courseId: courseId ?? '',
                    lesson: lesson,
                  ),
                  if (strOf(lesson['notes']).isNotEmpty) ...[
                    const SizedBox(height: 12),
                    CardBox(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SectionTitle(tr('ملاحظات')),
                          Text(strOf(lesson['notes']),
                              style:
                                  const TextStyle(fontSize: 14, height: 1.8)),
                        ],
                      ),
                    ),
                  ],
                  if (exam != null) ...[
                    const SizedBox(height: 12),
                    CardBox(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ExamRouteView(
                            examId: strOf(exam['id']),
                            kind: 'electronic',
                            title: strOf(exam['title']),
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.description,
                              color: Theme2.danger, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                    strOf(exam['title']).isEmpty
                                        ? tr('امتحان الدرس')
                                        : strOf(exam['title']),
                                    style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600)),
                                Text(tr('${intOf(exam['count']) ?? 0} سؤال'),
                                    style: TextStyle(
                                        fontSize: 12, color: Theme2.muted)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// «تحميل الملف PDF» on the lesson page, the same button the platform shows for
/// the Mega Quiz grades: it opens the exam Drive folder of the lesson's grade
/// when the platform has one for this course (`/api/public/exam-drive`), and
/// otherwise downloads the lesson PDF from `/api/student/file/<name>/download`.
/// Nothing is shown when neither exists.
class MegaQuizDownload extends StatefulWidget {
  const MegaQuizDownload(
      {super.key, required this.courseId, required this.lesson});
  final String courseId;
  final Map<String, dynamic> lesson;

  @override
  State<MegaQuizDownload> createState() => _MegaQuizDownloadState();
}

/// The platform's per-course switch for the Mega Quiz download button: the
/// course object carries `downloadsEnabled` (older payloads: `download`).
/// The button shows only when that field is true for a course the student is
/// enrolled in, and stays hidden when it is false, missing, or the course is
/// not one of his. Nothing global, nothing in the code: the button is in the
/// build, the platform decides whether it appears (Ali, 28 Dec).
class CourseDownload {
  static final Map<String, bool> _flags = {};
  static final Map<String, bool> _freeOpen = {};
  static bool _loaded = false;

  @visibleForTesting
  static void reset() {
    _flags.clear();
    _freeOpen.clear();
    _fromStudent.clear();
    _loaded = false;
    androidOverride = null;
  }

  /// The student's own course list is the source of truth; the public
  /// catalogue only fills in courses it did not mention.
  static final Set<String> _fromStudent = {};

  /// Only the student's own course list can switch the button on: it is the
  /// list of courses he is enrolled in. The public catalogue never enables a
  /// button, so a course he is not in stays without one.
  static void _take(dynamic payload, {required bool student}) {
    for (final c in listOf(mapOf(payload)['courses'])) {
      final m = mapOf(c);
      final id = strOf(m['id']);
      if (id.isEmpty) continue;
      if (boolOf(m['freeOpen']) == true) _freeOpen[id] = true;
      if (!student) continue;
      // The platform's own permission: `downloadsEnabled`, `download` or
      // `allowDownload`, and `downloadUntil` closes it once that day passes.
      var allowed = boolOf(m['downloadsEnabled']) ??
          boolOf(m['download']) ??
          boolOf(m['allowDownload']) ??
          false;
      final until = strOf(m['downloadUntil']).trim();
      if (allowed && until.isNotEmpty) {
        final end = DateTime.tryParse(until);
        if (end != null && end.isBefore(DateTime.now())) allowed = false;
      }
      _flags[id] = allowed;
      _fromStudent.add(id);
    }
  }

  /// The platform's own rule for a lesson that can be opened: a free preview,
  /// a course the student is enrolled in, or a course the platform has opened
  /// for everyone. Anything else is locked.
  static bool lessonUnlocked(String courseId, Map<String, dynamic> lesson) {
    if (boolOf(lesson['freePreview']) == true) return true;
    if (_fromStudent.contains(courseId)) return true;
    if (_freeOpen[courseId] == true) return true;
    return false;
  }

  /// The small download button on a lesson row: Android only (the web shows it
  /// on Android from 1.5.11 and never on iOS), the course's download switch
  /// must be on, the lesson must not be locked, and there must be a PDF.
  /// Android-only, like the platform. The tests set this so the row renders
  /// the same way it does on a phone.
  @visibleForTesting
  static bool? androidOverride;

  static bool get isAndroid => androidOverride ?? Platform.isAndroid;

  static bool canDownloadLesson(
      String courseId, Map<String, dynamic> lesson) {
    if (!isAndroid) return false;
    if (!of(courseId)) return false;
    if (!lessonUnlocked(courseId, lesson)) return false;
    return strOf(lesson['pdfUrl']).trim().isNotEmpty;
  }

  /// `/api/student/lesson/<id>/download` — the platform's own route, the same
  /// one the web app opens for the small button.
  static String lessonDownloadPath(String lessonId) =>
      '/api/student/lesson/${Uri.encodeComponent(lessonId)}/download';

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      _take(await Api.get('/api/student/courses'), student: true);
    } catch (_) {}
    try {
      _take(await Api.publicGet('/api/public/courses'), student: false);
    } catch (_) {}
  }

  static bool of(String courseId) => _flags[courseId] == true;
}

class _MegaQuizDownloadState extends State<MegaQuizDownload> {
  bool _busy = false;
  bool _allowed = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await CourseDownload.load();
    if (!mounted) return;
    // Android only, like the platform: the button is never shown on iOS. What
    // the student may open is the server's call, not the «كورساتي» list.
    if (!CourseDownload.isAndroid || !CourseDownload.of(widget.courseId)) {
      setState(() => _allowed = false);
      return;
    }
  }

  /// `/api/student/lesson/<id>/download` — the platform's own download route,
  /// the one the web app opens. The old `/api/student/file/<name>/download`
  /// stays as the fallback for a lesson the platform gives no id for.
  String get _filePath {
    final id = strOf(widget.lesson['id']).trim();
    if (id.isNotEmpty) return CourseDownload.lessonDownloadPath(id);
    final raw = strOf(widget.lesson['pdfUrl']).trim();
    if (raw.isEmpty) return '';
    final name = raw.split('/').where((p) => p.isNotEmpty).last;
    if (name.isEmpty) return '';
    return '/api/student/file/${Uri.encodeComponent(name)}/download';
  }

  /// Ali (30 Dec): the file is downloaded from the platform and opened inside
  /// the app — no browser, no Google Drive folder, no «open with».
  Future<void> _run() async {
    // The same rule as the row above: the lesson's pages when the platform has
    // them, and the PDF itself only when it does not.
    final pages = _pagePaths(widget.lesson);
    if (pages.isNotEmpty) {
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) =>
              PdfPagesView(paths: pages, title: tr('ملف الدرس'))));
      return;
    }
    // No pages: say so. The file itself is not opened inside the app any more
    // (Ali, 1 Jan).
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ShellScaffold(
              title: tr('ملف الدرس'),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: MessageView(
                  title: tr('الصفحات مش متاحة'),
                  detail: tr('صفحات الدرس مش موجودة على المنصة.'),
                ),
              ),
            )));
    return;
    final path = _filePath;
    if (path.isEmpty) return;
    setState(() => _busy = true);
    try {
      final bytes = await downloadLessonFile(widget.lesson);
      if (!mounted) return;
      await openPdfInApp(context, Uint8List.fromList(bytes),
          title: 'ملف الدرس');
    } on ApiException catch (e) {
      // The exact reason on screen, with the number: a refused request and a
      // file that downloaded but would not open are two different problems
      // (Ali, 1 Jan).
      if (mounted) {
        final msg = e.status > 0
            ? tr('فشل التحميل — كود ${e.status}')
            : (e.message.trim().isEmpty ? tr('تعذر تحميل الملف') : e.message);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('تعذر تحميل الملف'))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_allowed) return const SizedBox.shrink();
    final has = _filePath.isNotEmpty;
    if (!has) return const SizedBox.shrink();
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton.icon(
        onPressed: _busy ? null : _run,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF16A34A),
          disabledBackgroundColor: const Color(0xFF86EFAC),
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        icon: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.download, color: Colors.white, size: 20),
        label: Text(tr('تحميل الملف PDF'),
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Colors.white)),
      ),
    );
  }
}

/// Some lessons have no video and no PDF, only the pages as images
/// (`pdfPages`): a newline-separated list of image paths on the platform.
List<String> _pagePaths(Map<String, dynamic> lesson) =>
    strOf(lesson['pdfPages'])
        .split(RegExp(r'[\r\n]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

/// «ملف الدرس»: one button for the lesson material. Ali (25 Dec) asked for the
/// two dead icons («افتح ملف الدرس» said تعذر الفتح، «صفحات الدرس» opened white)
/// to become a single one: the PDF opens full screen inside the app, and a
/// lesson that only has pages opens them full screen as images.
class LessonFileRow extends StatefulWidget {
  const LessonFileRow({
    super.key,
    required this.pdfPath,
    required this.pages,
    this.label = 'ملف الدرس',
    this.icon = Icons.picture_as_pdf,
  });
  final String pdfPath;
  final List<String> pages;
  final String label;
  final IconData icon;

  @override
  State<LessonFileRow> createState() => _LessonFileRowState();
}

class _LessonFileRowState extends State<LessonFileRow> {
  bool _busy = false;

  Future<void> _open() async {
    if (_busy) return;
    // The lesson's own pages first: the platform draws them as images and they
    // always open, while the PDF renderer refuses some files (Ali, 1 Jan).
    // Drawing the PDF stays as the fallback for a lesson with no pages.
    if (widget.pages.isNotEmpty) {
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) =>
              PdfPagesView(paths: widget.pages, title: tr(widget.label))));
      return;
    }
    if (widget.pdfPath.isEmpty) {
      // No pages and no file: one plain sentence, nothing to press.
      await _noPages();
      return;
    }
    setState(() => _busy = true);
    try {
      final signed = await Api.mediaUrl(widget.pdfPath);
      if (signed.isEmpty) throw ApiException(tr('تعذر تجهيز الملف'));
      final bytes = await Api.download(signed);
      if (!mounted) return;
      await openPdfInApp(context, Uint8List.fromList(bytes));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('تعذر فتح الملف'))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _noPages() async {
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ShellScaffold(
              title: tr(widget.label),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: MessageView(
                  title: tr('الصفحات مش متاحة'),
                  detail: tr('صفحات الدرس مش موجودة على المنصة.'),
                ),
              ),
            )));
  }

  @override
  Widget build(BuildContext context) {
    return CardBox(
      onTap: _busy ? null : _open,
      child: Row(
        children: [
          Icon(widget.icon, color: Theme2.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(tr(widget.label),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ),
          _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(Icons.visibility_outlined, size: 18, color: Theme2.muted),
        ],
      ),
    );
  }
}

/// One platform file shown inside the app. The bytes are fetched through the
/// signed-in client (the /m/ link needs the session cookie), so an
/// Image.network — which sends no cookie — would come out white.
class SignedImage extends StatefulWidget {
  const SignedImage(
      {super.key, required this.path, this.fit = BoxFit.contain, this.signed = ''});

  /// The signed link, when the screen already asked for all of them in one
  /// request. Empty means this widget signs its own path.
  final String signed;
  final String path;
  final BoxFit fit;

  @override
  State<SignedImage> createState() => _SignedImageState();
}

class _SignedImageState extends State<SignedImage> {
  Uint8List? _bytes;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      // /img and absolute links are public: /api/media/sign does not know
      // them, so signing them came back empty and the card said «تعذر تجهيز
      // الصفحة» instead of showing the picture.
      final raw = widget.path;
      var signed = widget.signed.isNotEmpty ? widget.signed : raw;
      if (widget.signed.isEmpty &&
          !raw.startsWith('http') &&
          !raw.startsWith('/img/')) {
        final s = await Api.mediaUrl(raw);
        if (s.isNotEmpty) signed = s;
      }
      final bytes = await Api.download(signed);
      if (!mounted) return;
      setState(() => _bytes = Uint8List.fromList(bytes));
    } catch (e) {
      if (!mounted) return;
      setState(
          () => _error = e is ApiException ? e.message : tr('تعذر عرض الصفحة'));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Text(_error!,
            style: const TextStyle(color: Colors.white70, fontSize: 13)),
      );
    }
    final bytes = _bytes;
    if (bytes == null) {
      return const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child:
              CircularProgressIndicator(strokeWidth: 2, color: Colors.white54),
        ),
      );
    }
    return Image.memory(bytes, fit: widget.fit, gaplessPlayback: true);
  }
}

/// The lesson pages, full screen, one page at a time, with pinch to zoom and
/// pan. Signed through /api/media/sign and shown from bytes, so no download,
/// no share sheet and no cookie-less blank page.
class PdfPagesView extends StatefulWidget {
  const PdfPagesView({super.key, required this.paths, required this.title});
  final List<String> paths;
  final String title;

  @override
  State<PdfPagesView> createState() => _PdfPagesViewState();
}

class _PdfPagesViewState extends State<PdfPagesView> {
  final _page = PageController();
  int _index = 0;

  /// Every page signed in one request, so opening a lesson is one round trip
  /// instead of one per page (Ali, 1 Jan).
  Map<String, String> _signed = const {};

  @override
  void initState() {
    super.initState();
    _sign();
  }

  Future<void> _sign() async {
    final map = await Api.mediaUrls(widget.paths);
    if (!mounted) return;
    setState(() => _signed = map);
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _go(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= widget.paths.length) return;
    _page.animateToPage(next,
        duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    setState(() => _index = next);
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.paths.length;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: PageView.builder(
                controller: _page,
                itemCount: total,
                onPageChanged: (i) => setState(() => _index = i),
                // The zoom box reports the swipes, so the page view never
                // scrolls on its own: a zoomed page pans instead of flipping,
                // exactly like the PDF viewer.
                physics: const NeverScrollableScrollPhysics(),
                // Pinch and double tap, the same as the PDF viewer.
                itemBuilder: (_, i) => ZoomBox(
                  key: ValueKey(i),
                  onSwipe: _go,
                  child: Center(
                      child: SignedImage(
                          path: widget.paths[i],
                          signed: _signed[widget.paths[i]] ?? '')),
                ),
              ),
            ),
            if (total > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.only(bottom: 14, top: 18),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black87],
                    ),
                  ),
                  child: Row(
                    // Fixed left to right whatever the language: the left
                    // arrow goes forward, the right one goes back.
                    textDirection: TextDirection.ltr,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        onPressed: _index < total - 1 ? () => _go(1) : null,
                        icon: const Icon(Icons.chevron_left),
                        color: Colors.white,
                        disabledColor: Colors.white24,
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        // LTR: «1 / 4», otherwise RTL flips it to «4 / 1».
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text('${_index + 1} / $total',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 12)),
                        ),
                      ),
                      IconButton(
                        onPressed: _index > 0 ? () => _go(-1) : null,
                        icon: const Icon(Icons.chevron_right),
                        color: Colors.white,
                        disabledColor: Colors.white24,
                      ),
                    ],
                  ),
                ),
              ),
            // The title sits on a dark strip: a page can be white from edge to
            // edge, and white text on it would vanish.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 56,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black87, Colors.transparent],
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 56, right: 56),
                        child: Center(
                          child: Text(widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Material(
                        color: Colors.black54,
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: tr('إغلاق'),
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VideoBox extends StatefulWidget {
  const VideoBox({
    super.key,
    this.videoUrl = '',
    this.videoFile = '',
    this.resumeKey = '',
  });
  final String videoUrl;
  final String videoFile;

  /// What the phone remembers the position by (the lesson's id). Empty means
  /// this video is not remembered.
  final String resumeKey;

  @override
  State<VideoBox> createState() => _VideoBoxState();
}

/// The lesson player, on media_kit so the same code runs on Android, iPhone,
/// Windows and macOS. The lesson itself stays online: the phone keeps only
/// where the student stopped and how fast they like to watch.
class _VideoBoxState extends State<VideoBox> {
  Player? _player;
  VideoController? _controller;
  String? _error;
  bool _loading = false;
  bool _playing = false;
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  final List<StreamSubscription<dynamic>> _subs = [];

  static const String _speedPref = 'masar.video.speed';
  double _speed = 1.0;
  DateTime _lastSaved = DateTime.fromMillisecondsSinceEpoch(0);

  String get _posPref => 'masar.video.pos.${widget.resumeKey}';

  String get _speedLabel => _speed == 1.0
      ? '1x'
      : '${_speed.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}x';

  @override
  void initState() {
    super.initState();
    _setup();
  }

  Future<void> _setup() async {
    String url = '';
    try {
      if (widget.videoFile.isNotEmpty) {
        // The /m/ link is signed and expires, so never reuse a stale one.
        Api.forgetMedia(widget.videoFile);
        url = await Api.mediaUrl(widget.videoFile);
      } else if (widget.videoUrl.isNotEmpty) {
        url = Api.abs(widget.videoUrl);
      }
    } catch (_) {
      url = '';
    }
    if (url.isEmpty) {
      if (mounted &&
          (widget.videoFile.isNotEmpty || widget.videoUrl.isNotEmpty)) {
        setState(() =>
            _error = tr('الدرس مش متحمّل على جهازك، ومحتاج إنترنت عشان يشتغل'));
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      MediaKit.ensureInitialized();
      final player = Player();
      final controller = VideoController(player);
      _subs.add(player.stream.position.listen((v) {
        if (!mounted) return;
        setState(() => _pos = v);
        _maybeSave();
      }));
      _subs.add(player.stream.duration.listen((v) {
        if (mounted) setState(() => _dur = v);
      }));
      _subs.add(player.stream.playing.listen((v) {
        if (mounted) setState(() => _playing = v);
      }));
      _subs.add(player.stream.error.listen((_) {
        if (mounted && _error == null) {
          setState(() => _error = tr('الفيديو مش راضي يشتغل'));
        }
      }));
      await player.open(
        Media(url, httpHeaders: {
          // /m/ answers 403 without the session cookie.
          'cookie': Api.cookieHeader,
          'user-agent': Api.userAgent,
          'accept-language': 'ar',
        }),
        play: false,
      );
      await _restore(player);
      if (!mounted) {
        await player.dispose();
        return;
      }
      setState(() {
        _player = player;
        _controller = controller;
        _dur = player.state.duration;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = tr('تعذر تشغيل الفيديو');
          _loading = false;
        });
      }
    }
  }

  /// Puts the player back where the student stopped last time, and on the
  /// speed they picked.
  Future<void> _restore(Player p) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _speed = prefs.getDouble(_speedPref) ?? 1.0;
      if (_speed != 1.0) await p.setRate(_speed);
      if (widget.resumeKey.isEmpty) return;
      final at = prefs.getDouble(_posPref) ?? 0;
      final total = p.state.duration.inMilliseconds / 1000;
      if (at > 3 && (total <= 0 || at < total - 5)) {
        await p.seek(Duration(milliseconds: (at * 1000).round()));
      }
    } catch (_) {}
  }

  void _maybeSave() {
    if (!_playing) return;
    final now = DateTime.now();
    if (now.difference(_lastSaved) <= const Duration(seconds: 3)) return;
    _lastSaved = now;
    _savePosition();
  }

  Future<void> _savePosition() async {
    final p = _player;
    if (p == null || widget.resumeKey.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final at = p.state.position.inMilliseconds / 1000;
      final total = p.state.duration.inMilliseconds / 1000;
      if (at <= 1) return;
      if (total > 0 && at >= total - 3) {
        // Watched to the end: the next visit starts from the beginning.
        await prefs.remove(_posPref);
      } else {
        await prefs.setDouble(_posPref, at);
      }
    } catch (_) {}
  }

  /// 1x, 1.25x or 1.5x, remembered for every lesson.
  Future<void> _pickSpeed() async {
    final p = _player;
    if (p == null) return;
    final chosen = await showModalBottomSheet<double>(
      context: context,
      backgroundColor: Theme2.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(tr('سرعة التشغيل'),
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
              ),
            ),
            for (final v in const [1.0, 1.25, 1.5])
              ListTile(
                title: Text(
                  v == 1.0
                      ? tr('عادي (1x)')
                      : '${v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}x',
                  style: const TextStyle(fontSize: 14),
                ),
                trailing: _speed == v
                    ? Icon(Icons.check, size: 18, color: Theme2.primary)
                    : null,
                onTap: () => Navigator.of(ctx).pop(v),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    await p.setRate(chosen);
    if (mounted) setState(() => _speed = chosen);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_speedPref, chosen);
    } catch (_) {}
  }

  /// Full screen with the same player, so the video keeps its position.
  Future<void> _openFullscreen() async {
    final p = _player;
    final c = _controller;
    if (p == null || c == null) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => VideoFullscreenView(player: p, controller: c),
    ));
  }

  Future<void> _retry() async {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    await _player?.dispose();
    _player = null;
    _controller = null;
    if (mounted) setState(() => _error = null);
    await _setup();
  }

  @override
  void dispose() {
    _savePosition();
    for (final s in _subs) {
      s.cancel();
    }
    _player?.dispose();
    super.dispose();
  }

  double get _aspect {
    final p = _player;
    if (p == null) return 16 / 9;
    final w = p.state.width;
    final h = p.state.height;
    if (w == null || h == null || w <= 0 || h <= 0) return 16 / 9;
    return w / h;
  }

  @override
  Widget build(BuildContext context) {
    final hasVideo = widget.videoFile.isNotEmpty || widget.videoUrl.isNotEmpty;
    if (!hasVideo) return const SizedBox.shrink();
    final ready = _controller != null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        color: Colors.black,
        height: 210,
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: Colors.white))
            : ready && _error == null
                ? Stack(
                    alignment: Alignment.center,
                    children: [
                      AspectRatio(
                        aspectRatio: _aspect,
                        child: Video(
                          controller: _controller!,
                          controls: NoVideoControls,
                          fill: Colors.black,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _player?.playOrPause(),
                        child: AnimatedOpacity(
                          opacity: _playing ? 0 : 1,
                          duration: const Duration(milliseconds: 200),
                          child: const Icon(Icons.play_circle_fill,
                              size: 56, color: Colors.white70),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Material(
                          color: Colors.black45,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: _pickSpeed,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              child: Text(_speedLabel,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 4,
                        left: 4,
                        child: Material(
                          color: Colors.black38,
                          shape: const CircleBorder(),
                          child: IconButton(
                            tooltip: tr('ملء الشاشة'),
                            iconSize: 20,
                            icon: const Icon(Icons.fullscreen,
                                color: Colors.white),
                            onPressed: _openFullscreen,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: SeekBar(
                          position: _pos,
                          duration: _dur,
                          onSeek: (at) => _player?.seek(at),
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error ?? tr('الفيديو مش متاح'),
                            style: const TextStyle(color: Colors.white70)),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _retry,
                          child: Text(tr('إعادة المحاولة'),
                              style: TextStyle(color: Colors.white)),
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }
}

/// A thin progress bar a finger can scrub, drawn the same on every platform.
class SeekBar extends StatelessWidget {
  const SeekBar({
    super.key,
    required this.position,
    required this.duration,
    required this.onSeek,
  });

  final Duration position;
  final Duration duration;
  final ValueChanged<Duration> onSeek;

  @override
  Widget build(BuildContext context) {
    final total = duration.inMilliseconds;
    final done = total <= 0
        ? 0.0
        : (position.inMilliseconds / total).clamp(0.0, 1.0).toDouble();
    return LayoutBuilder(
      builder: (context, box) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) {
          if (total <= 0) return;
          final f = (d.localPosition.dx / box.maxWidth).clamp(0.0, 1.0);
          onSeek(Duration(milliseconds: (total * f).round()));
        },
        onHorizontalDragUpdate: (d) {
          if (total <= 0) return;
          final f = (d.localPosition.dx / box.maxWidth).clamp(0.0, 1.0);
          onSeek(Duration(milliseconds: (total * f).round()));
        },
        child: Container(
          height: 14,
          alignment: Alignment.center,
          color: Colors.transparent,
          child: Stack(
            children: [
              Container(height: 3, color: Colors.white12),
              FractionallySizedBox(
                widthFactor: done,
                child: Container(height: 3, color: Theme2.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen player: covers the whole page, follows the phone's rotation,
/// keeps playing from the same second, and has its own close button.
class VideoFullscreenView extends StatefulWidget {
  const VideoFullscreenView({
    super.key,
    required this.player,
    required this.controller,
  });
  final Player player;
  final VideoController controller;

  @override
  State<VideoFullscreenView> createState() => _VideoFullscreenViewState();
}

class _VideoFullscreenViewState extends State<VideoFullscreenView> {
  bool _playing = false;
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  final List<StreamSubscription<dynamic>> _subs = [];

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _playing = widget.player.state.playing;
    _pos = widget.player.state.position;
    _dur = widget.player.state.duration;
    _subs.add(widget.player.stream.playing.listen((v) {
      if (mounted) setState(() => _playing = v);
    }));
    _subs.add(widget.player.stream.position.listen((v) {
      if (mounted) setState(() => _pos = v);
    }));
    _subs.add(widget.player.stream.duration.listen((v) {
      if (mounted) setState(() => _dur = v);
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    // Back to the device's own choice: the app never forces a rotation on its
    // own (Ali, 1 Jan).
    SystemChrome.setPreferredOrientations(const []);
    super.dispose();
  }

  double get _aspect {
    final w = widget.player.state.width;
    final h = widget.player.state.height;
    if (w == null || h == null || w <= 0 || h <= 0) return 16 / 9;
    return w / h;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: Center(
                child: AspectRatio(
                  aspectRatio: _aspect,
                  child: Video(
                    controller: widget.controller,
                    controls: NoVideoControls,
                    fill: Colors.black,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: tr('إغلاق'),
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
            Center(
              child: GestureDetector(
                onTap: () => widget.player.playOrPause(),
                child: AnimatedOpacity(
                  opacity: _playing ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.play_circle_fill,
                      size: 72, color: Colors.white70),
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Row(
                children: [
                  IconButton(
                    tooltip: _playing ? tr('إيقاف') : tr('تشغيل'),
                    icon: Icon(_playing ? Icons.pause : Icons.play_arrow,
                        color: Colors.white),
                    onPressed: () => widget.player.playOrPause(),
                  ),
                  Expanded(
                    child: SeekBar(
                      position: _pos,
                      duration: _dur,
                      onSeek: (at) => widget.player.seek(at),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SignedFileRow extends StatefulWidget {
  const SignedFileRow({super.key, required this.path, required this.title});
  final String path;
  final String title;

  @override
  State<SignedFileRow> createState() => _SignedFileRowState();
}

class _SignedFileRowState extends State<SignedFileRow> {
  bool _busy = false;

  Future<void> _open() async {
    setState(() => _busy = true);
    try {
      final signed = await Api.mediaUrl(widget.path);
      if (signed.isEmpty) throw ApiException(tr('تعذر تجهيز الملف'));
      final bytes = await Api.download(signed);
      if (!mounted) return;
      await openPdfInApp(context, Uint8List.fromList(bytes));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('تعذر فتح الملف'))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CardBox(
      onTap: _busy ? null : _open,
      child: Row(
        children: [
          Icon(Icons.picture_as_pdf, color: Theme2.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(widget.title,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ),
          _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(Icons.visibility_outlined, size: 18, color: Theme2.muted),
        ],
      ),
    );
  }
}

/// «نسبة التقدّم» as a small ring on the course picture: the number inside a
/// white disc so it stays readable over any photo, with the arc drawn round it.
class _ProgressRing extends StatelessWidget {
  const _ProgressRing({required this.value, required this.label});

  final double value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: Theme2.card,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: Color(0x1A000000), blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 36,
            height: 36,
            child: CircularProgressIndicator(
              value: value,
              strokeWidth: 3,
              backgroundColor: Theme2.border,
              valueColor: AlwaysStoppedAnimation<Color>(Theme2.primary),
            ),
          ),
          Text(label,
              style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  color: Theme2.primary)),
        ],
      ),
    );
  }
}
