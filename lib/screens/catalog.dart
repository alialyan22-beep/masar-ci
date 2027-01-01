import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart' show openWhatsApp;
import '../platform.dart';
import '../session.dart';
import '../ui.dart';
import 'books.dart';
import 'contact.dart';
import 'courses.dart' show CourseDetailView, coursesRevision;
import '../widgets/course_card.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

/// Ali's rule: no price is ever shown inside the app, on any platform. The
/// API payload is untouched; only the display is off.
bool get showCoursePrices => false;

/// No price text anywhere in the app.
String priceLabel(dynamic price, dynamic isFree) => '';

/// The price line, or nothing at all on iOS.
class CoursePrice extends StatelessWidget {
  const CoursePrice(this.price,
      {super.key, this.isFree, this.style = const TextStyle(fontSize: 13)});
  final dynamic price;
  final dynamic isFree;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final label = priceLabel(price, isFree);
    if (label.isEmpty) return const SizedBox.shrink();
    return Text(label, style: style);
  }
}

/// A course belongs to the student when it carries no grade at all or carries
/// his own grade. Ali (1 Jan): KG1/KG2 shows to its own students only - the
/// same rule everywhere, «كورساتي» and «الكورسات المجانية» included.
bool inMyGrade(Map<String, dynamic> c) {
  // Ali (1 Jan): a KG course is open to every grade; every other course only
  // to its own grade.
  if (isKgCourse(c)) return true;
  final cy = strOf(c['yearId']);
  final my = strOf((Session.i.user ?? const <String, dynamic>{})['yearId']);
  if (cy.isEmpty || my.isEmpty) return true;
  return cy == my;
}

/// A KG course (`gradeName` / `yearName` says so), which is open to everyone.
bool isKgCourse(Map<String, dynamic> c) {
  final n = '${strOf(c['gradeName'])} ${strOf(c['yearName'])}'.toUpperCase();
  return n.contains('KG');
}

/// The grade the platform prints for a course, for the message a student sees
/// when a free course belongs to another grade.
String courseGradeLabel(Map<String, dynamic> c) {
  final n = strOf(c['gradeName']).trim();
  if (n.isNotEmpty) return n;
  return strOf(c['yearName']).trim();
}

/// Ali (1 Jan): a free course opens its content at once - no data page and no
/// «اسأل عن الاشتراك». The platform's own free-enrol joins in one call
/// (POST /api/student/free-enroll) and the course opens straight after it.
/// A free course, from the platform's own answer: the neutral `paid` flag it
/// sends (false = free, on every platform), `isFree`, or a price of zero.
bool courseIsFree(Map<String, dynamic> c) =>
    boolOf(c['paid']) == false ||
    boolOf(c['isFree']) == true ||
    (numOf(c['price']) ?? 0) <= 0;

bool courseEnrolled(Map<String, dynamic> c) => boolOf(c['enrolled']) == true;

Route<void> courseRoute(Map<String, dynamic> c) {
  if (courseEnrolled(c)) {
    return MaterialPageRoute(
        builder: (_) => CourseDetailView(
            courseId: strOf(c['id']), title: strOf(c['title'])));
  }
  if (courseIsFree(c)) {
    // Ali (1 Jan): a free course opens for its own grade only. Another grade's
    // free course says so plainly instead of opening.
    if (!inMyGrade(c)) {
      return MaterialPageRoute(builder: (_) => WrongGradeView(course: c));
    }
    return MaterialPageRoute(builder: (_) => FreeCourseOpenView(course: c));
  }
  return MaterialPageRoute(builder: (_) => CatalogCourseView(course: c));
}

void openCourse(BuildContext context, Map<String, dynamic> c) =>
    Navigator.of(context).push(courseRoute(c));

/// A free course that belongs to another grade: one plain sentence, nothing
/// to press, no way in (Ali, 1 Jan).
class WrongGradeView extends StatelessWidget {
  const WrongGradeView({super.key, required this.course});
  final Map<String, dynamic> course;

  @override
  Widget build(BuildContext context) {
    final grade = courseGradeLabel(course);
    return ShellScaffold(
      title: strOf(course['title']),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: MessageView(
          title: tr('الكورس ده لجريد تاني'),
          detail: grade.isEmpty
              ? tr('الكورس المجاني متاح لجريده بس.')
              : tr('الكورس المجاني ده متاح لجريد $grade بس.'),
        ),
      ),
    );
  }
}

