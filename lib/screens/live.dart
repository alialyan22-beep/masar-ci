import 'package:flutter/material.dart';

import '../api.dart';
import '../session.dart';
import '../main.dart' show openUrl, openWhatsApp;
import '../platform.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

class LiveListView extends StatefulWidget {
  const LiveListView({super.key, this.allPlatform = false});

  /// true: every session on the platform (/api/public/sessions).
  /// false: the student's own sessions (/api/student/live).
  final bool allPlatform;

  @override
  State<LiveListView> createState() => _LiveListViewState();
}

class _LiveListViewState extends State<LiveListView> {
  List<dynamic> _sessions = [];
  bool _loading = true;
  String? _error;
  String? _joining;

  /// The student's own branch, from the account's category: النيل / IGCSE /
  /// البكالوريا المصرية / American Diploma. Ali (30 Dec): the live list shows
  /// his branch only, every grade inside it, never another branch.
  String _myCategory = '';

  static String _norm(String v) => v
      .replaceAll('\u0640', '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .toLowerCase();

  Future<String> _categoryName() async {
    final id = strOf((Session.i.user ?? const <String, dynamic>{})['categoryId']);
    if (id.isEmpty) return '';
    try {
      final l = await Api.publicGet('/api/public/lookups');
      for (final c in listOf(l['categories'])) {
        final m = mapOf(c);
        if (strOf(m['id']) == id) return strOf(m['name']);
      }
    } catch (_) {}
    return '';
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
      final r = widget.allPlatform
          ? await Api.publicGet('/api/public/sessions')
          : await Api.get('/api/student/live');
      var sessions = listOf(r['sessions']);
      if (widget.allPlatform) {
        if (_myCategory.isEmpty) _myCategory = await _categoryName();
        if (_myCategory.isNotEmpty) {
          // A session with no branch set belongs to no other branch, so it
          // stays visible; one that names another branch never shows.
          final mine = _norm(_myCategory);
          sessions = sessions.where((s) {
            final cat = _norm(strOf(mapOf(s)['subject']));
            return cat.isEmpty || cat == mine;
          }).toList();
        }
      }
      if (!mounted) return;
      setState(() {
        _sessions = sessions;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : tr('مش قادر أحمّل الحصص');
        _loading = false;
      });
    }
  }

  Future<void> _join(String id) async {
    setState(() => _joining = id);
    try {
      final r = await Api.post('/api/student/live/$id/join');
      final meeting = strOf(r['meetingUrl']);
      if (meeting.isNotEmpty) {
        await openUrl(meeting);
      } else if (boolOf(r['pending']) == true) {
        setState(() =>
            _error = kIsIOS
                ? tr('الجلسة دي مش متاحة على حسابك دلوقتي. لو محتاج مساعدة كلّم الدعم.')
                : tr('الجلسة محتاجة اشتراك — اسأل عن الاشتراك.'));
      } else {
        setState(() => _error = tr('لم يتم إضافة رابط الاجتماع بعد'));
      }
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = tr('تعذر فتح الجلسة'));
    } finally {
      if (mounted) setState(() => _joining = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: widget.allPlatform ? tr('الجلسات المباشرة') : tr('جلساتي المباشرة'),
      child: RefreshIndicator(
        color: Theme2.primary,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
          children: [
            if (_loading)
              const LoadingBox()
            else if (_error != null && _sessions.isEmpty)
              MessageView(
                title: tr('مش قادر أحمّل الحصص'),
                detail: _error,
                actionTitle: tr('جرب تاني'),
                onAction: _load,
              )
            else ...[
              // Ali (2 Jan): even with no sessions the three sections stay on
              // the page, each saying the platform's own empty line.
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(_error!,
                      style: TextStyle(
                          color: Theme2.danger,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ),
              // Ali (2 Jan): the platform splits the list into «مباشر الآن»،
              // «قادمة» و«منتهية», each with its own count and the platform's
              // own empty line, in that order.
              for (final section in _sections())
                ..._sectionBlock(section.$1, section.$2),
            ],
          ],
        ),
      ),
    );
  }


