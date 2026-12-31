import 'package:flutter/material.dart';

import '../api.dart';
import '../session.dart';
import '../ui.dart';
import '../widgets/course_card.dart';
import 'books.dart';
import 'catalog.dart';
import 'exams.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

/// «بحث» — the same logic the platform uses: filter the public catalogue
/// (title + description) on the device, exactly like the search box inside
/// /courses. Nothing goes to /api/student/search.
class SearchView extends StatefulWidget {
  const SearchView({super.key});

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  final _q = TextEditingController();
  List<Map<String, dynamic>> _courses = [];
  /// The student's own exams and the platform's books, so one search finds
  /// everything (Ali, 30 Dec, proposal 3).
  List<Map<String, dynamic>> _exams = [];
  List<Map<String, dynamic>> _books = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await Api.publicGet('/api/public/courses');
      // The other two lists are optional: a failure leaves their section out.
      var exams = <Map<String, dynamic>>[];
      var books = <Map<String, dynamic>>[];
      try {
        final e = await Api.get('/api/student/exams');
        exams = listOf(e['exams']).map(mapOf).toList();
      } catch (_) {}
      try {
        final h = await Api.publicGet('/api/public/home');
        books = listOf(h['products'])
            .map(mapOf)
            .where((p) => p['active'] != false)
            .toList();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        // Ali (30 Dec): the grade decides the account, so another grade's
        // courses never show up in search.
        final my = strOf((Session.i.user ?? const <String, dynamic>{})['yearId']);
        _courses = listOf(d['courses'])
            .map(mapOf)
            .where((c) => c['active'] != false)
            .where((c) {
          final cy = strOf(c['yearId']);
          return cy.isEmpty || my.isEmpty || cy == my;
        }).toList();
        _exams = exams;
        _books = books;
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

  String get _q2 => _q.text.trim().toLowerCase();

  List<Map<String, dynamic>> get _results {
    final q = _q2;
    if (q.isEmpty) return const [];
    return _courses.where((c) {
      final hay = '${strOf(c['title'])} ${strOf(c['description'])}';
      return hay.toLowerCase().contains(q);
    }).toList();
  }

  List<Map<String, dynamic>> get _examResults {
    final q = _q2;
    if (q.isEmpty) return const [];
    return _exams
        .where((e) => strOf(e['title']).toLowerCase().contains(q))
        .toList();
  }

  List<Map<String, dynamic>> get _bookResults {
    final q = _q2;
    if (q.isEmpty) return const [];
    return _books
        .where((b) =>
            '${strOf(b['title'])} ${strOf(b['description'])}'
                .toLowerCase()
                .contains(q))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return ShellScaffold(
      title: tr('بحث'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          TextField(
            enableInteractiveSelection: false,
            controller: _q,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              hintText: tr('اسم كورس…'),
              prefixIcon: const Icon(Icons.search, size: 20),
              filled: true,
              fillColor: Theme2.card,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Theme2.border)),
            ),
          ),
          const SizedBox(height: 14),
          if (_loading)
            const LoadingBox()
          else if (_error != null)
            MessageView(
                title: tr('مش قادر أحمّل الكورسات'),
                detail: _error,
                actionTitle: tr('جرب تاني'),
                onAction: _load)
          else if (_q.text.trim().isEmpty)
            MessageView(
                icon: '🔍',
                title: tr('ابحث في الكورسات'),
                detail: tr('اكتب اسم كورس وهتلاقيه هنا.'))
          else if (results.isEmpty &&
              _examResults.isEmpty &&
              _bookResults.isEmpty)
            MessageView(
                icon: '🔍', title: tr('مفيش نتايج'), detail: tr('جرب كلمة تانية.'))
          else ...[
            if (_examResults.isNotEmpty) ...[
              SectionTitle(tr('امتحانات (${_examResults.length})')),
              const SizedBox(height: 8),
              for (final e in _examResults)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: CardBox(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => ExamRouteView(
                              examId: strOf(e['id']),
                              kind: strOf(e['kind']).isEmpty
                                  ? 'electronic'
                                  : strOf(e['kind']),
                              title: strOf(e['title']),
                            ))),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              color: Theme2.softBrand,
                              borderRadius: BorderRadius.circular(12)),
                          child: Icon(Icons.fact_check,
                              size: 19, color: Theme2.primary),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(strOf(e['title']),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w700)),
                        ),
                        Icon(Icons.chevron_left,
                            size: 17, color: Theme2.muted),
                      ],
                    ),
                  ),
                ),
            ],
            if (_bookResults.isNotEmpty) ...[
              SectionTitle(tr('كتب وملازم (${_bookResults.length})')),
              const SizedBox(height: 8),
              for (final b in _bookResults)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: CardBox(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const BooksView())),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              color: Theme2.softBrand,
                              borderRadius: BorderRadius.circular(12)),
                          child: Icon(Icons.menu_book,
                              size: 19, color: Theme2.primary),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(strOf(b['title']),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700)),
                              if (strOf(b['description']).isNotEmpty)
                                Text(strOf(b['description']),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 11.5, color: Theme2.muted)),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_left,
                            size: 17, color: Theme2.muted),
                      ],
                    ),
                  ),
                ),
            ],
            if (_results.isNotEmpty) ...[
              SectionTitle(tr('كورسات (${_results.length})')),
              const SizedBox(height: 8),
            ],
            for (final c in results)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: CardBox(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => CatalogCourseView(course: c))),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 117,
                        child: MasarCourseCard(
                            course: c,
                            cacheWidth: 360,
                            showButtons: false),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(strOf(c['title']),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Theme2.navy)),
                            if (strOf(c['description']).isNotEmpty)
                              Text(strOf(c['description']),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 11.5, color: Theme2.muted)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_left,
                          size: 17, color: Theme2.muted),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
