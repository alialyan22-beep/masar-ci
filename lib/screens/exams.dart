import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:confetti/confetti.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';

import '../api.dart';
import '../session.dart';
import '../widgets/search_box.dart';
import '../ui.dart';
import '../platform.dart';
import 'courses.dart' show VideoBox;
import 'pdf_view.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

class ExamsView extends StatefulWidget {
  const ExamsView({super.key});

  @override
  State<ExamsView> createState() => _ExamsViewState();
}

class _ExamsViewState extends State<ExamsView> {
  List<dynamic> _exams = [];

  /// The student's own category («النيـــل» …), the first chip on every card.
  String _category = '';

  /// «بحث» inside the app: filters the exams by name.
  String _q = '';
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
      final r = await Api.get('/api/student/exams');
      var category = _category;
      try {
        final l = await Api.publicGet('/api/public/lookups');
        final mine = strOf((Session.i.user ?? const {})['categoryId']);
        for (final c in listOf(l['categories'])) {
          final m = mapOf(c);
          if (strOf(m['id']) == mine) category = strOf(m['name']);
        }
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _exams = listOf(r['exams']);
        _category = category;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : tr('مش قادر أحمّل الامتحانات');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        color: Theme2.primary,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 190),
          children: [
            PageHeader(
              glyph: Icons.assignment_outlined,
              title: tr('امتحاناتي'),
              subtitle: tr('الامتحانات والدرجات والإجابات'),
            ),
            const SizedBox(height: 12),
            SearchBox(
              hint: tr('دوّر على امتحان'),
              onChanged: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const LoadingBox()
            else if (_error != null)
              MessageView(
                title: tr('مش قادر أحمّل الامتحانات'),
                detail: _error,
                actionTitle: tr('جرب تاني'),
                onAction: _load,
              )
            else if (_shownExams.isEmpty)
              MessageView(
                icon: '📝',
                title: tr('مفيش امتحانات متاحة'),
                detail: tr('أول ما يبقى فيه امتحان لصفك هتلاقيه هنا.'),
              )
            else
              cardColumns([
                for (final item in _shownExams) _examCard(mapOf(item)),
              ]),
          ],
        ),
      ),
    );
  }

  /// What the search field leaves on screen.
  List<dynamic> get _shownExams {
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return _exams;
    return _exams.where((e) {
      final m = mapOf(e);
      final hay = [
        strOf(m['title']),
        strOf(m['courseTitle']),
        strOf(m['kind']),
      ].join(' ').toLowerCase();
      return hay.contains(q);
    }).toList();
  }

  /// Ali's pick (28 Dec): the title, then one row of bordered chips — the
  /// student's category, the grade, the question count, the kind — then the
  /// last result with the attempt beside it, then the button.
  /// The exam's closing date, when the platform sends one.
  DateTime? _deadline(Map<String, dynamic> exam) {
    for (final k in ['endsAt', 'dueAt', 'availableUntil', 'deadline', 'closesAt']) {
      final raw = strOf(exam[k]);
      if (raw.isEmpty) continue;
      final d = DateTime.tryParse(raw);
      if (d != null) return d;
    }
    return null;
  }

  String _untilText(DateTime until) {
    final left = until.difference(DateTime.now());
    if (left.isNegative) return tr('انتهى وقت الامتحان');
    if (left.inDays >= 1) return tr('متبقي ${left.inDays} يوم');
    if (left.inHours >= 1) return tr('متبقي ${left.inHours} ساعة');
    return tr('متبقي ${left.inMinutes} دقيقة');
  }

  Widget _examCard(Map<String, dynamic> exam) {
    final isEssay = strOf(exam['kind']) == 'essay';
    final result = exam['result'] == null ? null : mapOf(exam['result']);
    final essay = exam['essay'] == null ? null : mapOf(exam['essay']);
    final maxAttempts = intOf(exam['maxAttempts']) ?? 0;
    final used = intOf(exam['used']) ?? 0;
    final attempts = listOf(exam['attempts']);
    final exhausted = maxAttempts > 0 && used >= maxAttempts;
    final grade = strOf(exam['category']);
    final count = intOf(exam['count']) ?? 0;
    final minutes = intOf(exam['duration']) ?? 0;
    // A deadline chip appears only when the platform sends one; today's
    // /api/student/exams payload carries no date, so it stays hidden.
    final until = _deadline(exam);
    void open() => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ExamRouteView(
              examId: strOf(exam['id']),
              kind: isEssay ? 'essay' : 'electronic',
              title: strOf(exam['title']),
            ),
          ),
        );
    return CardBox(
      onTap: exhausted ? null : open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strOf(exam['title']),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (_category.isNotEmpty)
                _chip(_category, const Color(0xFF0E7490)),
              if (grade.isNotEmpty) _chip(grade, Theme2.navy),
              if (count > 0) _chip(tr('$count سؤال'), Theme2.muted),
              if (minutes > 0) _chip(tr('$minutes دقيقة'), Theme2.muted),
              if (until != null) _chip(_untilText(until), Theme2.primary),
              _chip(isEssay ? tr('مقالي') : tr('إلكتروني'), Theme2.primary),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (result != null)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.check_circle_outline, size: 15, color: Theme2.ok),
                  const SizedBox(width: 6),
                  Text(
                      tr('آخر نتيجة '
                          '${Fmt.number(numOf(result['score']))}/'
                          '${Fmt.number(numOf(result['outOf']))}'),
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Theme2.ok)),
                ])
              else if (essay != null && boolOf(essay['submitted']) == true)
                Text(
                    boolOf(essay['graded']) == true
                        ? tr('تم التصحيح')
                        : tr('تم التسليم - مستني التصحيح'),
                    style: TextStyle(fontSize: 12, color: Theme2.muted)),
              if (used > 0)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.replay, size: 14, color: Theme2.muted),
                  const SizedBox(width: 4),
                  Text(tr('المحاولة $used'),
                      style: TextStyle(fontSize: 12, color: Theme2.muted)),
                ]),
            ],
          ),
          if (exhausted)
            Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(tr('استنفدت كل المحاولات'),
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Theme2.primary)),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: PrimaryButton(
                  result != null ? tr('إعادة الامتحان') : tr('ابدأ الامتحان'),
                  onTap: open,
                ),
              ),
            ),
          if (attempts.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final a in attempts)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Theme2.cardAlt,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                          tr('المحاولة ${intOf(mapOf(a)['n']) ?? 0}: '
                              '${Fmt.number(numOf(mapOf(a)['score']))}/'
                              '${Fmt.number(numOf(mapOf(a)['outOf']))}'),
                          style: TextStyle(fontSize: 11, color: Theme2.muted)),
                    ),
                ],
              ),
            ),
        ],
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

}

