import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../platform.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import 'tools_study.dart';
import '../i18n.dart';

// ---------------------------------------------------------------------------
// Shared storage: the seven study tools keep the student's data on the
// platform itself (/api/student/tooldata/<key>), exactly like the website.
// ---------------------------------------------------------------------------

Future<dynamic> toolLoad(String key, dynamic fallback) async {
  try {
    final r = await Api.get('/api/student/tooldata/$key');
    return r['data'] ?? fallback;
  } catch (_) {
    return fallback;
  }
}

Future<void> toolSave(String key, dynamic data) async {
  await Api.put('/api/student/tooldata/$key', {'data': data});
}

/// «مخطط المذاكرة الأسبوعي» and «قائمة المهام» share the platform's `planner`
/// tool record, so both the weekly plan and the task list live on the server
/// and survive a reinstall — nothing is kept on the phone only.
Future<Map<String, dynamic>> plannerEnvelope() async {
  final d = await toolLoad('planner', null);
  if (d is Map) {
    final m = Map<String, dynamic>.from(d);
    if (m['items'] is List || m['tasks'] is Map) return m;
  }
  if (d is List) return <String, dynamic>{'items': d};
  return <String, dynamic>{
    'items': <dynamic>[],
    'tasks': <String, dynamic>{
      'a': <String>[],
      'b': <String>[],
      'c': <String>[]
    },
  };
}

Future<void> plannerSave(
    {List<dynamic>? items, Map<String, List<String>>? tasks}) async {
  final cur = await plannerEnvelope();
  final next = <String, dynamic>{...cur};
  if (items != null) next['items'] = items;
  if (tasks != null) next['tasks'] = tasks;
  await toolSave('planner', next);
}

String toolDay([DateTime? d]) {
  final x = d ?? DateTime.now();
  return '${x.year}-${x.month.toString().padLeft(2, '0')}-'
      '${x.day.toString().padLeft(2, '0')}';
}

DateTime toolAddDays(int n) => DateTime.now().add(Duration(days: n));

String toolUid() =>
    DateTime.now().microsecondsSinceEpoch.toString() +
    (1000 + (DateTime.now().millisecond)).toString();

/// السبت … الجمعة, the week the platform's planner uses.
List<String> get toolWeekDays => [
      tr('السبت'),
      tr('الأحد'),
      tr('الاثنين'),
      tr('الثلاثاء'),
      tr('الأربعاء'),
      tr('الخميس'),
      tr('الجمعة'),
    ];

/// Same illustrations the platform puts on its tool cards (/img/tools/*.svg).
class ToolDef {
  const ToolDef(this.id, this.asset, this.title, this.description, this.open);
  final String id;
  final String asset;
  final String title;
  final String description;
  final WidgetBuilder open;
}

/// The tools the platform controls (app.tools): a title, a description, an
/// image and an order per id. Anything it does not send keeps the shipped
/// wording, so a missing block changes nothing.
List<ToolDef> studyTools() {
  // Two of the platform's ids differ from the app's own names.
  const alias = <String, String>{'cards': 'flashcards', 'streak': 'goals'};
  final remote = <String, Map<String, dynamic>>{
    for (final t in Api.appTools)
      if (strOf(t['id']).isNotEmpty)
        (alias[strOf(t['id'])] ?? strOf(t['id'])): t
  };
  final order = <String, int>{};
  for (var i = 0; i < kStudyTools.length; i++) {
    order[kStudyTools[i].id] = i;
  }
  final list = <ToolDef>[];
  for (final base in kStudyTools) {
    final r = remote[base.id] ?? const <String, dynamic>{};
    if (boolOf(r['show']) == false) continue;
    final img = strOf(r['image']).trim();
    final title = strOf(r['title']).trim().isEmpty
        ? strOf(r['label']).trim()
        : strOf(r['title']).trim();
    final desc = strOf(r['desc']).trim().isEmpty
        ? strOf(r['text']).trim()
        : strOf(r['desc']).trim();
    list.add(ToolDef(
      base.id,
      // The platform sends every tool with an empty image, so an empty value
      // means "no picture", not "no asset": keep the drawing the app ships.
      img.isEmpty ? base.asset : img,
      title.isEmpty ? base.title : title,
      desc.isEmpty ? base.description : desc,
      base.open,
    ));
    final o = intOf(r['order']);
    if (o != null) order[base.id] = o;
  }
  list.sort((a, b) => (order[a.id] ?? 0).compareTo(order[b.id] ?? 0));
  return list;
}