/// A free course the student has not joined yet: it joins and opens the
/// content itself, so the student never lands on a data page for a free
/// course (Ali, 1 Jan).
class FreeCourseOpenView extends StatefulWidget {
  const FreeCourseOpenView({super.key, required this.course});
  final Map<String, dynamic> course;

  @override
  State<FreeCourseOpenView> createState() => _FreeCourseOpenViewState();
}

class _FreeCourseOpenViewState extends State<FreeCourseOpenView> {
  bool _enrolled = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _join();
  }

  Future<void> _join() async {
    try {
      await Api.post(
          '/api/student/free-enroll', {'courseId': strOf(widget.course['id'])});
      coursesRevision.value++;
      if (!mounted) return;
      setState(() => _enrolled = true);
    } on ApiException catch (e) {
      if (!mounted) return;
      // The platform answers 400 «أنت مشترك بالفعل في هذه الدورة» for a course
      // the student is already in. That is not a failure: the course opens
      // (Ali, 1 Jan: a free course said «مش قادر أفتح الكورس» while the
      // student was already enrolled).
      final already = e.status == 400 ||
          e.status == 409 ||
          e.message.contains('مشترك بالفعل');
      if (already) {
        coursesRevision.value++;
        setState(() => _enrolled = true);
        return;
      }
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = tr('مش قادر أفتح الكورس دلوقتي'));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_enrolled) {
      return CourseDetailView(
          courseId: strOf(widget.course['id']),
          title: strOf(widget.course['title']));
    }
    return ShellScaffold(
      title: strOf(widget.course['title']),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: _error == null
            ? const LoadingBox()
            : MessageView(
                title: tr('مش قادر أفتح الكورس'),
                detail: _error,
                actionTitle: tr('تواصل مع الدعم'),
                actionIcon: Icons.support_agent,
                onAction: openWhatsApp,
              ),
      ),
    );
  }
}

class CatalogView extends StatefulWidget {
  const CatalogView({super.key, this.startFree = false});

  /// Open on the «الكورسات المجانية» branch straight away (the row Ali asked
  /// for in «حسابي»).
  final bool startFree;

  @override
  State<CatalogView> createState() => _CatalogViewState();
}

