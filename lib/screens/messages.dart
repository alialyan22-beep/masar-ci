import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

/// «المحادثات» tab: the conversations list refreshes on its own while it is
/// open, so a reply from the platform shows up without leaving the screen.

/// The platform's own teachers list (/api/public/home → teachers), keyed by
/// teacher id, so every chat row carries the same photo and subject the
/// teachers list shows (Ali, 30 Dec: «المحادثات نربطها بقايمة المعلمين»).
Future<Map<String, Map<String, dynamic>>> platformTeachers() async {
  try {
    final d = await Api.publicGet('/api/public/home');
    final out = <String, Map<String, dynamic>>{};
    for (final t in listOf(d['teachers']).map(mapOf)) {
      final id = strOf(t['id']);
      if (id.isNotEmpty) out[id] = t;
    }
    return out;
  } catch (_) {
    return <String, Map<String, dynamic>>{};
  }
}

/// The teacher's photo from the platform's list, round like the list's avatar.
class TeacherAvatar extends StatelessWidget {
  const TeacherAvatar({super.key, required this.teacher, this.radius = 20});
  final Map<String, dynamic> teacher;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final img = strOf(teacher['image']);
    if (img.isEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: Theme2.primary.withOpacity(.1),
        child: Icon(Icons.person, size: radius, color: Theme2.primary),
      );
    }
    return FutureBuilder<String>(
      future: Api.mediaUrl(img),
      builder: (context, snap) {
        final url = snap.data ?? '';
        if (url.isEmpty) {
          return CircleAvatar(
            radius: radius,
            backgroundColor: Theme2.primary.withOpacity(.1),
            child: Icon(Icons.person, size: radius, color: Theme2.primary),
          );
        }
        return CircleAvatar(
          radius: radius,
          backgroundColor: Theme2.primary.withOpacity(.1),
          backgroundImage: NetworkImage(url),
        );
      },
    );
  }
}

class MessagesView extends StatefulWidget {
  const MessagesView({super.key, this.activeTab});

  /// When the list lives in a bottom tab, pass its index so the refresh only
  /// runs while that tab is the one on screen.
  final int? activeTab;

  @override
  State<MessagesView> createState() => _MessagesViewState();
}

class _MessagesViewState extends State<MessagesView> with WidgetsBindingObserver {
  /// id → the platform's teacher record (photo, subject).
  Map<String, Map<String, dynamic>> _pub = const {};

  /// The teacher's id in the platform's own list.
  String _tid(Map<String, dynamic> t) => strOf(t['teacherId']).isEmpty
      ? strOf(t['id'])
      : strOf(t['teacherId']);

  static const Duration _interval = Duration(seconds: 18);