final List<ToolDef> kStudyTools = [
  ToolDef(
      'flashcards',
      'assets/tools/flashcards.png',
      tr('بطاقات الحفظ'),
      tr('احفظ بالبطاقات ومراجعة متباعدة تذكرك في الوقت المناسب'),
      (_) => const FlashcardsView()),
  ToolDef(
      'countdown',
      'assets/tools/countdown.png',
      tr('العد التنازلي للامتحان'),
      tr('عدّاد للأيام والساعات المتبقية على امتحانك القادم'),
      (_) => const CountdownView()),
  ToolDef(
      'planner',
      'assets/tools/planner.png',
      tr('مخطط المذاكرة الأسبوعي'),
      tr('وزّع مذاكرتك على أيام الأسبوع وتابع إنجازك'),
      (_) => const PlannerView()),
  ToolDef('grades', 'assets/tools/grades.png', tr('متتبع الدرجات'),
      tr('سجّل درجاتك واعرف متوسطك في كل مادة'), (_) => const GradesView()),
  ToolDef(
      'notes',
      'assets/tools/notes.png',
      tr('الملاحظات السريعة'),
      tr('اكتب ملاحظاتك واربطها بالدرس اللي بتذاكره'),
      (_) => const NotesView()),
  ToolDef('grammar', 'assets/tools/grammar.png', tr('تحدي النحو اليومي'),
      tr('سؤال نحو كل يوم وتكسب نقاط'), (_) => const GrammarView()),
  ToolDef('goals', 'assets/tools/goals.png', tr('الهدف اليومي وسلسلة المذاكرة'),
      tr('حدد هدفك كل يوم وحافظ على سلسلة أيامك'), (_) => const GoalsView()),
];

/// The «الأدوات» tab: the three tools the platform's page shows inline
/// (قائمة المهام، مؤقت الدراسة، نصيحة الصديق المرح) followed by the seven
/// study tools the platform keeps on their own pages.
class ToolsView extends StatefulWidget {
  const ToolsView({super.key});

  @override
  State<ToolsView> createState() => _ToolsViewState();
}

class _ToolsViewState extends State<ToolsView> {
  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('الأدوات'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 140),
        children: [
          Text(tr('أدوات تساعدك على المذاكرة'),
              style: TextStyle(fontSize: 13, color: Theme2.muted)),
          const SizedBox(height: 12),
          const TasksPanel(),
          const SizedBox(height: 14),
          const TimerPanel(),
          const SizedBox(height: 14),
          const TipPanel(),
          const SizedBox(height: 18),
          SectionTitle(tr('أدوات المذاكرة')),
          const SizedBox(height: 10),
          // The same grid as «كتبي» on a desktop window: three cards across
          // instead of one narrow column (Ali, 1 Jan).
          if (kIsDesktop)
            cardColumns(columns: 2, [
              for (final t in studyTools())
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _toolCard(context, t),
                ),
            ])
          else
            for (final t in studyTools())
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: CardBox(
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: t.open)),
                  child: Row(
                    children: [
                      // A platform picture when it sends one, the shipped
                      // drawing otherwise.
                      t.asset.startsWith('http')
                          ? RemoteImage(t.asset,
                              width: 46, height: 46, corner: 10)
                          : Image.asset(t.asset, width: 46, height: 46),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.title,
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(t.description,
                                style: TextStyle(
                                    fontSize: 11.5, color: Theme2.muted)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_left, size: 18, color: Theme2.muted),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  /// One study tool as a card of the grid.
  Widget _toolCard(BuildContext context, dynamic t) {
    return CardBox(
      onTap: () =>
          Navigator.of(context).push(MaterialPageRoute(builder: t.open)),
      child: Row(
        children: [
          t.asset.startsWith('http')
              ? RemoteImage(t.asset, width: 46, height: 46, corner: 10)
              : Image.asset(t.asset, width: 46, height: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.title,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(t.description,
                    style: TextStyle(fontSize: 11.5, color: Theme2.muted)),
              ],
            ),
          ),
          Icon(Icons.chevron_left, size: 18, color: Theme2.muted),
        ],
      ),
    );
  }
}

