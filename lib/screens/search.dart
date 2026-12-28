import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import '../widgets/course_card.dart';
import 'catalog.dart';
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
      if (!mounted) return;
      setState(() {
        _courses = listOf(d['courses'])
            .map(mapOf)
            .where((c) => c['active'] != false)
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

  List<Map<String, dynamic>> get _results {
    final q = _q.text.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return _courses.where((c) {
      final hay = '${strOf(c['title'])} ${strOf(c['description'])}';
      return hay.toLowerCase().contains(q);
    }).toList();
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
          else if (results.isEmpty)
            MessageView(
                icon: '🔍', title: tr('مفيش نتايج'), detail: tr('جرب كلمة تانية.'))
          else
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
                        child: MasarCourseCard(course: c, cacheWidth: 360),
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
      ),
    );
  }
}