class ExamRouteView extends StatelessWidget {
  const ExamRouteView(
      {super.key,
      required this.examId,
      required this.kind,
      required this.title});
  final String examId;
  final String kind;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return kind == 'essay'
        ? EssayExamView(examId: examId, title: title)
        : ExamRunnerView(examId: examId, title: title);
  }
}

class ExamRunnerView extends StatefulWidget {
  const ExamRunnerView({super.key, required this.examId, this.title});
  final String examId;
  final String? title;

  @override
  State<ExamRunnerView> createState() => _ExamRunnerViewState();
}

class _ExamRunnerViewState extends State<ExamRunnerView> {
  Map<String, dynamic>? _exam;
  bool _loading = true;
  String? _error;
  final Map<int, int> _picks = {};
  final Map<int, List<int>> _multis = {};
  final Map<int, String> _texts = {};
  final Map<int, TextEditingController> _textCtl = {};

  /// The questions the student marked to come back to (Ali, 2 Jan).
  final Set<int> _marked = <int>{};

  /// Answers are kept on the phone as the student goes, so leaving the exam or
  /// losing the connection does not throw them away.
  String get _draftKey => 'masar.exam.draft.${widget.examId}';

  Future<void> _saveDraft() async {
    if (_result != null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _draftKey,
        jsonEncode({
          'i': _index,
          'p': {for (final e in _picks.entries) '${e.key}': e.value},
          'm': {for (final e in _multis.entries) '${e.key}': e.value},
          't': {for (final e in _texts.entries) '${e.key}': e.value},
        }),
      );
    } catch (_) {}
  }

  Future<void> _clearDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_draftKey);
    } catch (_) {}
  }

  Future<void> _restoreDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_draftKey);
      if (raw == null || raw.isEmpty) return;
      final d = jsonDecode(raw);
      if (d is! Map) return;
      final picks = <int, int>{};
      final multis = <int, List<int>>{};
      final texts = <int, String>{};
      final p = d['p'];
      if (p is Map) {
        p.forEach((k, v) {
          final i = int.tryParse('$k');
          final n = intOf(v);
          if (i != null && n != null) picks[i] = n;
        });
      }
      final m = d['m'];
      if (m is Map) {
        m.forEach((k, v) {
          final i = int.tryParse('$k');
          if (i == null || v is! List) return;
          multis[i] = [
            for (final x in v)
              if (intOf(x) != null) intOf(x)!
          ];
        });
      }
      final t = d['t'];
      if (t is Map) {
        t.forEach((k, v) {
          final i = int.tryParse('$k');
          if (i != null && v != null) texts[i] = '$v';
        });
      }
      if (!mounted) return;
      setState(() {
        _picks
          ..clear()
          ..addAll(picks);
        _multis
          ..clear()
          ..addAll(multis);
        _texts
          ..clear()
          ..addAll(texts);
        for (final e in texts.entries) {
          _textCtl[e.key]?.text = e.value;
        }
        final at = intOf(d['i']);
        if (at != null && at >= 0) _index = at;
      });
    } catch (_) {}
  }

  /// One question per page (Ali, 25 Dec): the student moves with the two
  /// buttons under the question and cannot submit before every question is
  /// answered.
  int _index = 0;
  bool _submitting = false;
  Map<String, dynamic>? _result;
  int _remaining = 0;
  bool _started = false;
  Timer? _timer;
  late final ConfettiController _confetti =
      ConfettiController(duration: const Duration(seconds: 3));
  Player? _applause;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Ali (30 Dec): the exam's start time is kept on the server, so closing
  /// the screen or the app does not restart the countdown. The platform keeps
  /// it in the same place, `/api/student/tooldata/examprog`, under the exam id
  /// as `end` (a millisecond timestamp), beside the answers it stores there.
  Future<int> _serverDeadline(int durationMinutes) async {
    final fresh = DateTime.now().millisecondsSinceEpoch + durationMinutes * 60000;
    try {
      final r = await Api.get('/api/student/tooldata/examprog');
      final all = r['data'] is Map
          ? Map<String, dynamic>.from(mapOf(r['data']))
          : <String, dynamic>{};
      final mine = all[widget.examId];
      if (mine is Map) {
        final end = intOf(mine['end']);
        // A deadline already in the past stays in the past: the exam is over.
        if (end != null && end > 0) return end;
      }
      all[widget.examId] = {
        if (mine is Map) ...mapOf(mine),
        'end': fresh,
      };
      await Api.put('/api/student/tooldata/examprog', {'data': all});
      return fresh;
    } catch (_) {
      return fresh;
    }
  }

  /// The deadline is dropped from the server once the exam is handed in, the
  /// same way the platform clears its own copy.
  Future<void> _clearDeadline() async {
    try {
      final r = await Api.get('/api/student/tooldata/examprog');
      if (r['data'] is! Map) return;
      final all = Map<String, dynamic>.from(mapOf(r['data']));
      if (!all.containsKey(widget.examId)) return;
      all.remove(widget.examId);
      await Api.put('/api/student/tooldata/examprog', {'data': all});
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Api.get('/api/student/exams/${widget.examId}');
      if (!mounted) return;
      final exam = r['exam'] == null ? null : mapOf(r['exam']);
      final duration = intOf(exam?['duration']) ?? 0;
      var left = 0;
      if (duration > 0) {
        final end = await _serverDeadline(duration);
        left = ((end - DateTime.now().millisecondsSinceEpoch) / 1000).round();
        if (left < 0) left = 0;
      }
      if (!mounted) return;
      setState(() {
        _exam = exam;
        _loading = false;
        if (duration > 0) {
          _remaining = left;
          _started = true;
        }
      });
      await _restoreDraft();
      if (duration > 0) {
        _timer?.cancel();
        _timer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (!mounted || !_started || _result != null) return;
          if (_remaining <= 1) {
            setState(() => _remaining = 0);
            _timer?.cancel();
            _submit(auto: true);
          } else {
            setState(() => _remaining -= 1);
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : tr('مش قادر أفتح الامتحان');
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _saveDraft();
    _timer?.cancel();
    for (final c in _textCtl.values) {
      c.dispose();
    }
    _confetti.dispose();
    _applause?.dispose();
    super.dispose();
  }

  /// Full marks: confetti + one round of applause. Any other pass: light
  /// confetti. Fail: nothing.
  Future<void> _celebrate(Map<String, dynamic> result) async {
    final percent = numOf(result['percent']) ??
        (() {
          final score = numOf(result['score']);
          final outOf = numOf(result['outOf']);
          if (score == null || outOf == null || outOf <= 0) return null;
          return score / outOf * 100;
        })();
    final passed = boolOf(result['passed']) ?? false;
    if (!passed) return;
    _confetti.play();
    if (percent != null && percent >= 99.5) {
      try {
        MediaKit.ensureInitialized();
        final c = Player();
        await c.setVolume(1);
        await c.open(Media('asset:///assets/applause.mp3'));
        if (!mounted) {
          await c.dispose();
          return;
        }
        _applause = c;
      } catch (_) {}
    }
  }

  String get _timeText {
    final m = (_remaining ~/ 60).toString().padLeft(2, '0');
    final s = (_remaining % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  bool _answered(int i, Map<String, dynamic> q) {
    final type = strOf(q['type']);
    if (type == 'multi') return (_multis[i] ?? const <int>[]).isNotEmpty;
    if (type == 'short' || type == 'essay') {
      return (_texts[i] ?? '').trim().isNotEmpty;
    }
    return (_picks[i] ?? -1) >= 0;
  }

  List<dynamic> get _questions =>
      _exam == null ? const [] : listOf(_exam!['questions']);

  int get _unanswered {
    var n = 0;
    final qs = _questions;
    for (var i = 0; i < qs.length; i++) {
      if (!_answered(i, mapOf(qs[i]))) n++;
    }
    return n;
  }

  /// «السؤال 1 من 10» with a bar over it.
  Widget _questionProgress(int total) {
    final pct = total == 0 ? 0.0 : (_index + 1) / total;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(tr('السؤال ${_index + 1} من $total'),
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Theme2.navy)),
              const Spacer(),
              Text(tr('اتجاوب ${total - _unanswered} من $total'),
                  style: TextStyle(fontSize: 12, color: Theme2.muted)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 6,
              backgroundColor: Theme2.cardAlt,
              valueColor: AlwaysStoppedAnimation<Color>(Theme2.primary),
            ),
          ),
          const SizedBox(height: 10),
          // خريطة الإجابات: أخضر = متجاوب، إطار أحمر = السؤال الحالي، رمادي = لسه.
          SizedBox(
            height: 26,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: total,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, i) {
                final answered = _answered(i, mapOf(_questions[i]));
                final current = i == _index;
                final color = answered
                    ? Theme2.ok
                    : current
                        ? Theme2.primary
                        : Theme2.muted;
                return GestureDetector(
                  onTap: () {
                    setState(() => _index = i);
                    _saveDraft();
                  },
                  child: Container(
                    width: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: answered
                          ? Theme2.softOk
                          : current
                              ? Theme2.softBrand
                              : Theme2.cardAlt,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: current
                              ? Theme2.primary
                              : color.withOpacity(0.35),
                          width: current ? 1.6 : 1),
                    ),
                    child: Text('${i + 1}',
                        style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: color)),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit({bool auto = false}) async {
    final exam = _exam;
    if (exam == null || _submitting || _result != null) return;
    if (!auto && _unanswered > 0) {
      setState(() => _error = tr(
          'لسه فاضل $_unanswered سؤال من غير إجابة. جاوب على كل الأسئلة الأول وبعدين سلّم.'));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr(
              'مش هينفع تسلّم قبل ما تجاوب على كل الأسئلة. فاضل $_unanswered سؤال.'))));
      return;
    }
    setState(() => _submitting = true);
    final questions = listOf(exam['questions']);
    final answers = <dynamic>[];
    for (var i = 0; i < questions.length; i++) {
      final type = strOf(mapOf(questions[i])['type']);
      if (type == 'multi') {
        answers.add(_multis[i] ?? <int>[]);
      } else if (type == 'short' || type == 'essay') {
        answers.add(_texts[i] ?? '');
      } else {
        answers.add(_picks[i] ?? -1);
      }
    }
    try {
      final r = await Api.post('/api/student/exams/${widget.examId}/submit', {
        'answers': answers,
        'auto': auto,
      });
      if (!mounted) return;
      _timer?.cancel();
      final result =
          r['result'] == null ? <String, dynamic>{} : mapOf(r['result']);
      _markSeen(strOf(result['id']));
      _clearDeadline();
      setState(() {
        _result = result;
        _started = false;
        _submitting = false;
      });
      await _clearDraft();
      await _celebrate(result);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _submitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = tr('تعذر تسليم الامتحان');
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // An untimed exam («duration: 0») never sets _started, so the bar under
    // the page has to follow the loaded exam itself, not the timer.
    final running = _exam != null && _result == null && !_loading;
    return ShellScaffold(
      title: widget.title ?? tr('امتحان'),
      // Ali (2 Jan): while the exam is running the bar under the page never
      // moves - السابق، علّم للمراجعة، التالي، with the counter and the map.
      child: running && kIsDesktop
          ? Column(
              children: [
                Expanded(child: _examBody()),
                _examBottomBar(),
              ],
            )
          : _examBody(),
    );
  }

  Widget _examBody() {
    return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 190),
        children: [
          if (_loading)
            const LoadingBox()
          else if (_error != null && _exam == null)
            MessageView(
              title: tr('مشكلة'),
              detail: _error,
              actionTitle: tr('جرب تاني'),
              onAction: _load,
            )
          else if (_result != null) ...[
            Stack(
              alignment: Alignment.topCenter,
              children: [
                // Confetti behind the card so the result stays readable.
                Positioned.fill(
                  child: IgnorePointer(
                    child: ConfettiWidget(
                      confettiController: _confetti,
                      blastDirectionality: BlastDirectionality.explosive,
                      numberOfParticles:
                          (numOf(_result!['percent']) ?? 0) >= 99.5 ? 60 : 24,
                      gravity: 0.25,
                      emissionFrequency: 0.05,
                      maxBlastForce: 22,
                      minBlastForce: 6,
                      colors: [
                        Theme2.secondary,
                        Theme2.navy,
                        Theme2.accent,
                        const Color(0xFF25D366),
                      ],
                    ),
                  ),
                ),
                _resultCard(_result!),
              ],
            ),
            const SizedBox(height: 12),
            _reviewCard(_result!),
          ] else if (_exam != null) ...[
            if (_remaining > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: (_remaining < 60
                          ? Theme2.softDanger
                          : Theme2.softBrand),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                          color:
                              (_remaining < 60 ? Theme2.danger : Theme2.primary)
                                  .withOpacity(0.35)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.timer_outlined,
                            size: 16,
                            color: _remaining < 60
                                ? Theme2.danger
                                : Theme2.primary),
                        const SizedBox(width: 6),
                        Text(tr('الوقت الباقي: $_timeText'),
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: _remaining < 60
                                    ? Theme2.danger
                                    : Theme2.primary)),
                      ],
                    ),
                  ),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(_error!,
                    style: TextStyle(
                        color: Theme2.danger,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              ),
            _questionProgress(_questions.length),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: kIsDesktop
                  ? SizedBox(
                      height: (MediaQuery.sizeOf(context).height * 0.78)
                          .clamp(360.0, 1100.0),
                      child: _questionCard(
                          _index, mapOf(_questions[_index])),
                    )
                  : _questionCard(_index, mapOf(_questions[_index])),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed:
                        _index > 0 ? () => setState(() => _index -= 1) : null,
                    icon: const Icon(Icons.chevron_right, size: 18),
                    label: Text(tr('السؤال السابق'),
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme2.primary,
                      minimumSize: const Size(0, 44),
                      side: BorderSide(color: Theme2.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _index < _questions.length - 1
                      ? PrimaryButton(tr('السؤال التالي'),
                          onTap: () => setState(() => _index += 1))
                      : PrimaryButton(tr('تسليم الامتحان'),
                          onTap: () => _submit(), busy: _submitting),
                ),
              ],
            ),
            if (_unanswered > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                    tr(
                        'لسه فاضل $_unanswered سؤال من غير إجابة. لازم تجاوب على كل الأسئلة قبل التسليم.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12.5,
                        color: Theme2.danger,
                        fontWeight: FontWeight.w600)),
              ),
          ],
        ],
      );
  }

  /// The bar Ali asked for: a fixed rose strip under the exam with the two
  /// moves, the mark-for-review toggle and the counter, so nothing has to be
  /// scrolled to.
  Widget _examBottomBar() {
    final total = _questions.length;
    final marked = _marked.contains(_index);
    return Container(
      decoration: BoxDecoration(
        color: Theme2.card,
        border: Border(top: BorderSide(color: Theme2.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Row(
        children: [
          _barButton(
            tr('السابق'),
            Icons.chevron_right,
            _index > 0 ? () => setState(() => _index -= 1) : null,
            filled: false,
          ),
          const SizedBox(width: 8),
          _barButton(
            marked ? tr('اتعلمت للمراجعة') : tr('علّم للمراجعة'),
            marked ? Icons.bookmark : Icons.bookmark_border,
            () => setState(() {
              if (marked) {
                _marked.remove(_index);
              } else {
                _marked.add(_index);
              }
            }),
            filled: false,
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Theme2.primary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(tr('${_index + 1} / $total'),
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Theme2.primary)),
          ),
          const Spacer(),
          _index < total - 1
              ? _barButton(tr('التالي'), Icons.chevron_left,
                  () => setState(() => _index += 1),
                  filled: true)
              : _barButton(tr('تسليم الامتحان'), Icons.check,
                  _submitting ? null : () => _submit(),
                  filled: true),
        ],
      ),
    );
  }

  Widget _barButton(String label, IconData icon, VoidCallback? onTap,
      {required bool filled}) {
    final fg = onTap == null
        ? Theme2.muted
        : (filled ? Colors.white : Theme2.primary);
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 17, color: fg),
      label: Text(label,
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w800, color: fg)),
      style: ElevatedButton.styleFrom(
        elevation: 0,
        backgroundColor: filled ? Theme2.primary : Theme2.cardAlt,
        disabledBackgroundColor: Theme2.cardAlt,
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _resultCard(Map<String, dynamic> r) {
    final passed = boolOf(r['passed']) ?? false;
    return CardBox(
      child: Column(
        children: [
          Text(passed ? tr('ناجح 🎉') : tr('النتيجة'),
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: passed ? Theme2.ok : Theme2.text)),
          const SizedBox(height: 6),
          Text(
              tr('${Fmt.number(numOf(r['score']))} من ${Fmt.number(numOf(r['outOf']))}'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          if (numOf(r['percent']) != null)
            Text('${(numOf(r['percent']) ?? 0).round()}%',
                style: TextStyle(fontSize: 14, color: Theme2.muted)),
        ],
      ),
    );
  }

  /// Remembers that this result was seen, so the celebration is not repeated
  /// the next time the app opens.
  Future<void> _markSeen(String id) async {
    if (id.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('masar.seenResult.${widget.examId}', id);
    } catch (_) {}
  }

  /// Ali (30 Dec): the result shows the student's own answer for every
  /// question, whether it was right or wrong, and the right choice whenever it
  /// was wrong. The server sends that as `details` with the submitted result.
  Widget _reviewCard(Map<String, dynamic> r) {
    final details = listOf(r['details']);
    final qs = _questions;
    if (details.isEmpty || qs.isEmpty) return const SizedBox.shrink();
    final rows = <Widget>[];
    for (var i = 0; i < qs.length; i++) {
      final q = mapOf(qs[i]);
      final d = details.length > i ? mapOf(details[i]) : <String, dynamic>{};
      final manual = strOf(q['type']) == 'essay' || strOf(q['type']) == 'short';
      final ok = boolOf(d['ok']) == true;
      final mine = _givenAnswer(i, q);
      final right = d['correct'];
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: manual
                        ? const Color(0x1AF59E0B)
                        : (ok
                            ? const Color(0x1A16A34A)
                            : const Color(0x1AF43F5E)),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                      manual
                          ? tr('مقالي')
                          : (ok ? tr('صح') : tr('غلط')),
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: manual
                              ? const Color(0xFFB45309)
                              : (ok ? Theme2.ok : Theme2.danger))),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('${i + 1}. ${strOf(q['text'])}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(tr('إجابتك: ') + _answerText(q, mine),
                style: TextStyle(fontSize: 13, color: Theme2.muted)),
            if (!manual && !ok && right != null)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(tr('الإجابة الصح: ') + _answerText(q, right),
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Theme2.ok)),
              ),
          ],
        ),
      ));
    }
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(tr('مراجعة الأسئلة')),
          const SizedBox(height: 8),
          ...rows,
        ],
      ),
    );
  }

  /// What the student picked or wrote for question [i].
  dynamic _givenAnswer(int i, Map<String, dynamic> q) {
    final type = strOf(q['type']);
    if (type == 'multi') return _multis[i] ?? const <int>[];
    if (type == 'short' || type == 'essay') return _texts[i] ?? '';
    return _picks[i] ?? -1;
  }

  /// An answer value (index, list of indexes, or text) as the words shown to
  /// the student.
  String _answerText(Map<String, dynamic> q, dynamic v) {
    final type = strOf(q['type']);
    final options = listOf(q['options']);
    if (v is List) {
      final parts = <String>[];
      for (final k in v) {
        final i = intOf(k);
        if (i != null && i >= 0 && i < options.length) {
          parts.add(_optionText(options[i]));
        }
      }
      return parts.isEmpty ? tr('بدون إجابة') : parts.join('، ');
    }
    if (type == 'essay' || type == 'short') {
      final t = strOf(v).trim();
      return t.isEmpty ? tr('بدون إجابة') : t;
    }
    final i = intOf(v);
    if (i == null || i < 0 || i >= options.length) return tr('بدون إجابة');
    return _optionText(options[i]);
  }

  /// An option arrives either as a plain string or as {id, text}.
  String _optionText(dynamic o) => o is Map ? strOf(o['text']) : strOf(o);

  Widget _questionCard(int index, Map<String, dynamic> q) {
    final type = strOf(q['type']);
    final options = listOf(q['options']);
    // Ali (1 Jan): on a desktop the question fills the page - bigger type, and
    // the options take the room under it instead of a small stack at the top
    // with half the page left empty.
    final fill = kIsDesktop
        ? (MediaQuery.sizeOf(context).height * 0.78).clamp(360.0, 1100.0)
        : 0.0;
    final questionText = strOf(q['text']);
    final parts = <Widget>[
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0x1AF43F5E),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(tr('سؤال ${index + 1}'),
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Theme2.primary)),
              ),
              const Spacer(),
              if (numOf(q['points']) != null)
                Text(tr('${Fmt.number(numOf(q['points']))} درجة'),
                    style: TextStyle(fontSize: 12, color: Theme2.muted)),
            ],
          ),
          const SizedBox(height: 6),
          if (questionText.isNotEmpty)
            Text(questionText,
                style: TextStyle(
                    fontSize: kIsDesktop ? 29 : 15,
                    height: kIsDesktop ? 1.9 : 1.8,
                    fontWeight: kIsDesktop ? FontWeight.w600 : null)),
          if (strOf(q['image']).isNotEmpty) ...[
            const SizedBox(height: 8),
            RemoteImage(strOf(q['image']), height: 180),
          ],
          if (strOf(q['video']).isNotEmpty) ...[
            const SizedBox(height: 8),
            VideoBox(
              videoUrl: strOf(q['video']),
              resumeKey: 'exam-${widget.examId}-$index',
            ),
          ],
          const SizedBox(height: 10),
          if (type == 'multi')
            for (var i = 0; i < options.length; i++)
              _optionRow(
                text: _optionText(options[i]),
                selected: (_multis[index] ?? const []).contains(i),
                onTap: () {
                  final list = List<int>.from(_multis[index] ?? const []);
                  if (list.contains(i)) {
                    list.remove(i);
                  } else {
                    list.add(i);
                  }
                  setState(() => _multis[index] = list);
                  _saveDraft();
                },
              )
          else if (type == 'short' || type == 'essay')
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Theme2.bg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: TextField(
                controller: _textCtl.putIfAbsent(
                    index, () => TextEditingController(text: _texts[index] ?? '')),
                enableInteractiveSelection: false,
                maxLines: kIsDesktop ? 10 : 4,
                onChanged: (v) {
                  _texts[index] = v;
                  _saveDraft();
                },
                decoration: InputDecoration(
                  hintText: tr('اكتب إجابتك'),
                  border: InputBorder.none,
                ),
              ),
            )
          else
            for (var i = 0; i < options.length; i++)
              _optionRow(
                text: _optionText(options[i]),
                selected: _picks[index] == i,
                onTap: () {
                  setState(() => _picks[index] = i);
                  _saveDraft();
                },
              ),
    ];
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: parts,
    );
    if (!kIsDesktop) return CardBox(child: body);
    // Desktop: the question and its choices are spread over the whole card, so
    // the page never shows a short question on top and half a page of nothing
    // under it (Ali, 1 Jan).
    return CardBox(
      child: SizedBox(
        height: fill,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: parts,
        ),
      ),
    );
  }

  Widget _optionRow(
      {required String text,
      required bool selected,
      required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: EdgeInsets.only(bottom: kIsDesktop ? 16 : 10),
        padding: EdgeInsets.symmetric(
            horizontal: kIsDesktop ? 22 : 14,
            vertical: kIsDesktop ? 24 : 14),
        decoration: BoxDecoration(
          color: selected ? Theme2.softBrand : Theme2.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: selected ? Theme2.primary : Theme2.border,
              width: selected ? 1.6 : 1),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: kIsDesktop ? 26 : 18,
              color: selected ? Theme2.primary : Theme2.muted,
            ),
            SizedBox(width: kIsDesktop ? 14 : 8),
            Expanded(
                child: Text(text,
                    style: TextStyle(
                        fontSize: kIsDesktop ? 21 : 14,
                        height: kIsDesktop ? 1.5 : null))),
          ],
        ),
      ),
    );
  }
}