/// A panel heading with the platform's own illustration next to it.
Widget _panelTitle(String title, String asset) => Padding(
      padding: EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Image.asset(asset, width: 30, height: 30),
          SizedBox(width: 8),
          Expanded(
            child: Text(title,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Theme2.navy)),
          ),
        ],
      ),
    );

// ---------------------------------------------------------------------------
// قائمة المهام — the platform's three columns: للعمل / قيد التنفيذ / تم.
// ---------------------------------------------------------------------------

class TasksPanel extends StatefulWidget {
  const TasksPanel({super.key});

  @override
  State<TasksPanel> createState() => _TasksPanelState();
}

class _TasksPanelState extends State<TasksPanel> {
  static Map<String, String> get _names =>
      {'a': tr('للعمل'), 'b': tr('قيد التنفيذ'), 'c': tr('تم')};
  final _input = TextEditingController();
  Map<String, List<String>> _cols = {'a': [], 'b': [], 'c': []};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final env = await plannerEnvelope();
    final stored = env['tasks'];
    if (stored is Map) {
      final m = Map<String, dynamic>.from(stored);
      _cols = {
        for (final k in ['a', 'b', 'c'])
          k: ((m[k] as List?) ?? const []).map((e) => '$e').toList(),
      };
    } else {
      // One-time move: a list saved on this phone before tasks went to the
      // server is pushed up once, then the local copy is dropped.
      final p = await SharedPreferences.getInstance();
      final raw = p.getString('masar.tools.tasks.v1');
      if (raw != null) {
        try {
          final m = Map<String, dynamic>.from(jsonDecode(raw) as Map);
          _cols = {
            for (final k in ['a', 'b', 'c'])
              k: ((m[k] as List?) ?? const []).map((e) => '$e').toList(),
          };
          await plannerSave(tasks: _cols);
          await p.remove('masar.tools.tasks.v1');
        } catch (_) {}
      }
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _persist() => plannerSave(tasks: _cols);

  void _add() {
    final v = _input.text.trim();
    if (v.isEmpty) return;
    setState(() => _cols['a']!.add(v));
    _input.clear();
    _persist();
  }

  void _move(String k, int i) {
    setState(() {
      final t = _cols[k]!.removeAt(i);
      _cols[k == 'a' ? 'b' : 'c']!.add(t);
    });
    _persist();
  }

  void _delete(String k, int i) {
    setState(() => _cols[k]!.removeAt(i));
    _persist();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const CardBox(
          child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator())));
    }
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _panelTitle(tr('قائمة المهام'), 'assets/tools/tasks.png'),
          Row(
            children: [
              Expanded(
                child: TextField(
                  enableInteractiveSelection: false,
                  controller: _input,
                  textAlign: TextAlign.right,
                  onSubmitted: (_) => _add(),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: tr('مهمة جديدة'),
                    filled: true,
                    fillColor: Theme2.bg,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _add,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme2.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(tr('إضافة')),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final k in ['a', 'b', 'c']) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(_names[k]!,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Theme2.navy)),
                const SizedBox(width: 6),
                Text('${_cols[k]!.length}',
                    style: TextStyle(fontSize: 11, color: Theme2.muted)),
              ],
            ),
            if (_cols[k]!.isEmpty)
              Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(tr('مفيش حاجة هنا'),
                    style: TextStyle(fontSize: 11.5, color: Theme2.muted)),
              ),
            for (var i = 0; i < _cols[k]!.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: Theme2.bg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(_cols[k]![i],
                            style: TextStyle(
                                fontSize: 13,
                                color: k == 'c' ? Theme2.muted : Theme2.text,
                                decoration: k == 'c'
                                    ? TextDecoration.lineThrough
                                    : null)),
                      ),
                      if (k != 'c')
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => _move(k, i),
                          icon: Icon(Icons.arrow_back,
                              size: 18, color: Theme2.ok),
                          tooltip: tr('انقل'),
                        ),
                      const SizedBox(width: 10),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => _delete(k, i),
                        icon: Icon(Icons.close, size: 18, color: Theme2.danger),
                        tooltip: tr('حذف'),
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
// مؤقت الدراسة (بومودورو) — 25:00, ابدأ / إيقاف / إعادة.
// ---------------------------------------------------------------------------

