import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import 'courses.dart' show CourseDetailView;
import 'tools.dart';
import '../i18n.dart';

// Every screen here mirrors the matching page on the platform
// (/user/tools/<slug>): same title, same subtitle, same fields, same wording,
// and the student's data is read from and written to the platform itself.

class ToolPage extends StatelessWidget {
  const ToolPage(
      {super.key, required this.title, required this.subtitle, required this.child});
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: title,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          Text(subtitle,
              style: TextStyle(fontSize: 12.5, color: Theme2.muted)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

InputDecoration toolField(String hint) => InputDecoration(
      isDense: true,
      hintText: hint,
      filled: true,
      fillColor: Theme2.bg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
    );

Widget toolButton(String label, VoidCallback? onTap, {bool out = false}) {
  return TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      backgroundColor: out ? Theme2.bg : Theme2.primary,
      foregroundColor: out ? Theme2.text : Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    child: Text(label,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
  );
}

Widget toolEmpty(String icon, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 26),
      child: Column(
        children: [
          Text(icon, style: const TextStyle(fontSize: 34)),
          const SizedBox(height: 8),
          Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Theme2.muted)),
        ],
      ),
    );

// ---------------------------------------------------------------------------
// بطاقات الحفظ
// ---------------------------------------------------------------------------

class FlashcardsView extends StatefulWidget {
  const FlashcardsView({super.key});

  @override
  State<FlashcardsView> createState() => _FlashcardsViewState();
}