  /// «مباشر الآن» / «قادمة» / «منتهية»: a session is live while the clock is
  /// between its start and its start plus its own duration.
  List<(String, List<Map<String, dynamic>>)> _sections() {
    final now = DateTime.now();
    final live = <Map<String, dynamic>>[];
    final next = <Map<String, dynamic>>[];
    final done = <Map<String, dynamic>>[];
    for (final raw in _sessions) {
      final s = mapOf(raw);
      final start = DateTime.tryParse(strOf(s['startsAt']));
      if (start == null) {
        next.add(s);
        continue;
      }
      final minutes = intOf(s['duration']) ?? 60;
      final end = start.add(Duration(minutes: minutes));
      if (now.isAfter(end)) {
        done.add(s);
      } else if (now.isBefore(start)) {
        next.add(s);
      } else {
        live.add(s);
      }
    }
    next.sort((a, b) => strOf(a['startsAt']).compareTo(strOf(b['startsAt'])));
    done.sort((a, b) => strOf(b['startsAt']).compareTo(strOf(a['startsAt'])));
    return [
      (tr('مباشر الآن'), live),
      (tr('قادمة'), next),
      (tr('منتهية'), done),
    ];
  }

  List<Widget> _sectionBlock(
      String title, List<Map<String, dynamic>> items) {
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Row(
          children: [
            Text(title,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Theme2.navy)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Theme2.primary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text('${items.length}',
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Theme2.primary)),
            ),
          ],
        ),
      ),
      if (items.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 14, top: 2),
          child: Text(tr('لا توجد جلسات في هذا القسم حالياً'),
              style: TextStyle(fontSize: 12.5, color: Theme2.muted)),
        )
      else
        for (final s in items) _sessionCard(s),
    ];
  }

  /// A session the student has to subscribe to before it opens.
  bool _paid(Map<String, dynamic> s) =>
      boolOf(s['free']) != true && (numOf(s['price']) ?? 0) > 0;

  /// الجريد · الفئة · المادة · المدرس, each one only when the platform has it.
  List<String> _sessionMeta(Map<String, dynamic> s) {
    final year = strOf(s['year']);
    final branch = strOf(s['subject']);
    final course = strOf(s['course']);
    final host = strOf(s['host']).isNotEmpty
        ? strOf(s['host'])
        : strOf(s['teacher']);
    return [
      if (year.isNotEmpty) year,
      if (branch.isNotEmpty) branch,
      if (course.isNotEmpty) course,
      if (host.isNotEmpty) host,
    ];
  }

  Widget _sessionCard(Map<String, dynamic> s) {
    final id = strOf(s['id']);
    // The student's own list sends meetingUrl; the platform-wide list sends
    // joinUrl (free sessions only), so read whichever is there.
    final meeting = strOf(s['meetingUrl']).isNotEmpty
        ? strOf(s['meetingUrl'])
        : strOf(s['joinUrl']);
  final course = strOf(s['course']);
  final available = sessionAvailable(s, meeting);
  return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CardBox(
        onTap: () => showSessionDetail(context, s, meeting: meeting, onJoin: () {
          if (meeting.isNotEmpty) {
            openUrl(meeting);
          } else {
            _join(id);
          }
        }),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strOf(s['title']),
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            // Ali (30 Dec): every session in the list names its grade, its
            // branch, its subject and its teacher.
            if (_sessionMeta(s).isNotEmpty) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final label in _sessionMeta(s))
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Theme2.bg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Theme2.border),
                      ),
                      child: Text(label,
                          style: TextStyle(fontSize: 11, color: Theme2.navy)),
                    ),
                ],
              ),
              const SizedBox(height: 6),
            ],
            if (course.isNotEmpty)
              Text(course,
                  style: TextStyle(fontSize: 12, color: Theme2.text)),
            Text(Fmt.dayTime(strOf(s['startsAt'])),
                style: TextStyle(fontSize: 12, color: Theme2.muted)),
            if (intOf(s['duration']) != null)
              Text(tr('المدة: ${intOf(s['duration'])} دقيقة'),
                  style: TextStyle(fontSize: 12, color: Theme2.muted)),
            const SizedBox(height: 10),
            // App Review: on iOS a session the student has no access to shows
            // no join button at all, so the screen never offers an action that
            // only answers «not available».
            if (!(kIsIOS && !available))
              SizedBox(
                height: 38,
                child: ElevatedButton(
                  // Ali (30 Dec): a paid session offers «اسأل عن الاشتراك», which
                  // opens the academy's WhatsApp — never a payment link.
                  onPressed: _paid(s)
                      ? openWhatsApp
                      : (meeting.isNotEmpty
                          ? () => openUrl(meeting)
                          : (_joining == id ? null : () => _join(id))),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme2.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                  ),
                  child: Text(
                      _joining == id
                          ? tr('جاري…')
                          : (_paid(s)
                              ? tr('اسأل عن الاشتراك')
                              : (meeting.isNotEmpty
                                  ? tr('افتح الجلسة')
                                  : tr('دخول الجلسة'))),
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}


/// The session details exactly as the platform's own session popup shows them:
/// name, free/paid badge, date and time, duration, price, host, description.
/// Is this session one the student can actually join? The platform-wide list
/// is anonymous and answers with `hasJoinUrl`; the student's own list
/// (/api/student/live) only carries sessions he is enrolled in.
bool sessionAvailable(Map<String, dynamic> s, String meeting) =>
    s.containsKey('hasJoinUrl')
        ? (boolOf(s['hasJoinUrl']) == true || meeting.isNotEmpty)
        : true;

void showSessionDetail(BuildContext context, Map<String, dynamic> s,
    {String meeting = '', VoidCallback? onJoin}) {
  final free = boolOf(s['free']) == true || (numOf(s['price']) ?? 0) <= 0;
  // Is this session the student's? The platform-wide list is anonymous and
  // says so with `hasJoinUrl`; the student's own list (/api/student/live) only
  // ever carries sessions he is enrolled in, so there every session is his.
  final available = sessionAvailable(s, meeting);
  final host = strOf(s['host']).isNotEmpty
      ? strOf(s['host'])
      : strOf(s['teacher']);
  final description = strOf(s['description']);
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Theme2.card,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              onPressed: () => Navigator.of(ctx).pop(),
              icon: Icon(Icons.close, size: 20, color: Theme2.muted),
            ),
          ),
          Text(strOf(s['title']),
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                  color: Theme2.border,
                  borderRadius: BorderRadius.circular(20)),
              child: Text(
                  kIsIOS
                      ? (available ? tr('متاحة') : tr('مش متاحة'))
                      : (free ? tr('مجانية') : tr('مدفوعة')),
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Theme2.text)),
            ),
          ),
          const SizedBox(height: 14),
          _detailRow(Icons.calendar_today_outlined, arDateTime(strOf(s['startsAt']))),
          if (intOf(s['duration']) != null)
            _detailRow(Icons.access_time, tr('${arNum(intOf(s['duration'])!)} دقيقة')),
          if (free) _detailRow(Icons.sell_outlined, tr('مجانية')),
          if (host.isNotEmpty) _detailRow(Icons.person_outline, host),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(description,
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 13, height: 1.7)),
          ],
          const SizedBox(height: 16),
          if (kIsIOS && !available)
            Text(free ? tr('لينك الجلسة لسه مش جاهز.') : tr('مش متاحة على حسابك دلوقتي.'),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13, color: Theme2.muted, height: 1.6))
          else
            SizedBox(
              height: 44,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  // Ali (30 Dec): «اسأل عن الاشتراك» opens the academy's
                  // WhatsApp for a paid session.
                  if (!free) {
                    openWhatsApp();
                    return;
                  }
                  onJoin?.call();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme2.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                ),
                child: Text(meeting.isNotEmpty ? tr('افتح الجلسة') : tr('دخول الجلسة'),
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600)),
              ),
            ),
        ],
      ),
    ),
  );
}