class _CatalogViewState extends State<CatalogView> {
  List<dynamic> _courses = [];
  List<dynamic> _categories = [];
  List<dynamic> _years = [];
  List<dynamic> _subjects = [];
  bool _loading = true;
  String? _error;
  String _query = '';
  String _branch = '';
  String _year = '';
  String _subject = '';
  final Map<String, GlobalKey> _chipKeys = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        Api.publicGet('/api/public/courses'),
        Api.publicGet('/api/public/lookups'),
      ]);
      if (!mounted) return;
      final courses = listOf(results[0]['courses'])
          .map(mapOf)
          .where((c) => c['active'] != false)
          .toList();
      final cats = listOf(results[1]['categories']).map(mapOf).toList();
      final yrs = listOf(results[1]['years']).map(mapOf).toList();
      final subs = listOf(results[1]['subjects']).map(mapOf).toList()
        ..sort((a, b) =>
            (numOf(a['order']) ?? 0).compareTo(numOf(b['order']) ?? 0));
      cats.sort(
          (a, b) => (numOf(a['order']) ?? 0).compareTo(numOf(b['order']) ?? 0));
      setState(() {
        _courses = courses;
        _categories = cats;
        _years = yrs;
        _subjects = subs;
        if (_branch.isEmpty && cats.isNotEmpty) {
          _branch = strOf(cats.first['id']);
        }
        if (widget.startFree && _branch.isEmpty) {
          for (final c in cats) {
            if (_isFreeBranch(c)) {
              _branch = strOf(c['id']);
              break;
            }
          }
        }
        _loading = false;
      });
      if (widget.startFree) _revealBranch();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : tr('مش قادر أحمّل الكورسات');
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> get _searched {
    final q = _query.trim();
    if (q.isEmpty) return const [];
    return _courses.map(mapOf).where((c) {
      if (!_matchYear(c)) return false;
      // «المادة», the platform's own filter (lookups.subjects -> course
      // subjectId), applied exactly like the year one.
      if (_subject.isNotEmpty && strOf(c['subjectId']) != _subject)
        return false;
      final hay = '${strOf(c['title'])} ${strOf(c['description'])}';
      return hay.toLowerCase().contains(q.toLowerCase());
    }).toList();
  }

  /// The platform's «الكورسات المجانية» listing is by price, not by the
  /// course's own branch: a free course shows there even when it sits in
  /// another branch (the KG course does). Every other branch is the course's
  /// categoryId, exactly like the platform.
  bool _isFreeBranch(Map<String, dynamic> cat) =>
      strOf(cat['name']).replaceAll(tr('ـ'), '').contains(tr('مجان'));

  Map<String, dynamic> _category(String id) =>
      _categories.firstWhere((c) => strOf(c['id']) == id,
          orElse: () => <String, dynamic>{});

  List<Map<String, dynamic>> _coursesIn(String categoryId) {
    final cat = _category(categoryId);
    final freeBranch = cat.isNotEmpty && _isFreeBranch(cat);
    return _courses.map(mapOf).where((c) {
      if (!_matchYear(c)) return false;
      if (strOf(c['categoryId']) == categoryId) return true;
      if (freeBranch) {
        return boolOf(c['isFree']) == true || (numOf(c['price']) ?? 0) <= 0;
      }
      return false;
    }).toList();
  }

  /// Bring the open branch into view: with seven branches the row scrolls,
  /// and opening «كورساتي المجانية» onto a chip nobody can see would leave the
  /// student without a highlighted tab.
  void _revealBranch() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _chipKeys[_branch]?.currentContext;
      if (ctx == null || !mounted) return;
      final box = ctx.findRenderObject();
      final scrollable = Scrollable.maybeOf(ctx);
      if (box != null && scrollable != null) {
        scrollable.position.ensureVisible(box,
            alignment: 0.5, duration: const Duration(milliseconds: 250));
      }
    });
  }

  /// Ali (30 Dec): the grade decides the account. A course that carries a
  /// grade other than the student's is never listed, and only a course with no
  /// grade at all is open to everyone.
  /// A wording the platform controls (app.texts), with the app's own as the
  /// fallback.
  String _t(String key, String fallback) {
    final v = strOf(Api.appTexts[key]).trim();
    return v.isEmpty ? fallback : v;
  }

  bool _matchYear(Map<String, dynamic> c) {
    final cy = strOf(c['yearId']);
    final my = strOf((Session.i.user ?? const <String, dynamic>{})['yearId']);
    if (cy.isNotEmpty && my.isNotEmpty && cy != my) return false;
    if (_year.isNotEmpty && cy.isNotEmpty && cy != _year) return false;
    return true;
  }

  /// The years of the branch that is open; every year when «الكل» is on.
  /// The platform filters its year chips by the chosen category the same way
  /// (app-alielian.com: #hy is drawn from years where categoryId === cid).
  List<Map<String, dynamic>> get _yearsForBranch {
    // Only the student's own grade is offered: the account is one grade.
    final my = strOf((Session.i.user ?? const <String, dynamic>{})['yearId']);
    final all = _years
        .map(mapOf)
        .where((y) => my.isEmpty || strOf(y['id']) == my)
        .toList();
    if (_branch.isEmpty) return all;
    // The free branch gathers courses from every category, so it offers every
    // year rather than the years of one category.
    final cat = _category(_branch);
    if (cat.isNotEmpty && _isFreeBranch(cat)) return all;
    return all.where((y) => strOf(y['categoryId']) == _branch).toList();
  }

  /// The year filter: one small dropdown, so the year names never read as a
  /// second row of branch tabs (the platform keeps them in a dropdown too).
  Widget _yearTabs() {
    final years = _yearsForBranch;
    if (years.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        Text(tr('السنة الدراسية'),
            style: TextStyle(fontSize: 12, color: Theme2.muted)),
        const SizedBox(width: 8),
        Expanded(
          // Tapping the field opens a sheet with the platform's own options, so
          // the list never covers the courses underneath (Ali, 31 Dec).
          child: InkWell(
            onTap: () => _pickYearOption(),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Theme2.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Theme2.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _currentYear(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13,
                          color: Theme2.text),
                    ),
                  ),
                  const Icon(Icons.expand_more, size: 18),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// «المادة»: the platform's second filter, drawn from lookups.subjects and
  /// offering only the subjects the courses in this branch actually carry.
  Widget _subjectTabs() {
    final ids = <String>{
      for (final c in _branch.isEmpty ? _courses : _coursesIn(_branch))
        if (strOf(mapOf(c)['subjectId']).isNotEmpty)
          strOf(mapOf(c)['subjectId'])
    };
    final subs = _subjects.where((s) => ids.contains(strOf(s['id']))).toList();
    if (subs.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        Text(tr('المادة'), style: TextStyle(fontSize: 12, color: Theme2.muted)),
        const SizedBox(width: 8),
        Expanded(
          // Tapping the field opens a sheet with the platform's own options, so
          // the list never covers the courses underneath (Ali, 31 Dec).
          child: InkWell(
            onTap: () => _pickSubjectOption(),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Theme2.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Theme2.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _currentSubject(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13,
                          color: Theme2.text),
                    ),
                  ),
                  const Icon(Icons.expand_more, size: 18),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _currentYear() {
    if (_year.isEmpty) return tr('كل السنوات');
    for (final y in _years) {
      if (strOf(y['id']) == _year) return strOf(y['name']);
    }
    return tr('كل السنوات');
  }

  String _currentSubject() {
    if (_subject.isEmpty) return tr('كل المواد');
    for (final y in _subjects) {
      if (strOf(y['id']) == _subject) return strOf(y['name']);
    }
    return tr('كل المواد');
  }

  /// A list of the platform's own values under the field, the current one
  /// ticked. It closes as soon as one is picked.
  Future<void> _pickOption({
    required String title,
    required List<Map<String, dynamic>> options,
    required String current,
    required void Function(String) onPick,
  }) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme2.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Theme2.text)),
                  ),
                  Icon(Icons.close, size: 18, color: Theme2.muted),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final o in options)
                      InkWell(
                        onTap: () => Navigator.of(ctx).pop(strOf(o['id'])),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 13),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(strOf(o['name']),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: strOf(o['id']) == current
                                            ? FontWeight.w800
                                            : FontWeight.w500,
                                        color: Theme2.text)),
                              ),
                              if (strOf(o['id']) == current)
                                Icon(Icons.check,
                                    size: 18, color: Theme2.primary),
                            ],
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
    if (picked != null) onPick(picked);
  }

  Future<void> _pickYearOption() async {
    final years = _yearsForBranch.map(mapOf).toList();
    await _pickOption(
      title: tr('السنة الدراسية'),
      options: [
        {'id': '', 'name': tr('كل السنوات')},
        ...years,
      ],
      current: _year,
      onPick: (v) => setState(() => _year = v),
    );
  }

  Future<void> _pickSubjectOption() async {
    final ids = <String>{
      for (final c in _branch.isEmpty ? _courses : _coursesIn(_branch))
        if (strOf(mapOf(c)['subjectId']).isNotEmpty)
          strOf(mapOf(c)['subjectId'])
    };
    final subs = _subjects
        .map(mapOf)
        .where((s) => ids.contains(strOf(s['id'])))
        .toList();
    await _pickOption(
      title: tr('المادة'),
      options: [
        {'id': '', 'name': tr('كل المواد')},
        ...subs,
      ],
      current: _subject,
      onPick: (v) => setState(() => _subject = v),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('الكورسات'),
      child: RefreshIndicator(
        color: Theme2.primary,
        onRefresh: _load,
        child: LayoutBuilder(builder: (context, box) {
          // The page fills the window next to the rail on a desktop window,
          // the way the books page does (Ali, 1 Jan: «مفيش فراغ»).
          final column = desktopContentWidth(context);
          final side =
              box.maxWidth > column ? (box.maxWidth - column) / 2 : 16.0;
          return ListView(
            padding: EdgeInsets.fromLTRB(side, 16, side, 140),
            children: [
              if (_loading)
                const LoadingBox()
              else if (_error != null)
                MessageView(
                  title: tr('مش قادر أحمّل الكورسات'),
                  detail: _error,
                  actionTitle: tr('جرب تاني'),
                  onAction: _load,
                )
              else ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
                  decoration: BoxDecoration(
                    gradient: Theme2.heroGradient,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_t('coursesTitle', tr('استكشف الكورسات التعليمية')),
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: Colors.white)),
                      SizedBox(height: 4),
                      Text(
                          _t('coursesSubtitle',
                              tr('اختار الكورس اللي يناسبك وابدأ من أول درس.')),
                          style: TextStyle(
                              fontSize: 12.5, color: Color(0xE6FFFFFF))),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Theme2.card,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search, size: 18, color: Theme2.muted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          enableInteractiveSelection: false,
                          onChanged: (v) => setState(() => _query = v),
                          decoration: InputDecoration(
                            hintText: tr('بحث بالاسم'),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _branchTabs(),
                const SizedBox(height: 8),
                _yearTabs(),
                const SizedBox(height: 8),
                _subjectTabs(),
                const SizedBox(height: 12),
                if (_query.trim().isNotEmpty)
                  if (_searched.isEmpty)
                    MessageView(
                      icon: '🔍',
                      title: tr('مفيش كورسات بالبحث ده'),
                      detail: tr('جرب كلمة تانية.'),
                    )
                  else if (kIsDesktop)
                    cardColumns([
                      for (final c in _searched)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _courseRow(c),
                        ),
                    ])
                  else
                    for (final c in _searched)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _courseRow(c),
                      )
                else if (_branch.isNotEmpty) ...[
                  if (_coursesIn(_branch).isEmpty)
                    MessageView(
                      icon: '📚',
                      title: tr('مفيش كورسات'),
                      detail: tr('لسه مفيش كورسات في الفرع ده.'),
                    )
                  else if (kIsDesktop)
                    cardColumns([
                      for (final c in _coursesIn(_branch))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _courseRow(c),
                        ),
                    ])
                  else
                    for (final c in _coursesIn(_branch))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _courseRow(c),
                      ),
                  const SizedBox(height: 6),
                  _booksCard(),
                ] else ...[
                  for (final cat in _categories)
                    if (!_isFreeBranch(cat) &&
                        _coursesIn(strOf(cat['id'])).isNotEmpty)
                      _categorySection(cat),
                  const SizedBox(height: 6),
                  _booksCard(),
                ],
              ],
            ],
          );
        }),
      ),
    );
  }

  /// Branch tabs: النيل / IGCSE / البكالوريا / American Diploma …
  /// Picking one lists every course the platform has in that branch,
  /// whether the student is enrolled or not.
  Widget _branchTabs() {
    // Every branch the platform has gets a tab, even before it has courses,
    // so the row does not change shape when a branch is filled later.
    final branches = [for (final c in _categories) c];
    return SizedBox(
      height: 38,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final c in branches)
              _branchChip(strOf(c['id']), strOf(c['name'])),
          ],
        ),
      ),
    );
  }

  Widget _branchChip(String id, String label) {
    final selected = _branch == id;
    return Padding(
      key: ValueKey('branch-$id'),
      padding: const EdgeInsets.only(left: 8),
      child: Builder(
        key: _chipKeys.putIfAbsent(id, () => GlobalKey()),
        builder: (chipContext) => InkWell(
          onTap: () => setState(() {
            _branch = id;
            if (id.isNotEmpty && _year.isNotEmpty) {
              final ok = _years.map(mapOf).any((y) =>
                  strOf(y['id']) == _year && strOf(y['categoryId']) == id);
              if (!ok) _year = '';
            }
          }),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? Theme2.primary : Theme2.card,
              borderRadius: BorderRadius.circular(20),
              border:
                  Border.all(color: selected ? Theme2.primary : Theme2.border),
            ),
            child: Text(label,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : Theme2.text)),
          ),
        ),
      ),
    );
  }

  Widget _categorySection(Map<String, dynamic> cat) {
    final items = _coursesIn(strOf(cat['id']));
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => CategoryCoursesView(
                  category: strOf(cat['name']),
                  courses: items,
                ),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.chevron_left, size: 16, color: Theme2.muted),
                Text(tr('${items.length} كورس'),
                    style: TextStyle(fontSize: 12, color: Theme2.muted)),
                const Spacer(),
                Text(strOf(cat['name']),
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  for (final c in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _rowCard(c),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowCard(Map<String, dynamic> c) {
    return MasarCourseTile(
      course: c,
      onTap: () => openCourse(context, c),
      info: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (strOf(c['description']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(strOf(c['description']),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: Theme2.muted)),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: CoursePrice(c['price'],
                isFree: c['isFree'],
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _courseRow(Map<String, dynamic> c) {
    return MasarCourseTile(
      course: c,
      onTap: () => openCourse(context, c),
      info: CoursePrice(c['price'],
          isFree: c['isFree'],
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
    );
  }

  Widget _booksCard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(tr('الكتب والملازم')),
        CardBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('الكتب والملازم جوه التطبيق'),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text(
                  kIsIOS
                      ? tr(
                          'شوف أغلفة الكتب والملازم وتفاصيلها هنا. للاستفسار عن توفر الكتب، كلّم الدعم.')
                      : tr(
                          'شوف أغلفة الكتب والملازم وتفاصيلها هنا، ولو محتاج حاجة كلّمنا.'),
                  style: TextStyle(fontSize: 12, color: Theme2.muted)),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const BooksView())),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme2.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(tr('افتح الكتب والملازم'),
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ContactView())),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme2.primary,
                    side: BorderSide(color: Theme2.primary),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(tr('تواصل معنا'),
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class CategoryCoursesView extends StatelessWidget {
  const CategoryCoursesView(
      {super.key, required this.category, required this.courses});
  final String category;
  final List<Map<String, dynamic>> courses;

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: category,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: courses.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) {
          final c = courses[i];
          return MasarCourseTile(
            course: c,
            onTap: () => openCourse(context, c),
            info: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (strOf(c['description']).isNotEmpty)
                  Text(strOf(c['description']),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: Theme2.muted)),
                CoursePrice(c['price'],
                    isFree: c['isFree'],
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class CatalogCourseView extends StatefulWidget {
  const CatalogCourseView({super.key, required this.course});
  final Map<String, dynamic> course;

  @override
  State<CatalogCourseView> createState() => _CatalogCourseViewState();
}

class _CatalogCourseViewState extends State<CatalogCourseView> {
  bool _busy = false;
  bool _enrolled = false;

  Map<String, dynamic> get course => widget.course;

  bool get _isFree =>
      boolOf(course['isFree']) == true || (intOf(course['price']) ?? -1) == 0;

  /// The platform only lets a student join by itself when the course is open
  /// for free enrolment (`freeOpen`). Ali (1 Jan): no button that the platform
  /// will refuse — when it is closed the free course asks on WhatsApp instead.
  bool get _freeOpen => boolOf(course['freeOpen']) == true;

  /// The platform lets a student join a free course in one tap
  /// (POST /api/student/free-enroll). Paid courses are not sold in the app.
  Future<void> _enrollFree() async {
    setState(() => _busy = true);
    try {
      await Api.post(
          '/api/student/free-enroll', {'courseId': strOf(course['id'])});
      if (!mounted) return;
      setState(() => _enrolled = true);
      // «كورساتي» is a live tab: bump the revision so it reloads and shows the
      // course the moment the student goes back to it.
      coursesRevision.value++;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('تم تسجيلك في الكورس، هتلاقيه في كورساتي'))));
      _openCourse();
    } on ApiException catch (e) {
      // «أنت مشترك بالفعل» is the platform saying the student is already in,
      // which is not a failure (Ali, 1 Jan).
      if (e.status == 400 ||
          e.status == 409 ||
          e.message.contains('مشترك بالفعل')) {
        if (!mounted) return;
        coursesRevision.value++;
        setState(() => _enrolled = true);
        _openCourse();
        return;
      }
      if (mounted) {
        final msg = e.message.trim();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(msg.isEmpty
                ? tr('مش قادر أسجلك في الكورس دلوقتي، جرب تاني بعد شوية')
                : msg)));
      }
    } catch (e) {
      // Ali (30 Dec): a sentence the student understands, not the raw error.
      if (mounted) {
        final msg = e is ApiException ? e.message.trim() : '';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(msg.isEmpty
                ? tr('مش قادر أسجلك في الكورس دلوقتي، جرب تاني بعد شوية')
                : msg)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openCourse() {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => CourseDetailView(
            courseId: strOf(course['id']), title: strOf(course['title']))));
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: strOf(course['title']),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          MasarCourseCard(course: course, cacheWidth: 720),
          const SizedBox(height: 14),
          Text(strOf(course['title']),
              style:
                  const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          if (strOf(course['description']).isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(strOf(course['description']),
                style:
                    TextStyle(fontSize: 14, color: Theme2.muted, height: 1.8)),
          ],
          const SizedBox(height: 12),
          CoursePrice(course['price'],
              isFree: course['isFree'],
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Theme2.primary)),
          const SizedBox(height: 14),
          if (_enrolled || boolOf(course['enrolled']) == true)
            PrimaryButton(tr('افتح الكورس'), onTap: _openCourse)
          else if (_isFree && _freeOpen)
            PrimaryButton(
                _busy
                    ? '...'
                    : (kIsIOS ? tr('سجّل مجاناً') : tr('اشترك مجاناً')),
                onTap: _busy ? null : _enrollFree)
          else
            // Ali (30 Dec): the one approved wording for a paid course is
            // «اسأل عن الاشتراك» — no buy, pay or payment link anywhere.
            PrimaryButton(tr('اسأل عن الاشتراك'), onTap: openWhatsApp),
          const SizedBox(height: 10),
          Text(
              _isFree && _freeOpen && !_enrolled
                  ? (kIsIOS
                      ? tr(
                          'الكورس مجاني — التسجيل بيتم من هنا وبيظهر فوراً في كورساتي.')
                      : tr(
                          'الكورس مجاني — الاشتراك بيتم من هنا وبيظهر فوراً في كورساتي.'))
                  : kIsIOS
                      ? tr('الكورس ده مش متاح على حسابك.')
                      : tr('للاشتراك كلّمنا من داخل التطبيق.'),
              style: TextStyle(fontSize: 11, color: Theme2.muted)),
        ],
      ),
    );
  }
}