  Timer? _timer;
  Map<String, dynamic> _data = const <String, dynamic>{};
  bool _loading = true;
  bool _refreshing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    appBottomTab.addListener(_onTabChanged);
    _load();
    _startTimer();
  }

  @override
  void dispose() {
    _stopTimer();
    appBottomTab.removeListener(_onTabChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_visible) {
        _startTimer();
        _refresh();
      }
    } else {
      _stopTimer();
    }
  }

  bool get _visible {
    if (widget.activeTab != null && appBottomTab.value != widget.activeTab) {
      return false;
    }
    final route = ModalRoute.of(context);
    return route == null || route.isCurrent;
  }

  void _onTabChanged() {
    if (!mounted) return;
    if (_visible) {
      _startTimer();
      _refresh();
    } else {
      _stopTimer();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(_interval, (_) {
      if (!mounted || !_visible) return;
      _refresh();
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/api/student/chat/teachers');
      final pub = await platformTeachers();
      if (!mounted) return;
      setState(() {
        _data = Map<String, dynamic>.from(r as Map? ?? const {});
        _pub = pub;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : tr('مش قادر أحمّل المحادثات');
        _loading = false;
      });
    }
  }

  /// Quiet refresh: on failure the list already on screen stays.
  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final r = await Api.get('/api/student/chat/teachers');
      if (!mounted) return;
      final next = Map<String, dynamic>.from(r as Map? ?? const {});
      if (next.toString() == _data.toString()) return;
      setState(() {
        _data = next;
        _error = null;
        _loading = false;
      });
    } catch (_) {
      // keep what is on screen
    } finally {
      _refreshing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('محادثاتي مع المعلمين'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 190),
        children: [
          PageHeader(
            glyph: Icons.forum_outlined,
            title: tr('محادثاتي مع المعلمين'),
            subtitle:
                tr('تواصل دراسي داخل المنصة. إدارة المنصة تراجع سجل المحادثات والمرفقات.'),
          ),
          const SizedBox(height: 14),
          if (_loading)
            const LoadingBox()
          else if (_error != null)
            MessageView(
              title: tr('مش قادر أحمّل المحادثات'),
              detail: _error,
              actionTitle: tr('جرب تاني'),
              onAction: () {
                setState(() {
                  _loading = true;
                  _error = null;
                });
                _load();
              },
            )
          else
            _list(context),
        ],
      ),
    );
  }

  Future<void> _newChat(BuildContext context) async {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const NewChatView()));
    // A conversation started there has to show up in this list.
    _load();
  }

  /// The teacher's subject, when the platform sends one: the chat row reads
  /// `subject` / `specialty` / `subjectName` if any of them is there, and the
  /// public teachers list fills it in by id as a second source (Ali, 1 Jan:
  /// the student has to know what this teacher teaches).
  String _subjectOf(Map<String, dynamic> t) {
    for (final k in const ['subject', 'specialty', 'subjectName', 'material']) {
      final v = strOf(t[k]).trim();
      if (v.isNotEmpty) return v;
    }
    final pub = _pub[_tid(t)];
    if (pub != null) {
      for (final k in const ['specialty', 'subject', 'title']) {
        final v = strOf(pub[k]).trim();
        if (v.isNotEmpty && k != 'title') return v;
      }
    }
    return '';
  }

  Widget _list(BuildContext context) {
    final d = _data;
    if (boolOf(d['enabled']) == false) {
      return MessageView(
        icon: '💬',
        title: tr('المحادثات مقفولة'),
        detail: tr('المحادثات مش متاحة لحسابك دلوقتي.'),
      );
    }
    final teachers = listOf(d['teachers']);
    if (teachers.isEmpty) {
      return Column(
        children: [
          MessageView(
            icon: '\u{1F4AC}',
            title: tr('مفيش محادثات'),
            detail:
                tr('مفيش محادثات لسه. ابدأ محادثة مع معلم من الزرار تحت.'),
          ),
          PrimaryButton(tr('محادثة جديدة'), onTap: () => _newChat(context)),
        ],
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PrimaryButton(tr('محادثة جديدة'), onTap: () => _newChat(context)),
        ),
        for (final t in teachers)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CardBox(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ChatThreadView(
                    teacherId: strOf(mapOf(t)['teacherId']),
                    name: strOf(mapOf(t)['name']),
                  ),
                ),
              ),
              child: Row(
                children: [
                  TeacherAvatar(
                      teacher: _pub[_tid(t)] ?? <String, dynamic>{}),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(strOf(mapOf(t)['name']),
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w600)),
                        if (_subjectOf(mapOf(t)).isNotEmpty)
                          Text(_subjectOf(mapOf(t)),
                              style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Theme2.primary)),
                        Text(strOf(mapOf(t)['last']),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 12, color: Theme2.muted)),
                      ],
                    ),
                  ),
                  if ((intOf(mapOf(t)['unread']) ?? 0) > 0)
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                          color: Theme2.primary,
                          borderRadius: BorderRadius.circular(20)),
                      child: Text('${intOf(mapOf(t)['unread'])}',
                          style: const TextStyle(
                              fontSize: 10, color: Colors.white)),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// «محادثة جديدة»: the student picks a teacher and starts a conversation.
/// Ali (25 Dec): the icons on «محادثاتي» were dead, so there was no way to open
/// a conversation that did not already exist.
class NewChatView extends StatefulWidget {
  const NewChatView({super.key});

  @override
  State<NewChatView> createState() => _NewChatViewState();
}

class _NewChatViewState extends State<NewChatView> {
  /// id → the platform's teacher record (photo, subject).
  Map<String, Map<String, dynamic>> _pub = const {};