/// Ali (30 Dec): a result the student never got to see — he closed the app
/// before the result screen — is celebrated the first time he opens the app
/// again, with its sound. Called once from the dashboard.
Future<void> showUnseenResultIfAny(BuildContext context) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final r = await Api.get('/api/student/exams');
    for (final e in listOf(r['exams'])) {
      final m = mapOf(e);
      final res = m['result'] == null ? null : mapOf(m['result']);
      if (res == null) continue;
      final examId = strOf(m['id']);
      final rid = strOf(res['id']);
      if (examId.isEmpty || rid.isEmpty) continue;
      if (prefs.getString('masar.seenResult.$examId') == rid) continue;
      await prefs.setString('masar.seenResult.$examId', rid);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (_) => _UnseenResultDialog(
          title: strOf(m['title']),
          score: numOf(res['score']) ?? 0,
          outOf: numOf(res['outOf']) ?? 0,
        ),
      );
      return;
    }
  } catch (_) {
    // The celebration is a nicety: the dashboard stands without it.
  }
}

class _UnseenResultDialog extends StatefulWidget {
  const _UnseenResultDialog(
      {required this.title, required this.score, required this.outOf});
  final String title;
  final num score;
  final num outOf;

  @override
  State<_UnseenResultDialog> createState() => _UnseenResultDialogState();
}