class _FlashcardsViewState extends State<FlashcardsView> {
  static List<int> get _gap => [0, 1, 2, 4, 8, 16];
  final _front = TextEditingController();
  final _back = TextEditingController();
  List<Map<String, dynamic>> _cards = [];
  bool _loading = true;
  bool _review = false;
  bool _show = false;
  Map<String, dynamic>? _cur;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _front.dispose();
    _back.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final data = await toolLoad('flash', []);
    if (!mounted) return;
    setState(() {
      _cards = listOf(data).map(mapOf).toList();
      _loading = false;
    });
  }

  List<Map<String, dynamic>> get _due =>
      _cards.where((c) => strOf(c['due']).compareTo(toolDay()) <= 0).toList();

  Future<void> _persist() => toolSave('flash', _cards);

  Future<void> _add() async {
    final f = _front.text.trim();
    final b = _back.text.trim();
    if (f.isEmpty || b.isEmpty) return;
    setState(() {
      _cards.add({'id': toolUid(), 'front': f, 'back': b, 'box': 1, 'due': toolDay()});
      _front.clear();
      _back.clear();
    });
    await _persist();
  }

  Future<void> _rate(bool ok) async {
    final c = _cur;
    if (c == null) return;
    final box = ok
        ? ((intOf(c['box']) ?? 1) + 1).clamp(1, 5)
        : 1;
    c['box'] = box;
    c['due'] = ok ? toolDay(toolAddDays(_gap[box])) : toolDay();
    await _persist();
    if (!mounted) return;
    setState(() {
      final rest = _due.where((x) => strOf(x['id']) != strOf(c['id'])).toList();
      _cur = ok ? (_due.isEmpty ? null : _due.first) : (rest.isEmpty ? null : rest.first);
      _show = false;
      if (_cur == null) _review = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ToolPage(
      title: tr('بطاقات الحفظ'),
      subtitle:
          tr('اكتب السؤال والإجابة، والبطاقة اللي بتنساها بترجعلك بسرعة واللي بتحفظها بتتباعد.'),
      child: Column(
        children: [
          if (_loading)
            const LoadingBox()
          else ...[
            CardBox(
              child: Column(
                children: [
                  TextField(
                      enableInteractiveSelection: false,
                      controller: _front,
                      textAlign: TextAlign.right,
                      decoration: toolField(tr('السؤال / الكلمة'))),
                  const SizedBox(height: 8),
                  TextField(
                      enableInteractiveSelection: false,
                      controller: _back,
                      textAlign: TextAlign.right,
                      decoration: toolField(tr('الإجابة'))),
                  const SizedBox(height: 8),
                  SizedBox(
                      width: double.infinity,
                      child: toolButton(tr('إضافة بطاقة'), _add)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            CardBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      tr('المطلوب مراجعته النهاردة: ${_due.length} من ${_cards.length} بطاقة'),
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                  if (_due.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: toolButton(tr('ابدأ المراجعة'), () {
                        setState(() {
                          _review = true;
                          _cur = _due.first;
                          _show = false;
                        });
                      }),
                    ),
                  ],
                ],
              ),
            ),
            if (_review && _cur != null) ...[
              const SizedBox(height: 12),
              CardBox(
                child: Column(
                  children: [
                    Text(strOf(_cur!['front']),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: Theme2.navy)),
                    const SizedBox(height: 14),
                    if (_show) ...[
                      Text(strOf(_cur!['back']),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 20, color: Theme2.primary)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                              child: toolButton(tr('عرفتها'), () => _rate(true))),
                          const SizedBox(width: 8),
                          Expanded(
                              child: toolButton(tr('نسيتها'), () => _rate(false),
                                  out: true)),
                        ],
                      ),
                    ] else
                      toolButton(tr('اعرض الإجابة'),
                          () => setState(() => _show = true)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (_cards.isEmpty)
              CardBox(child: toolEmpty('🗂️', tr('لسه مفيش بطاقات، ضيف أول بطاقة')))
            else
              for (final c in _cards)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: CardBox(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(strOf(c['front']),
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(strOf(c['back']),
                            style: TextStyle(
                                fontSize: 12.5, color: Theme2.text)),
                        const SizedBox(height: 4),
                        Text(
                            tr('مستوى ${intOf(c['box']) ?? 1} · المراجعة: '
                            '${strOf(c['due']).compareTo(toolDay()) <= 0 ? 'النهاردة' : strOf(c['due'])}'),
                            style: TextStyle(
                                fontSize: 11, color: Theme2.muted)),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            toolButton(tr('تعديل'), () async {
                              final ctx = context;
                              final f = await _prompt(
                                  ctx, tr('السؤال'), strOf(c['front']));
                              if (f == null || !ctx.mounted) return;
                              final b = await _prompt(
                                  ctx, tr('الإجابة'), strOf(c['back']));
                              if (b == null) return;
                              setState(() {
                                if (f.trim().isNotEmpty) c['front'] = f.trim();
                                if (b.trim().isNotEmpty) c['back'] = b.trim();
                              });
                              await _persist();
                            }, out: true),
                            const SizedBox(width: 4),
                            toolButton(tr('حذف'), () async {
                              setState(() =>
                                  _cards.removeWhere((x) => x['id'] == c['id']));
                              await _persist();
                            }, out: true),
                          ],
                        ),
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

Future<String?> _prompt(
    BuildContext context, String title, String value) async {
  final c = TextEditingController(text: value);
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: const TextStyle(fontSize: 15)),
      content: TextField(
          controller: c,
          autofocus: true,
          enableInteractiveSelection: false,
          decoration: toolField(title)),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(tr('إلغاء'))),
        TextButton(
            onPressed: () => Navigator.of(ctx).pop(c.text),
            child: Text(tr('حفظ'))),
      ],
    ),
  );
  c.dispose();
  return r;
}

// ---------------------------------------------------------------------------
// العد التنازلي للامتحان
// ---------------------------------------------------------------------------

class CountdownView extends StatefulWidget {
  const CountdownView({super.key});

  @override
  State<CountdownView> createState() => _CountdownViewState();
}

class _CountdownViewState extends State<CountdownView> {
  final _title = TextEditingController();
  List<Map<String, dynamic>> _exams = [];
  List<Map<String, dynamic>> _sys = [];
  bool _loading = true;
  DateTime _picked = DateTime.now().add(const Duration(days: 7));
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _load();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _title.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final data = await toolLoad('countdown', []);
    List<Map<String, dynamic>> sys = [];
    try {
      final h = await Api.get('/api/student/home');
      sys = listOf(h['upcoming'])
          .map(mapOf)
          .where((e) => strOf(e['type']) == 'exam')
          .map((e) => {
                'id': 'sys${strOf(e['id'])}',
                'title': strOf(e['title']),
                'at': strOf(e['at']),
                'sys': true,
              })
          .toList();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _exams = listOf(data).map(mapOf).toList();
      _sys = sys;
      _loading = false;
    });
  }

  Future<void> _persist() => toolSave('countdown', _exams);

  List<Map<String, dynamic>> get _all {
    final out = <Map<String, dynamic>>[];
    for (final e in _exams) {
      final d = DateTime.tryParse('${strOf(e['date'])}T09:00:00');
      if (d == null) continue;
      out.add({'id': strOf(e['id']), 'title': strOf(e['title']), 'at': d});
    }
    for (final e in _sys) {
      final d = DateTime.tryParse(strOf(e['at']))?.toLocal();
      if (d == null) continue;
      out.add({'id': strOf(e['id']), 'title': strOf(e['title']), 'at': d, 'sys': true});
    }
    out.retainWhere((e) =>
        (e['at'] as DateTime).isAfter(DateTime.now().subtract(const Duration(days: 1))));
    out.sort((a, b) => (a['at'] as DateTime).compareTo(b['at'] as DateTime));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    final next = all.isEmpty ? null : all.first;
    return ToolPage(
      title: tr('العد التنازلي للامتحان'),
      subtitle: tr('ضيف تاريخ امتحانك وتابع الأيام المتبقية.'),
      child: Column(
        children: [
          if (_loading)
            const LoadingBox()
          else ...[
            if (next != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: Theme2.heroGradient,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    Text(tr('الامتحان القادم: ${strOf(next['title'])}'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 15, color: Colors.white)),
                    const SizedBox(height: 8),
                    Text(_remaining(next['at'] as DateTime),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                  ],
                ),
              )
            else
              CardBox(child: toolEmpty('🎯', tr('مفيش امتحانات جاية، ضيف تاريخ امتحانك'))),
            const SizedBox(height: 12),
            CardBox(
              child: Column(
                children: [
                  TextField(
                      enableInteractiveSelection: false,
                      controller: _title,
                      textAlign: TextAlign.right,
                      decoration: toolField(tr('اسم الامتحان'))),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final d = await showDatePicker(
                              context: context,
                              initialDate: _picked,
                              firstDate: DateTime.now()
                                  .subtract(const Duration(days: 30)),
                              lastDate: DateTime.now()
                                  .add(const Duration(days: 1000)),
                            );
                            if (d != null) setState(() => _picked = d);
                          },
                          child: Text(toolDay(_picked)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      toolButton(tr('إضافة'), () async {
                        final t = _title.text.trim();
                        if (t.isEmpty) return;
                        setState(() {
                          _exams.add(
                              {'id': toolUid(), 'title': t, 'date': toolDay(_picked)});
                          _title.clear();
                        });
                        await _persist();
                      }),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(height: 12),
            for (final e in all)
              Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: CardBox(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(strOf(e['title']),
                                style: TextStyle(
                                    fontWeight: FontWeight.w700)),
                            SizedBox(height: 2),
                            Text(
                                tr('${_dayLabel(e['at'] as DateTime)} · '
                                'باقي ${_daysLeft(e['at'] as DateTime)} يوم'
                                '${e['sys'] == true ? ' (من المنصة)' : ''}'),
                                style: TextStyle(
                                    fontSize: 11.5, color: Theme2.muted)),
                          ],
                        ),
                      ),
                      if (e['sys'] != true)
                        toolButton(tr('حذف'), () async {
                          setState(() =>
                              _exams.removeWhere((x) => x['id'] == e['id']));
                          await _persist();
                        }, out: true),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  String _remaining(DateTime at) {
    final d = at.difference(DateTime.now());
    if (d.isNegative) return tr('0 يوم 0 ساعة 0 دقيقة');
    final days = d.inDays;
    final hours = d.inHours % 24;
    final mins = d.inMinutes % 60;
    return tr('$days يوم $hours ساعة $mins دقيقة');
  }

  int _daysLeft(DateTime at) => at.difference(DateTime.now()).inDays;

  String _dayLabel(DateTime d) {
    final names = [
      tr('الاثنين'),
      tr('الثلاثاء'),
      tr('الأربعاء'),
      tr('الخميس'),
      tr('الجمعة'),
      tr('السبت'),
      tr('الأحد')
    ];
    final months = [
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
    return '${names[d.weekday - 1]} ${d.day} ${months[d.month - 1]}';
  }
}

// ---------------------------------------------------------------------------
// مخطط المذاكرة الأسبوعي
// ---------------------------------------------------------------------------

class PlannerView extends StatefulWidget {
  const PlannerView({super.key});

  @override
  State<PlannerView> createState() => _PlannerViewState();
}

class _PlannerViewState extends State<PlannerView> {
  final _title = TextEditingController();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  int _day = 0;
  TimeOfDay? _time;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final env = await plannerEnvelope();
    if (!mounted) return;
    setState(() {
      _items = listOf(env['items']).map(mapOf).toList();
      _loading = false;
    });
  }

  Future<void> _persist() => plannerSave(items: _items);

  String get _timeText {
    final t = _time;
    if (t == null) return tr('الوقت');
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final done = _items.where((i) => i['done'] == true).length;
    final pct = _items.isEmpty ? 0 : (done * 100 / _items.length).round();
    return ToolPage(
      title: tr('مخطط المذاكرة الأسبوعي'),
      subtitle: tr('وزّع مذاكرتك على الأسبوع وعلّم اللي خلصته.'),
      child: Column(
        children: [
          if (_loading)
            const LoadingBox()
          else ...[
            CardBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('إنجاز الأسبوع: $pct% ($done من ${_items.length})'),
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                        value: pct / 100,
                        minHeight: 12,
                        backgroundColor: Theme2.softBrand,
                        valueColor:
                            AlwaysStoppedAnimation(Theme2.primary)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            CardBox(
              child: Column(
                children: [
                  DropdownButtonFormField<int>(
                    value: _day,
                    decoration: toolField(tr('اليوم')),
                    items: [
                      for (var i = 0; i < toolWeekDays.length; i++)
                        DropdownMenuItem(
                            value: i, child: Text(toolWeekDays[i]))
                    ],
                    onChanged: (v) => setState(() => _day = v ?? 0),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                      enableInteractiveSelection: false,
                      controller: _title,
                      textAlign: TextAlign.right,
                      decoration: toolField(tr('المادة / المهمة'))),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: () async {
                          final t = await showTimePicker(
                              context: context,
                              initialTime:
                                  const TimeOfDay(hour: 9, minute: 0));
                          if (t != null) setState(() => _time = t);
                        },
                        child: Text(_timeText),
                      ),
                      const Spacer(),
                      toolButton(tr('إضافة'), () async {
                        final t = _title.text.trim();
                        if (t.isEmpty) return;
                        setState(() {
                          _items.add({
                            'id': toolUid(),
                            'day': _day,
                            'title': t,
                            'time': _time == null ? '' : _timeText,
                            'done': false,
                          });
                          _title.clear();
                        });
                        await _persist();
                      }),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (var d = 0; d < toolWeekDays.length; d++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: CardBox(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(toolWeekDays[d],
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w800)),
                      if (_items
                          .where((i) => intOf(i['day']) == d)
                          .isEmpty)
                        Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(tr('يوم راحة 😌'),
                              style: TextStyle(
                                  fontSize: 12, color: Theme2.muted)),
                        ),
                      for (final i in _items.where((i) => intOf(i['day']) == d))
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(
                            children: [
                              Checkbox(
                                value: i['done'] == true,
                                onChanged: (v) async {
                                  setState(() => i['done'] = v == true);
                                  await _persist();
                                },
                              ),
                              Expanded(
                                child: Text(
                                    '${strOf(i['time']).isEmpty ? '' : '${strOf(i['time'])} · '}'
                                    '${strOf(i['title'])}',
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: i['done'] == true
                                            ? Theme2.muted
                                            : Theme2.text,
                                        decoration: i['done'] == true
                                            ? TextDecoration.lineThrough
                                            : null)),
                              ),
                              toolButton(tr('حذف'), () async {
                                setState(() => _items
                                    .removeWhere((x) => x['id'] == i['id']));
                                await _persist();
                              }, out: true),
                            ],
                          ),
                        ),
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

// ---------------------------------------------------------------------------
// متتبع الدرجات
// ---------------------------------------------------------------------------

class GradesView extends StatefulWidget {
  const GradesView({super.key});

  @override
  State<GradesView> createState() => _GradesViewState();
}

class _GradesViewState extends State<GradesView> {
  final _subject = TextEditingController();
  final _title = TextEditingController();
  final _score = TextEditingController();
  final _outOf = TextEditingController(text: '100');
  List<Map<String, dynamic>> _gs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _subject.dispose();
    _title.dispose();
    _score.dispose();
    _outOf.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final data = await toolLoad('grades', []);
    if (!mounted) return;
    setState(() {
      _gs = listOf(data).map(mapOf).toList();
      _loading = false;
    });
  }

  Future<void> _persist() => toolSave('grades', _gs);

  double _pct(Map<String, dynamic> g) {
    final out = numOf(g['outOf']) ?? 0;
    if (out <= 0) return 0;
    return (numOf(g['score']) ?? 0) * 100 / out;
  }

  @override
  Widget build(BuildContext context) {
    final avg = _gs.isEmpty
        ? 0
        : (_gs.map(_pct).reduce((a, b) => a + b) / _gs.length).round();
    final subjects = _gs.map((g) => strOf(g['subject'])).toSet().toList();
    return ToolPage(
      title: tr('متتبع الدرجات'),
      subtitle: tr('سجّل درجات امتحاناتك واعرف متوسطك.'),
      child: Column(
        children: [
          if (_loading)
            const LoadingBox()
          else ...[
            CardBox(
              child: Column(
                children: [
                  Text(tr('متوسطك العام'),
                      style: TextStyle(fontSize: 12.5, color: Theme2.muted)),
                  Text(_gs.isEmpty ? '—' : '$avg%',
                      style: TextStyle(
                          fontSize: 42,
                          fontWeight: FontWeight.w800,
                          color: Theme2.primary)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            CardBox(
              child: Column(
                children: [
                  TextField(
                      enableInteractiveSelection: false,
                      controller: _subject,
                      textAlign: TextAlign.right,
                      decoration: toolField(tr('المادة'))),
                  const SizedBox(height: 8),
                  TextField(
                      enableInteractiveSelection: false,
                      controller: _title,
                      textAlign: TextAlign.right,
                      decoration: toolField(tr('اسم الامتحان'))),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                            enableInteractiveSelection: false,
                            controller: _score,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.right,
                            decoration: toolField(tr('الدرجة'))),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                            enableInteractiveSelection: false,
                            controller: _outOf,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.right,
                            decoration: toolField(tr('من'))),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: toolButton(tr('إضافة'), () async {
                      final s = _subject.text.trim();
                      final v = double.tryParse(_score.text.trim());
                      final o = double.tryParse(_outOf.text.trim());
                      if (s.isEmpty || v == null || o == null || o <= 0) return;
                      if (v < 0 || v > o) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                                content: Text(
                                    tr('اكتب المادة ودرجة صحيحة (من 0 للدرجة النهائية)'))));
                        return;
                      }
                      setState(() {
                        _gs.add({
                          'id': toolUid(),
                          'subject': s,
                          'title': _title.text.trim(),
                          'score': v,
                          'outOf': o,
                        });
                        _subject.clear();
                        _title.clear();
                        _score.clear();
                        _outOf.text = '100';
                      });
                      await _persist();
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_gs.isEmpty)
              CardBox(child: toolEmpty('📊', tr('لسه مفيش درجات مسجلة')))
            else
              for (final s in subjects)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: CardBox(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(s,
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800)),
                            const Spacer(),
                            Text(
                                tr('متوسط ${(_gs.where((g) => strOf(g['subject']) == s).map(_pct).reduce((a, b) => a + b) / _gs.where((g) => strOf(g['subject']) == s).length).round()}%'),
                                style: TextStyle(
                                    fontSize: 11.5, color: Theme2.primary)),
                          ],
                        ),
                        for (final g in _gs.where((g) => strOf(g['subject']) == s))
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                      tr('${strOf(g['title']).isEmpty ? 'امتحان' : strOf(g['title'])} · '
                                      '${numOf(g['score']) ?? 0}/${numOf(g['outOf']) ?? 0} '
                                      '(${_pct(g).round()}%)'),
                                      style: const TextStyle(fontSize: 12.5)),
                                ),
                                toolButton(tr('حذف'), () async {
                                  setState(() => _gs
                                      .removeWhere((x) => x['id'] == g['id']));
                                  await _persist();
                                }, out: true),
                              ],
                            ),
                          ),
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

// ---------------------------------------------------------------------------
// الملاحظات السريعة
// ---------------------------------------------------------------------------

class NotesView extends StatefulWidget {
  const NotesView({super.key});

  @override
  State<NotesView> createState() => _NotesViewState();
}

class _NotesViewState extends State<NotesView> {
  final _text = TextEditingController();
  List<Map<String, dynamic>> _notes = [];
  List<Map<String, dynamic>> _lessons = [];
  bool _loading = true;
  String _lessonId = '';
  Map<String, dynamic>? _edit;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final data = await toolLoad('notes', []);
    List<Map<String, dynamic>> lessons = [];
    try {
      final r = await Api.get('/api/student/my-lessons');
      lessons = listOf(r['lessons']).map(mapOf).toList();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _notes = listOf(data).map(mapOf).toList();
      _lessons = lessons;
      _loading = false;
    });
  }

  Future<void> _persist() => toolSave('notes', _notes);

  @override
  Widget build(BuildContext context) {
    final shown = _notes.reversed.toList();
    return ToolPage(
      title: tr('الملاحظات السريعة'),
      subtitle: tr('اكتب ملاحظتك واربطها بدرس معين عشان ترجعلها بسهولة.'),
      child: Column(
        children: [
          if (_loading)
            const LoadingBox()
          else ...[
            CardBox(
              child: Column(
                children: [
                  TextField(
                    enableInteractiveSelection: false,
                    controller: _text,
                    minLines: 3,
                    maxLines: 6,
                    textAlign: TextAlign.right,
                    decoration: toolField(tr('اكتب ملاحظتك هنا...')),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _lessonId,
                    isExpanded: true,
                    decoration: toolField(tr('اربطها بدرس')),
                    items: [
                      DropdownMenuItem(
                          value: '', child: Text(tr('بدون ربط بدرس'))),
                      for (final l in _lessons)
                        DropdownMenuItem(
                            value: strOf(l['id']),
                            child: Text(
                                '${strOf(l['courseTitle'])} · ${strOf(l['title'])}',
                                overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _lessonId = v ?? ''),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: toolButton(
                        _edit == null ? tr('حفظ الملاحظة') : tr('حفظ التعديل'), () async {
                      final t = _text.text.trim();
                      if (t.isEmpty) return;
                      setState(() {
                        if (_edit != null) {
                          _edit!['text'] = t;
                          _edit!['lessonId'] = _lessonId;
                          _edit = null;
                        } else {
                          _notes.add({
                            'id': toolUid(),
                            'text': t,
                            'lessonId': _lessonId,
                            'at': DateTime.now().toIso8601String(),
                          });
                        }
                        _text.clear();
                        _lessonId = '';
                      });
                      await _persist();
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_notes.isEmpty)
              CardBox(child: toolEmpty('📝', tr('لسه مفيش ملاحظات')))
            else
              for (final n in shown)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: CardBox(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(strOf(n['text']),
                            style: const TextStyle(fontSize: 13.5, height: 1.7)),
                        if (strOf(n['lessonId']).isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                              '🔗 ${_lessonLabel(strOf(n['lessonId']))}',
                              style: TextStyle(
                                  fontSize: 11.5, color: Theme2.primary)),
                        ],
                        const SizedBox(height: 2),
                        Text(_stamp(strOf(n['at'])),
                            style: TextStyle(
                                fontSize: 10.5, color: Theme2.muted)),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            if (strOf(n['lessonId']).isNotEmpty)
                              toolButton(tr('افتح الدرس'), () async {
                                final l = _lessons.firstWhere(
                                    (x) => strOf(x['id']) == strOf(n['lessonId']),
                                    orElse: () => <String, dynamic>{});
                                if (l.isEmpty) return;
                                if (!context.mounted) return;
                                Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => CourseDetailView(
                                        courseId: strOf(l['courseId']),
                                        title: strOf(l['courseTitle']))));
                              }),
                            const Spacer(),
                            toolButton(tr('تعديل'), () {
                              setState(() {
                                _edit = n;
                                _text.text = strOf(n['text']);
                                _lessonId = strOf(n['lessonId']);
                              });
                            }, out: true),
                            const SizedBox(width: 4),
                            toolButton(tr('حذف'), () async {
                              setState(() =>
                                  _notes.removeWhere((x) => x['id'] == n['id']));
                              await _persist();
                            }, out: true),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }

  String _lessonLabel(String id) {
    final l = _lessons.firstWhere((x) => strOf(x['id']) == id,
        orElse: () => <String, dynamic>{});
    if (l.isEmpty) return tr('درس');
    return '${strOf(l['courseTitle'])} · ${strOf(l['title'])}';
  }

  String _stamp(String iso) {
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return iso;
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return tr('${d.day}/${d.month}/${d.year} $h:$m ${d.hour < 12 ? 'ص' : 'م'}');
  }
}

// ---------------------------------------------------------------------------
// تحدي النحو اليومي
// ---------------------------------------------------------------------------

class GrammarView extends StatefulWidget {
  const GrammarView({super.key});

  @override
  State<GrammarView> createState() => _GrammarViewState();
}

class _GrammarViewState extends State<GrammarView> {
  Map<String, dynamic> _d = const {};
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = await Api.get('/api/student/grammar/today');
      if (!mounted) return;
      setState(() {
        _d = r;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _d = {'empty': true, 'message': e is ApiException ? e.message : ''};
        _loading = false;
      });
    }
  }

  Future<void> _answer(int pick) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await Api.post('/api/student/grammar/answer',
          {'pick': pick, 'qid': strOf(_d['qid'])});
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e is ApiException ? e.message : tr('حصل خطأ'))));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final answered = boolOf(_d['answered']) == true;
    final answer = intOf(_d['answer']);
    final picked = intOf(_d['picked']);
    return ToolPage(
      title: tr('تحدي النحو اليومي'),
      subtitle: tr('سؤال جديد كل يوم. الإجابة الصح بـ 10 نقاط، والمحاولة بنقطتين.'),
      child: _loading
          ? const LoadingBox()
          : boolOf(_d['empty']) == true
              ? CardBox(
                  child: Column(
                    children: [
                      const Text('📚', style: TextStyle(fontSize: 40)),
                      const SizedBox(height: 8),
                      Text(strOf(_d['message']),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text(
                          tr('نقاطك من التحدي: ${intOf(_d['points']) ?? 0} · '
                          'عدد الأيام اللي لعبتها: ${intOf(_d['played']) ?? 0}'),
                          style: TextStyle(
                              fontSize: 11.5, color: Theme2.muted)),
                    ],
                  ),
                )
              : Column(
                  children: [
                    CardBox(
                      child: Row(
                        children: [
                          Text(tr('⭐ نقاطك من التحدي: ${intOf(_d['points']) ?? 0}'),
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w800)),
                          const Spacer(),
                          Text(tr('أيام لعبتها: ${intOf(_d['played']) ?? 0}'),
                              style: TextStyle(
                                  fontSize: 11, color: Theme2.muted)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    CardBox(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(strOf(_d['q']),
                              style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: Theme2.navy)),
                          const SizedBox(height: 12),
                          for (var i = 0;
                              i < listOf(_d['options']).length;
                              i++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: OutlinedButton(
                                onPressed:
                                    answered ? null : () => _answer(i),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: answered && i == answer
                                      ? Theme2.softOk
                                      : answered && i == picked
                                          ? Theme2.softDanger
                                          : Theme2.card,
                                  side: BorderSide(
                                      color: answered && i == answer
                                          ? const Color(0xFF16A34A)
                                          : answered && i == picked
                                              ? const Color(0xFFEF4444)
                                              : Theme2.border),
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                ),
                                child: Text('${listOf(_d['options'])[i]}',
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(fontSize: 13.5)),
                              ),
                            ),
                          if (answered) ...[
                            const SizedBox(height: 4),
                            Text(
                                boolOf(_d['correct']) == true
                                    ? tr('🎉 إجابة صحيحة! +10 نقاط')
                                    : tr('💪 محاولة حلوة، +2 نقطة'),
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: boolOf(_d['correct']) == true
                                        ? const Color(0xFF16A34A)
                                        : Theme2.primary)),
                            const SizedBox(height: 4),
                            Text(strOf(_d['why']),
                                style: TextStyle(
                                    fontSize: 12.5, color: Theme2.text)),
                            const SizedBox(height: 4),
                            Text(tr('ارجع بكرة لسؤال جديد'),
                                style: TextStyle(
                                    fontSize: 11, color: Theme2.muted)),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}

// ---------------------------------------------------------------------------
// الهدف اليومي وسلسلة المذاكرة
// ---------------------------------------------------------------------------

class GoalsView extends StatefulWidget {
  const GoalsView({super.key});

  @override
  State<GoalsView> createState() => _GoalsViewState();
}

class _GoalsViewState extends State<GoalsView> {
  final _target = TextEditingController();
  Map<String, dynamic> _log = {};
  int _goal = 30;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _target.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final data = mapOf(await toolLoad('goals', {'target': 30, 'log': {}}));
    if (!mounted) return;
    setState(() {
      _goal = intOf(data['target']) ?? 30;
      _log = Map<String, dynamic>.from(mapOf(data['log']));
      _target.text = '$_goal';
      _loading = false;
    });
  }

  Future<void> _persist() => toolSave('goals', {'target': _goal, 'log': _log});

  int _streak() {
    var n = 0;
    var d = DateTime.now();
    if ((intOf(_log[toolDay(d)]) ?? 0) < _goal) {
      d = d.subtract(const Duration(days: 1));
    }
    while ((intOf(_log[toolDay(d)]) ?? 0) >= _goal) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final today = intOf(_log[toolDay()]) ?? 0;
    final pct = _goal <= 0 ? 0 : ((today * 100) / _goal).clamp(0, 100).round();
    final streak = _streak();
    return ToolPage(
      title: tr('الهدف اليومي وسلسلة المذاكرة'),
      subtitle: tr('حدد كام دقيقة هتذاكر كل يوم، وسجّل اللي ذاكرته وحافظ على السلسلة.'),
      child: _loading
          ? const LoadingBox()
          : Column(
              children: [
                CardBox(
                  child: Column(
                    children: [
                      Text(streak >= 7 ? '🏆' : '🔥',
                          style: const TextStyle(fontSize: 34)),
                      Text(tr('$streak ${streak == 1 ? 'يوم' : 'أيام'} متواصلة'),
                          style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: Theme2.primary)),
                      const SizedBox(height: 10),
                      Text(tr('$today من $_goal دقيقة النهاردة'),
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                            value: pct / 100,
                            minHeight: 14,
                            backgroundColor: Theme2.softBrand,
                            valueColor: AlwaysStoppedAnimation(
                                Theme2.primary)),
                      ),
                      if (pct >= 100)
                        Padding(
                          padding: EdgeInsets.only(top: 10),
                          child: Text(tr('🎉 حققت هدف النهاردة، برافو!'),
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: Theme2.ok)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                CardBox(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final m in [15, 30, 60])
                        toolButton(tr('+$m دقيقة'), () async {
                          final k = toolDay();
                          setState(() => _log[k] = (intOf(_log[k]) ?? 0) + m);
                          await _persist();
                        }),
                      toolButton(tr('↩ تصفير النهاردة'), () async {
                        setState(() => _log[toolDay()] = 0);
                        await _persist();
                      }, out: true),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                CardBox(
                  child: Row(
                    children: [
                      Text(tr('هدفي اليومي (دقيقة):'),
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w700)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                            enableInteractiveSelection: false,
                            controller: _target,
                            keyboardType: TextInputType.number,
                            decoration: toolField('30')),
                      ),
                      const SizedBox(width: 8),
                      toolButton(tr('حفظ الهدف'), () async {
                        final v = int.tryParse(_target.text.trim());
                        if (v == null || v < 5 || v > 600) return;
                        setState(() => _goal = v);
                        await _persist();
                      }, out: true),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                CardBox(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('آخر 7 أيام'),
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          for (var i = 6; i >= 0; i--)
                            Expanded(
                              child: Builder(builder: (_) {
                                final d = DateTime.now()
                                    .subtract(Duration(days: i));
                                final m = intOf(_log[toolDay(d)]) ?? 0;
                                final h = _goal <= 0
                                    ? 0.0
                                    : ((m * 100) / _goal).clamp(0, 100).toDouble();
                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 3),
                                  child: Column(
                                    children: [
                                      SizedBox(
                                        height: 70,
                                        child: Align(
                                          alignment: Alignment.bottomCenter,
                                          child: FractionallySizedBox(
                                            heightFactor: (h / 100).clamp(0.09, 1),
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: m >= _goal
                                                    ? Theme2.ok
                                                    : Theme2.secondary,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(toolWeekDays[(d.weekday + 1) % 7],
                                          style: TextStyle(
                                              fontSize: 9,
                                              color: Theme2.muted)),
                                    ],
                                  ),
                                );
                              }),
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
}