  List<Map<String, dynamic>> _teachers = [];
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
      final r = await Api.get('/api/student/chat/teachers');
      final pub = await platformTeachers();
      if (!mounted) return;
      setState(() {
        _teachers = listOf(r['teachers']).map(mapOf).toList();
        _pub = pub;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : tr('مش قادر أحمّل قايمة المعلمين');
        _loading = false;
      });
    }
  }

  /// The teacher's id in the platform's own list.
  String _tid(Map<String, dynamic> t) => strOf(t['teacherId']).isEmpty
      ? strOf(t['id'])
      : strOf(t['teacherId']);

  /// «محادثة جديدة» lists exactly the teachers the platform opens a chat with
  /// (/api/student/chat/teachers). The owner decides from the panel who is
  /// available: a teacher he enables shows up here on the next load, one he
  /// switches off disappears — nothing is hard-coded in the app (Ali, 30 Dec).
  /// The platform's teacher record only decorates the row with its photo and
  /// subject when the ids match.
  List<Map<String, dynamic>> get _rows {
    final out = <Map<String, dynamic>>[];
    for (final t in _teachers) {
      final id = _tid(t);
      if (id.isEmpty) continue;
      final p = _pub[id];
      out.add(<String, dynamic>{
        'id': id,
        'name': strOf(t['name']).isEmpty && p != null
            ? strOf(p['title'])
            : strOf(t['name']),
        'specialty': p == null ? '' : strOf(p['specialty']),
        'image': p == null ? '' : strOf(p['image']),
        'online': _online(t),
      });
    }
    return out;
  }

  /// The row's own line: the platform's subject, then the live status.
  String _rowSubtitle(Map<String, dynamic> t) {
    final subject = strOf(t['specialty']);
    final on = boolOf(t['online']) ?? false;
    if (subject.isEmpty) {
      return on ? tr('متواجد دلوقتي') : tr('ابعت رسالة وابدأ المحادثة');
    }
    return on ? '$subject · ${tr('متواجد دلوقتي')}' : subject;
  }

  /// The platform's subject for the teacher, then the live status.
  String _subtitle(Map<String, dynamic> t) {
    final p = _pub[_tid(t)];
    final subject = p == null ? '' : strOf(p['specialty']);
    if (_online(t)) {
      return subject.isEmpty ? tr('متواجد دلوقتي') : '$subject · ${tr('متواجد دلوقتي')}';
    }
    return subject.isEmpty ? tr('ابعت رسالة وابدأ المحادثة') : subject;
  }

  /// The platform flags a teacher who is on now as online / active / available;
  /// when it sends no flag the row is shown without a dot.
  bool _online(Map<String, dynamic> t) {
    for (final k in ['online', 'isOnline', 'active', 'available']) {
      if (t.containsKey(k)) return boolOf(t[k]) == true;
    }
    return strOf(t['status']) == 'online';
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('محادثة جديدة'),
      child: _loading
          ? const LoadingBox()
          : _error != null
              ? MessageView(
                  title: tr('مش قادر أحمّل قايمة المعلمين'),
                  detail: _error,
                  actionTitle: tr('جرب تاني'),
                  onAction: _load,
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 190),
                  children: [
                    PageHeader(
                      glyph: Icons.forum_outlined,
                      title: tr('محادثة جديدة'),
                      subtitle: tr('اختار المعلم المتواجد وابدأ محادثة.'),
                    ),
                    const SizedBox(height: 14),
                    if (_rows.isEmpty)
                      MessageView(
                        icon: '👩‍🏫',
                        title: tr('مفيش معلمين متاحين دلوقتي'),
                        detail: tr('جرب تاني بعد شوية.'),
                        actionTitle: tr('جرب تاني'),
                        onAction: _load,
                      )
                    else
                      for (final t in _rows)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: CardBox(
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ChatThreadView(
                                    teacherId: strOf(t['id']),
                                    name: strOf(t['name']),
                                  ),
                                ),
                              );
                              if (mounted) _load();
                            },
                            child: Row(
                              children: [
                                Stack(
                                  children: [
                                    TeacherAvatar(teacher: t),
                                    if (boolOf(t['online']) ?? false)
                                      Positioned(
                                        left: 0,
                                        bottom: 0,
                                        child: Container(
                                          width: 11,
                                          height: 11,
                                          decoration: BoxDecoration(
                                            color: Theme2.ok,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                                color: Colors.white, width: 2),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(strOf(t['name']),
                                          style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600)),
                                      Text(
                                          _rowSubtitle(t),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 11.5,
                                              color: Theme2.muted)),
                                    ],
                                  ),
                                ),
                                Icon(Icons.chat_bubble_outline,
                                    size: 18, color: Theme2.primary),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
    );
  }
}

class ChatThreadView extends StatefulWidget {
  const ChatThreadView({super.key, required this.teacherId, this.name});
  final String teacherId;
  final String? name;

  @override
  State<ChatThreadView> createState() => _ChatThreadViewState();
}