class TimerPanel extends StatefulWidget {
  const TimerPanel({super.key});

  @override
  State<TimerPanel> createState() => _TimerPanelState();
}

class _TimerPanelState extends State<TimerPanel> {
  static const int _total = 25 * 60;
  int _left = _total;
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _toggle() {
    if (_tick != null) {
      _tick!.cancel();
      setState(() => _tick = null);
      return;
    }
    setState(() {
      _tick = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        setState(() => _left = _left > 0 ? _left - 1 : 0);
        if (_left == 0) {
          t.cancel();
          _tick = null;
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(tr('انتهى الوقت، خذ استراحة'))));
          }
        }
      });
    });
  }

  void _reset() {
    _tick?.cancel();
    setState(() {
      _tick = null;
      _left = _total;
    });
  }

  @override
  Widget build(BuildContext context) {
    final mm = (_left ~/ 60).toString().padLeft(2, '0');
    final ss = (_left % 60).toString().padLeft(2, '0');
    return CardBox(
      child: Column(
        children: [
          _panelTitle(tr('مؤقت الدراسة (بومودورو)'), 'assets/tools/timer.png'),
          Text('$mm:$ss',
              style: TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  color: Theme2.primary,
                  fontFeatures: [FontFeature.tabularFigures()])),
          SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _toggle,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme2.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(_tick == null ? tr('ابدأ') : tr('إيقاف')),
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: _reset,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme2.text,
                    backgroundColor: Theme2.bg,
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(tr('إعادة')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// نصيحة الصديق المرح — the platform's /api/tips, with its own fallback list.
// ---------------------------------------------------------------------------

class TipPanel extends StatefulWidget {
  const TipPanel({super.key});

  @override
  State<TipPanel> createState() => _TipPanelState();
}

class _TipPanelState extends State<TipPanel> {
  static List<String> get _fallback => [
        tr('ابدأ بأصعب مادة وأنت في أنشط حالاتك.'),
        tr('ذاكر 25 دقيقة ثم خذ راحة 5 دقائق.'),
        tr('الشرح لزميلك أفضل طريقة للحفظ.'),
        tr('نوم كافٍ ليلة الامتحان أهم من مراجعة إضافية.'),
      ];

  List<String> _tips = _fallback;
  int _i = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/api/tips');
      final list = listOf(r['tips']).map((e) => '$e').toList();
      if (list.isNotEmpty && mounted) {
        setState(() {
          _tips = list;
          _i = 0;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _panelTitle(tr('نصيحة الصديق المرح'), 'assets/tools/tip.png'),
          Text(_tips[_i % _tips.length],
              style: const TextStyle(fontSize: 14, height: 1.8)),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _i = (_i + 1) % _tips.length),
              child: Text(tr('نصيحة أخرى'),
                  style: TextStyle(
                      color: Theme2.primary, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}