class _UnseenResultDialogState extends State<_UnseenResultDialog> {
  late final ConfettiController _confetti =
      ConfettiController(duration: const Duration(seconds: 3));
  Player? _applause;

  bool get _full => widget.outOf > 0 && widget.score >= widget.outOf;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _confetti.play();
      if (!_full) return;
      try {
        MediaKit.ensureInitialized();
        final p = Player();
        await p.setVolume(1);
        await p.open(Media('asset:///assets/applause.mp3'));
        if (!mounted) {
          await p.dispose();
          return;
        }
        _applause = p;
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _confetti.dispose();
    _applause?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: ConfettiWidget(
                confettiController: _confetti,
                blastDirectionality: BlastDirectionality.explosive,
                numberOfParticles: _full ? 60 : 24,
                gravity: 0.25,
                emissionFrequency: 0.05,
                maxBlastForce: 22,
                minBlastForce: 6,
                colors: [
                  Theme2.secondary,
                  Theme2.navy,
                  Theme2.accent,
                  const Color(0xFF25D366),
                ],
              ),
            ),
          ),
          CardBox(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_full ? '🎉' : '👏', style: const TextStyle(fontSize: 44)),
                const SizedBox(height: 6),
                Text(
                    _full
                        ? tr('مبروك! نتيجة كاملة')
                        : tr('ظهرت نتيجة امتحانك'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(widget.title,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Theme2.muted)),
                const SizedBox(height: 10),
                Text('${Fmt.number(widget.score)} / ${Fmt.number(widget.outOf)}',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                        fontSize: 26, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                PrimaryButton(tr('تمام'),
                    onTap: () => Navigator.of(context).maybePop()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class EssayExamView extends StatefulWidget {
  const EssayExamView({super.key, required this.examId, this.title});
  final String examId;
  final String? title;

  @override
  State<EssayExamView> createState() => _EssayExamViewState();
}

class _EssayExamViewState extends State<EssayExamView> {
  Map<String, dynamic>? _submission;
  Map<String, dynamic>? _exam;
  bool _loading = true;
  String? _error;
  bool _paperBusy = false;
  List<PlatformFile> _picked = [];
  bool _uploading = false;
  int _sent = 0;

  Future<void> _pick() async {
    final res = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: true,
      type: FileType.any,
    );
    if (res == null) return;
    final withBytes = res.files.where((f) => f.bytes != null).toList();
    if (withBytes.isEmpty) return;
    setState(() => _picked = [..._picked, ...withBytes]);
  }

  String _mimeOf(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.pdf')) return 'application/pdf';
    if (n.endsWith('.png')) return 'image/png';
    if (n.endsWith('.heic')) return 'image/heic';
    return 'image/jpeg';
  }

  Future<void> _uploadFiles() async {
    if (_picked.isEmpty || _uploading) return;
    setState(() {
      _uploading = true;
      _sent = 0;
    });
    var ok = 0;
    try {
      for (final f in _picked) {
        final data = 'data:${_mimeOf(f.name)};base64,'
            '${base64Encode(f.bytes!)}';
        await Api.post('/api/student/essay/${widget.examId}', {
          'files': [
            {'data': data, 'name': f.name}
          ]
        });
        ok++;
        if (mounted) setState(() => _sent = ok);
      }
      if (mounted) setState(() => _picked = []);
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('تعذر رفع الملفات'))));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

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
      final r = await Api.get('/api/student/essay/${widget.examId}');
      if (!mounted) return;
      setState(() {
        _submission = r['submission'] == null ? null : mapOf(r['submission']);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : tr('مش قادر أحمّل الامتحان');
        _loading = false;
      });
    }
    try {
      final d = await Api.get('/api/student/exams/${widget.examId}');
      if (!mounted) return;
      setState(() => _exam = d['exam'] == null ? null : mapOf(d['exam']));
    } catch (_) {}
  }

  Future<void> _openPaper() async {
    setState(() => _paperBusy = true);
    try {
      final bytes =
          await Api.download('/api/essay-paper/${widget.examId}/file');
      if (!mounted) return;
      await openPdfInApp(context, Uint8List.fromList(bytes),
          title: tr('ورقة الامتحان'));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(tr('تعذر فتح ورقة الامتحان'))));
      }
    } finally {
      if (mounted) setState(() => _paperBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sub = _submission;
    final files = sub == null ? const [] : listOf(sub['files']);
    return ShellScaffold(
      title: widget.title ?? tr('امتحان مقالي'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 190),
        children: [
          if (_loading)
            const LoadingBox()
          else if (_error != null)
            MessageView(
              title: tr('مش قادر أحمّل الامتحان'),
              detail: _error,
              actionTitle: tr('جرب تاني'),
              onAction: _load,
            )
          else ...[
            CardBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionTitle(tr('الامتحان المقالي')),
                  if (_exam != null && strOf(_exam!['description']).isNotEmpty)
                    Text(strOf(_exam!['description']),
                        style: const TextStyle(fontSize: 14, height: 1.9)),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 42,
                    child: ElevatedButton.icon(
                      onPressed: _paperBusy ? null : _openPaper,
                      icon: const Icon(Icons.visibility_outlined, size: 18),
                      label: Text(
                          _paperBusy ? tr('جاري…') : tr('افتح ورقة الامتحان')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme2.primary.withOpacity(0.10),
                        foregroundColor: Theme2.primary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _uploadCard(),
            const SizedBox(height: 12),
            CardBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionTitle(tr('تسليمك')),
                  if (!_isSubmitted(sub))
                    Text(tr('لسه مسلمتش الامتحان ده.'),
                        style: TextStyle(fontSize: 13, color: Theme2.muted))
                  else ...[
                    Text(
                        boolOf(sub!['graded']) == true
                            ? tr(
                                'تم التصحيح - الدرجة ${Fmt.number(numOf(sub['grade']))}')
                            : tr('تم التسليم - مستني التصحيح'),
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                    if (strOf(sub['comment']).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(strOf(sub['comment']),
                            style: const TextStyle(fontSize: 13, height: 1.8)),
                      ),
                    const SizedBox(height: 10),
                    for (final f in files)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: GestureDetector(
                          onTap: () => _openSubmittedFile(mapOf(f)),
                          child: Row(
                            children: [
                              Icon(Icons.attach_file,
                                  size: 16, color: Theme2.primary),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                    strOf(mapOf(f)['name']).isEmpty
                                        ? tr(
                                            'ملف ${intOf(mapOf(f)['index']) ?? ''}')
                                        : strOf(mapOf(f)['name']),
                                    style: const TextStyle(fontSize: 13)),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// A submitted answer file (image or PDF) opens inside the app: no browser,
  /// no download and no share sheet.
  Future<void> _openSubmittedFile(Map<String, dynamic> f) async {
    final url = Api.abs(strOf(f['url']));
    if (url.isEmpty) return;
    final name = strOf(f['name']);
    final isPdf =
        strOf(f['kind']) == 'pdf' || name.toLowerCase().endsWith('.pdf');
    if (isPdf) {
      try {
        final bytes = await Api.download(url);
        if (!mounted) return;
        await openPdfInApp(context, Uint8List.fromList(bytes),
            title: name.isEmpty ? tr('ورقة الإجابة') : name);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(tr('تعذر فتح الملف'))));
        }
      }
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ShellScaffold(
        title: name.isEmpty ? tr('ورقة الإجابة') : name,
        backgroundColor: Colors.black,
        child: InteractiveViewer(
          child: Center(
            child: Image.network(
              url,
              headers: {
                'cookie': Api.cookieHeader,
                'user-agent': Api.userAgent,
              },
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Text(tr('تعذر عرض الصورة'),
                  style: TextStyle(color: Colors.white70)),
            ),
          ),
        ),
      ),
    ));
  }

  /// The essay endpoint answers with submittedAt/files rather than a plain
  /// `submitted` flag, so a missing flag must not read as "not submitted".
  bool _isSubmitted(Map<String, dynamic>? sub) {
    if (sub == null) return false;
    if (boolOf(sub['submitted']) == true) return true;
    if (strOf(sub['submittedAt']).isNotEmpty) return true;
    if (strOf(sub['id']).isNotEmpty) return true;
    return listOf(sub['files']).isNotEmpty;
  }

  /// Submitting answers is the one place the student picks files from the
  /// device: photos of their paper or a PDF. Nothing else leaves the app.
  Widget _uploadCard() {
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(tr('ارفع ورقك')),
          if (_isSubmitted(_submission)) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: const Color(0x14059669),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                  tr(
                      'سلّمت الامتحان${Fmt.dayTime(strOf(_submission?['submittedAt'])).isEmpty ? '' : ' يوم ${Fmt.dayTime(strOf(_submission?['submittedAt']))}'} — لو حابب ترفع نسخة إضافية ارفعها من هنا.'),
                  style: TextStyle(
                      fontSize: 12.5,
                      height: 1.7,
                      fontWeight: FontWeight.w600,
                      color: Theme2.ok)),
            ),
          ],
          Text(tr('اختار صور أو PDF من جهازك وارفعهم.'),
              style: TextStyle(fontSize: 13, color: Theme2.muted)),
          const SizedBox(height: 10),
          for (final f in _picked)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(
                      f.name.toLowerCase().endsWith('.pdf')
                          ? Icons.picture_as_pdf
                          : Icons.image,
                      size: 18,
                      color: Theme2.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(f.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13)),
                  ),
                  if (!_uploading)
                    InkWell(
                      onTap: () => setState(() => _picked.remove(f)),
                      child: Icon(Icons.close, size: 16, color: Theme2.muted),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: OutlinedButton(
                    onPressed: _uploading ? null : _pick,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme2.primary,
                      side: BorderSide(color: Theme2.primary),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(tr('اختار ملفات')),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: ElevatedButton(
                    onPressed:
                        _uploading || _picked.isEmpty ? null : _uploadFiles,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme2.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(_uploading
                        ? tr('جاري الرفع $_sent/${_picked.length}')
                        : tr('ارفع الملفات')),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