Widget _detailRow(IconData icon, String value) => Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 15, color: Theme2.muted),
          SizedBox(width: 8),
          Expanded(
            child: Text(value,
                style: TextStyle(fontSize: 13, color: Theme2.text)),
          ),
        ],
      ),
    );

/// Arabic-Indic digits, the way the platform writes numbers.
String arNum(num n) {
  final west = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
  final arab = [tr('٠'), tr('١'), tr('٢'), tr('٣'), tr('٤'), tr('٥'), tr('٦'), tr('٧'), tr('٨'), tr('٩')];
  final s = n is int ? '$n' : n.toStringAsFixed(0);
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = west.indexOf(ch);
    b.write(i >= 0 ? arab[i] : ch);
  }
  return b.toString();
}

/// «الجمعة، ١١ ديسمبر ٢٠٢٦ في ٧:٠٠ م» — the platform popup's date line.
String arDateTime(String raw) {
  final d = DateTime.tryParse(raw)?.toLocal();
  if (d == null) return raw;
  final weekdays = [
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
  final h24 = d.hour;
  final h = h24 % 12 == 0 ? 12 : h24 % 12;
  final m = d.minute.toString().padLeft(2, '0');
  final ap = h24 < 12 ? tr('ص') : tr('م');
  return tr('${weekdays[d.weekday - 1]}، ${arNum(d.day)} ${months[d.month - 1]} '
      '${arNum(d.year)} في ${arNum(h)}:${arNum(int.parse(m))} $ap');
}