/// «الكورسات المجانية» — exactly the courses whose price is zero on the
/// platform, nothing else. Opens from the side menu.
class FreeCoursesView extends StatefulWidget {
  const FreeCoursesView({super.key});

  @override
  State<FreeCoursesView> createState() => _FreeCoursesViewState();
}

class _FreeCoursesViewState extends State<FreeCoursesView> {
  List<Map<String, dynamic>> _courses = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await Api.publicGet('/api/public/courses');
      if (!mounted) return;
      setState(() {
        _courses = listOf(d['courses'])
            .map(mapOf)
            .where((c) => c['active'] != false)
            .where((c) =>
                boolOf(c['isFree']) == true || (numOf(c['price']) ?? 0) <= 0)
            // Ali (1 Jan): the page says "every free course on the platform",
            // so it shows all of them - no grade filter.
            .toList();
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

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('الكورسات المجانية'),
      child: RefreshIndicator(
        color: Theme2.primary,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
          children: [
            PageHeader(
              icon: '\u{1F381}',
              title: tr('الكورسات المجانية'),
              subtitle: kIsIOS
                  ? tr('كل الكورسات المجانية على المنصة')
                  : tr('كل الكورسات اللي سعرها صفر على المنصة'),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const LoadingBox()
            else if (_error != null)
              MessageView(
                title: tr('مش قادر أحمّل الكورسات'),
                detail: _error,
                actionTitle: tr('جرب تاني'),
                onAction: _load,
              )
            else if (_courses.isEmpty)
              MessageView(
                icon: '🎁',
                title: tr('مفيش كورسات مجانية دلوقتي'),
                detail: tr('لما ينزل كورس مجاني هتلاقيه هنا.'),
              )
            else if (kIsDesktop)
              // Ali (1 Jan): three free courses to a row, not one card stretched
              // across the whole window.
              cardColumns([
                for (final c in _courses)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: MasarCourseCard(
                      course: c,
                      // Every free course on the platform is listed; one that
                      // belongs to another grade is shown shut (Ali, 1 Jan).
                      locked: !inMyGrade(c),
                      // Every card in the row uses the same ratio, so no card
                      // is taller than its neighbours and none loses its title
                      // and buttons - and nothing inside the picture is cut
                      // (Ali, 2 Jan).
                      forceRatio: 3 / 2,
                      onDetails: () => openCourse(context, c),
                      onPrimary: () => openCourse(context, c),
                    ),
                  ),
              ])
            else
              for (final c in _courses)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: MasarCourseTile(
                    course: c,
                    onTap: () => openCourse(context, c),
                    info: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Theme2.softOk,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Theme2.softOk),
                      ),
                      child: Text(tr('مجاني'),
                          style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Theme2.ok)),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