class _ChatThreadViewState extends State<ChatThreadView>
    with WidgetsBindingObserver {
  /// The open thread polls for new messages; it stops when the screen is
  /// closed, covered by another screen, or the app goes to the background.
  static const Duration _interval = Duration(seconds: 5);

  final _text = TextEditingController();
  final _scroll = ScrollController();
  Timer? _timer;
  List<dynamic> _messages = [];
  bool _loading = true;
  bool _sending = false;
  bool _refreshing = false;
  bool _enabled = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _startTimer();
  }

  @override
  void dispose() {
    _stopTimer();
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startTimer();
      _refresh();
    } else {
      _stopTimer();
    }
  }

  bool get _onScreen {
    final route = ModalRoute.of(context);
    return route == null || route.isCurrent;
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(_interval, (_) {
      if (!mounted || !_onScreen || _sending) return;
      _refresh();
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/api/student/chat/${widget.teacherId}');
      if (!mounted) return;
      setState(() {
        _messages = listOf(r['messages']);
        _enabled = boolOf(r['enabled']) != false;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : tr('مش قادر أحمّل الرسايل');
        _loading = false;
      });
    }
  }

  /// Quiet refresh of the open thread. It never touches the composer, and it
  /// keeps the reading position when the student is scrolled up.
  Future<void> _refresh() async {
    if (_refreshing || _loading) return;
    _refreshing = true;
    try {
      final r = await Api.get('/api/student/chat/${widget.teacherId}');
      if (!mounted) return;
      final next = listOf(r['messages']);
      final enabled = boolOf(r['enabled']) != false;
      if (_sameMessages(next)) {
        if (enabled != _enabled) setState(() => _enabled = enabled);
        return;
      }
      final hadClients = _scroll.hasClients;
      final beforeMax = hadClients ? _scroll.position.maxScrollExtent : 0.0;
      final beforeOffset = hadClients ? _scroll.offset : 0.0;
      final atBottom = !hadClients || beforeOffset <= 48;
      setState(() {
        _messages = next;
        _enabled = enabled;
        _error = null;
      });
      if (!atBottom) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_scroll.hasClients) return;
          final afterMax = _scroll.position.maxScrollExtent;
          final target =
              (beforeOffset + (afterMax - beforeMax)).clamp(0.0, afterMax);
          if ((_scroll.offset - target).abs() > 0.5) _scroll.jumpTo(target);
        });
      }
    } catch (_) {
      // keep what is on screen
    } finally {
      _refreshing = false;
    }
  }

  bool _sameMessages(List<dynamic> next) {
    if (next.length != _messages.length) return false;
    if (next.isEmpty) return true;
    final a = mapOf(next.last);
    final b = mapOf(_messages.last);
    return strOf(a['id']) == strOf(b['id']) &&
        strOf(a['text']) == strOf(b['text']) &&
        strOf(a['at']) == strOf(b['at']);
  }

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await Api.post('/api/student/chat/${widget.teacherId}', {'text': t});
      _text.clear();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(e is ApiException ? e.message : tr('الرسالة مابعتتش، جرب تاني'))));
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: widget.name ?? tr('المحادثة'),
      child: Column(
        children: [
          Expanded(
            child: _loading
                ? const Padding(padding: EdgeInsets.all(16), child: LoadingBox())
                : _error != null
                    ? Padding(
                        padding: const EdgeInsets.all(16),
                        child: MessageView(
                            title: tr('مشكلة'),
                            detail: _error,
                            actionTitle: tr('جرب تاني'),
                            onAction: _load),
                      )
                    : ListView.builder(
                        controller: _scroll,
                        reverse: true,
                        padding: const EdgeInsets.all(12),
                        itemCount: _messages.length,
                        itemBuilder: (context, i) {
                          final m = mapOf(_messages[_messages.length - 1 - i]);
                          final mine = boolOf(m['mine']) == true;
                          return Align(
                            alignment: mine
                                ? Alignment.centerLeft
                                : Alignment.centerRight,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 9),
                              constraints: const BoxConstraints(maxWidth: 280),
                              decoration: BoxDecoration(
                                color: mine ? Theme2.primary : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: mine
                                    ? null
                                    : Border.all(color: Theme2.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(strOf(m['text']),
                                      style: TextStyle(
                                          fontSize: 13,
                                          height: 1.6,
                                          color: mine
                                              ? Colors.white
                                              : Theme2.text)),
                                  const SizedBox(height: 2),
                                  Text(Fmt.shortDay(strOf(m['at'])),
                                      style: TextStyle(
                                          fontSize: 9,
                                          color: mine
                                              ? Colors.white70
                                              : Theme2.muted)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          if (_enabled)
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Theme2.border)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        enableInteractiveSelection: false,
                        controller: _text,
                        minLines: 1,
                        maxLines: 4,
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 14),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: tr('اكتب رسالتك…'),
                          filled: true,
                          fillColor: Theme2.bg,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide.none),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      onPressed: _sending ? null : _send,
                      icon: Icon(Icons.send, color: Theme2.primary),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
