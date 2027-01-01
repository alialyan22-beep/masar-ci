import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import 'live.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

/// «التقويم» — the month calendar the web dashboard draws, built from the same
/// data: live sessions from /api/student/live (and any exam that carries a
/// date). Nothing is invented here: a day is marked only when the platform
/// gives that item a date.
class CalendarView extends StatefulWidget {
  const CalendarView({super.key});

  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarEvent {
  _CalendarEvent(this.date, this.title, this.kind, this.subtitle);
  final DateTime date;
  final String title;
  final String kind; // 'session' or 'exam'
  final String subtitle;
}

class _CalendarViewState extends State<CalendarView> {
  late DateTime _month;
  DateTime? _selected;
  List<_CalendarEvent>? _events;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _load();
  }

  Future<void> _load() async {
    final events = <_CalendarEvent>[];
    String? error;
    try {
      final live = await Api.get('/api/student/live');
      for (final s in listOf(live['sessions'])) {
        final m = mapOf(s);
        final at = _parse(strOf(m['startsAt']));
        if (at == null) continue;
        final mins = intOf(m['duration']);
        events.add(_CalendarEvent(
            at,
            strOf(m['title']).isEmpty ? tr('حصة مباشرة') : strOf(m['title']),
            'session',
            mins == null ? '' : tr('المدة: $mins دقيقة')));
      }
    } catch (e) {
      error = e.toString();
    }
    try {
      final exams = await Api.get('/api/student/exams');
      for (final e in listOf(exams['exams'])) {
        final m = mapOf(e);
        final at = _parse(strOf(m['startsAt'])) ??
            _parse(strOf(m['scheduledAt'])) ??
            _parse(strOf(m['date']));
        if (at == null) continue;
        final mins = intOf(m['duration']);
        events.add(_CalendarEvent(
            at, strOf(m['title']), 'exam', mins == null ? '' : tr('$mins دقيقة')));
      }
    } catch (e) {
      error ??= e.toString();
    }
    events.sort((a, b) => a.date.compareTo(b.date));
    if (!mounted) return;
    setState(() {
      _events = events;
      _error = error;
      _selected ??= events.isNotEmpty ? _dayOf(events.first.date) : null;
    });
  }

  static DateTime? _parse(String raw) {
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toLocal();
  }

  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  List<_CalendarEvent> get _dayEvents {
    final day = _selected;
    if (day == null) return [];
    return [
      for (final e in _events ?? <_CalendarEvent>[])
        if (_dayOf(e.date) == day) e,
    ];
  }

  bool _hasEvent(DateTime day, String kind) {
    for (final e in _events ?? <_CalendarEvent>[]) {
      if (e.kind == kind && _dayOf(e.date) == day) return true;
    }
    return false;
  }

  void _shiftMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
  }

  static List<String> get _monthNames => [
    tr('يناير'), tr('فبراير'), tr('مارس'), tr('أبريل'), tr('مايو'), tr('يونيو'),
    tr('يوليو'), tr('أغسطس'), tr('سبتمبر'), tr('أكتوبر'), tr('نوفمبر'), tr('ديسمبر'),
  ];

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('التقويم'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          CardBox(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => _shiftMonth(-1),
                      icon: const Icon(Icons.chevron_right),
                      tooltip: tr('الشهر السابق'),
                    ),
                    Expanded(
                      child: Text('${_monthNames[_month.month - 1]} ${_month.year}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Theme2.text)),
                    ),
                    IconButton(
                      onPressed: () => _shiftMonth(1),
                      icon: const Icon(Icons.chevron_left),
                      tooltip: tr('الشهر التالي'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    // Saturday first, then Sunday…Friday, and full enough
                    // names that no letter is left to guess (Ali, 1 Jan: the
                    // single letters read as gibberish).
                    for (final d in [
                      tr('سبت'),
                      tr('أحد'),
                      tr('اثنين'),
                      tr('ثلاثاء'),
                      tr('أربع'),
                      tr('خميس'),
                      tr('جمعة')
                    ])
                      Expanded(
                        child: Text(d,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Theme2.muted)),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                ..._monthRows(context),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _legend(Theme2.primary, tr('حصة')),
                    const SizedBox(width: 16),
                    _legend(Theme2.danger, tr('امتحان')),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_error != null)
            MessageView(
              icon: '⚠️',
              title: tr('مش قادر أحمّل المواعيد'),
              detail: _error!,
            )
          else if (_events == null)
            const LoadingBox()
          else if (_dayEvents.isEmpty)
            MessageView(
              icon: '🎈',
              title: tr('مفيش مواعيد في اليوم ده'),
              detail: tr('اختار يوم فيه نقطة ملوّنة عشان تشوف مواعيده.'),
            )
          else
            for (final e in _dayEvents)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _eventCard(e),
              ),
        ],
      ),
    );
  }

  List<Widget> _monthRows(BuildContext context) {
    final first = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    // Saturday-first grid: the header row starts with «سبت» (Ali, 1 Jan).
    final leading = (first.weekday + 1) % 7;
    final cells = <Widget>[];
    for (var i = 0; i < leading; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (var d = 1; d <= daysInMonth; d++) {
      final day = DateTime(_month.year, _month.month, d);
      final isSelected = _selected == day;
      final isToday = _dayOf(DateTime.now()) == day;
      cells.add(InkWell(
        onTap: () => setState(() => _selected = day),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          margin: const EdgeInsets.all(2),
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? Theme2.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: isToday && !isSelected
                ? Border.all(color: Theme2.primary.withOpacity(0.5))
                : null,
          ),
          child: Column(
            children: [
              Text('$d',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Colors.white : Theme2.text)),
              const SizedBox(height: 3),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_hasEvent(day, 'session'))
                    _dot(isSelected ? Colors.white : Theme2.primary),
                  if (_hasEvent(day, 'exam'))
                    _dot(isSelected ? Colors.white : Theme2.danger),
                ],
              ),
            ],
          ),
        ),
      ));
    }
    final rows = <Widget>[];
    for (var i = 0; i < cells.length; i += 7) {
      final slice = cells.sublist(i, i + 7 > cells.length ? cells.length : i + 7);
      rows.add(Row(
        children: [
          for (final c in slice) Expanded(child: c),
          for (var j = slice.length; j < 7; j++) const Expanded(child: SizedBox.shrink()),
        ],
      ));
    }
    return rows;
  }

  Widget _dot(Color color) => Container(
        width: 5,
        height: 5,
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );

  Widget _legend(Color color, String label) => Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(fontSize: 11.5, color: Theme2.muted)),
        ],
      );

  Widget _eventCard(_CalendarEvent e) {
    final isSession = e.kind == 'session';
    final time = Fmt.dayTime(e.date.toIso8601String());
    return CardBox(
      onTap: isSession
          ? () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LiveListView()))
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(isSession ? Icons.videocam : Icons.description,
              size: 20, color: isSession ? Theme2.primary : Theme2.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Theme2.text)),
                Text(
                    e.subtitle.isEmpty ? time : '$time • ${e.subtitle}',
                    style: TextStyle(fontSize: 12, color: Theme2.muted)),
              ],
            ),
          ),
          if (isSession)
            Icon(Icons.chevron_left, size: 16, color: Theme2.muted),
        ],
      ),
    );
  }
}
