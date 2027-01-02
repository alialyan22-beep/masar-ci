import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart'
    show YoutubeExplode, VideoId;
import 'package:media_kit_video/media_kit_video.dart';

import '../api.dart';
import '../i18n.dart';
import '../main.dart' show openUrl;
import '../ui.dart';
import '../widgets/shell.dart';
import '../platform.dart';

/// The three daily tools the platform's control panel feeds: «بطاقة اليوم»,
/// «فيديو اليوم» و«أخطائي». Everything they show comes from the platform's own
/// endpoints; the app keeps no copy of the content.

// ---------------------------------------------------------------------------
// بطاقة اليوم — GET /api/student/rule-of-day
// ---------------------------------------------------------------------------

class RuleOfDayView extends StatefulWidget {
  const RuleOfDayView({super.key});

  @override
  State<RuleOfDayView> createState() => _RuleOfDayViewState();
}

class _RuleOfDayViewState extends State<RuleOfDayView> {
  Map<String, dynamic> _d = const {};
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
      final r = await Api.get('/api/student/rule-of-day');
      if (!mounted) return;
      setState(() {
        _d = r;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : tr('تعذر تحميل البطاقة');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = _d['card'] == null ? null : mapOf(_d['card']);
    final kind = strOf(card?['kind']);
    final image = strOf(card?['image']);
    final rule = strOf(card?['rule']);
    final example = strOf(card?['example']);
    // An image card fills the screen and can be pinched to zoom and dragged
    // around while zoomed (Ali, 1 Jan).
    if (!_loading &&
        _error == null &&
        card != null &&
        kind == 'image' &&
        image.isNotEmpty) {
      return ShellScaffold(
        title: tr('بطاقة اليوم'),
        child: Column(
          children: [
            if (strOf(card['title']).isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Text(strOf(card['title']),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Theme2.navy)),
              ),
            Expanded(
              child: _ZoomableCard(
                image: image,
                showButtons: kIsDesktop,
              ),
            ),
          ],
        ),
      );
    }
    return ShellScaffold(
      title: tr('بطاقة اليوم'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          if (_loading)
            const LoadingBox()
          else if (_error != null)
            MessageView(
                title: tr('مش قادر أحمّل البطاقة'),
                detail: _error,
                actionTitle: tr('جرب تاني'),
                onAction: _load)
          else if (card == null)
            MessageView(
                icon: '📇',
                title: tr('بطاقة اليوم'),
                detail: tr('مفيش بطاقة النهاردة'))
          else ...[
            if (strOf(card['title']).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(strOf(card['title']),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Theme2.navy)),
              ),
            // The card itself, at the full width of the screen.
            if (kind == 'image' && image.isNotEmpty)
              CardBox(
                padding: const EdgeInsets.all(6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: RemoteImage(image,
                      height: MediaQuery.of(context).size.width * 1.1,
                      width: double.infinity,
                      fit: BoxFit.contain,
                      cacheWidth: 1200),
                ),
              ),
            if (rule.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: CardBox(
                  child: Text(rule,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          fontSize: 15, height: 1.9, color: Theme2.navy)),
                ),
              ),
            if (example.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: CardBox(
                  child: Text(example,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          fontSize: 14, height: 1.9, color: Theme2.muted)),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// فيديو اليوم — GET /api/student/video-of-day
// ---------------------------------------------------------------------------

/// The video id inside any YouTube link shape (watch, shorts, youtu.be).
String? youtubeIdOf(String link) {
  final uri = Uri.tryParse(link.trim());
  if (uri == null) return null;
  final host = uri.host.toLowerCase();
  if (host.contains('youtu.be')) {
    final seg = uri.pathSegments.isEmpty ? '' : uri.pathSegments.first;
    return seg.isEmpty ? null : seg;
  }
  if (!host.contains('youtube.com') && !host.contains('youtube-nocookie.com')) {
    return null;
  }
  final v = uri.queryParameters['v'];
  if (v != null && v.isNotEmpty) return v;
  final segs = uri.pathSegments;
  for (var i = 0; i < segs.length - 1; i++) {
    if (segs[i] == 'shorts' || segs[i] == 'embed' || segs[i] == 'live') {
      return segs[i + 1];
    }
  }
  return null;
}

/// «فيديو اليوم» opens the player itself

/// «فيديو اليوم» opens the player itself: one tap on the dashboard and the reel
/// is on screen. No page in between, and a YouTube link is resolved to a direct
/// stream so it plays inside the app instead of a browser (Ali, 1 Jan).
Future<void> openVideoOfDay(BuildContext context) async {
  MediaKit.ensureInitialized();
  final player = Player();
  final controller = VideoController(player);
  await Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => ReelsVideoView(
      controller: controller,
      title: tr('فيديو اليوم'),
      autoplay: () => _playDayVideo(player),
    ),
  ));
  try {
    await player.dispose();
  } catch (_) {}
}

/// Loads the day's video into [player]: the platform's own file when it sends
/// one, otherwise its link resolved to a stream.
Future<void> _playDayVideo(Player player) async {
  final r = await Api.get('/api/student/video-of-day');
  final v = r['video'] == null ? null : mapOf(r['video']);
  if (v == null) throw 'no video';
  final kind = strOf(v['kind']);
  final file = strOf(v['fileUrl']);
  final link = strOf(v['url']);
  if (kind == 'file' && file.isNotEmpty) {
    await player.open(Media(Api.abs(file), httpHeaders: {
      'cookie': Api.cookieHeader,
      'user-agent': Api.userAgent,
      'accept-language': 'ar',
    }));
    return;
  }
  if (link.isEmpty) throw 'no link';
  final id = youtubeIdOf(link);
  if (id == null) {
    // Not a YouTube link: play it as a plain stream inside the app.
    await player.open(Media(link));
    return;
  }
  final yt = YoutubeExplode();
  try {
    final manifest =
        await yt.videos.streamsClient.getManifest(VideoId(id));
    final muxed = manifest.muxed.toList()
      ..sort((a, b) => b.bitrate.compareTo(a.bitrate));
    // Ali (2 Jan): a Shorts video often has no stream carrying picture and
    // sound together, and the app used to give up on that and show «الفيديو
    // مش راضي يشتغل». The live (HLS) address carries both, so it is tried
    // next; the best picture-only stream is the last resort.
    String? url;
    if (muxed.isNotEmpty) {
      url = muxed.first.url.toString();
    } else {
      try {
        url = await yt.videos.streamsClient.getHttpLiveStreamUrl(VideoId(id));
      } catch (_) {
        url = null;
      }
      if (url == null || url.isEmpty) {
        final video = manifest.video.toList()
          ..sort((a, b) => b.bitrate.compareTo(a.bitrate));
        if (video.isEmpty) throw 'no stream';
        url = video.first.url.toString();
      }
    }
    await player.open(Media(url, httpHeaders: {
      'user-agent': Api.userAgent,
      'accept-language': 'ar',
    }));
  } finally {
    yt.close();
  }
}

class VideoOfDayView extends StatefulWidget {
  const VideoOfDayView({super.key});

  @override
  State<VideoOfDayView> createState() => _VideoOfDayViewState();
}

class _VideoOfDayViewState extends State<VideoOfDayView> {
  Map<String, dynamic> _d = const {};
  bool _loading = true;
  String? _error;
  Player? _player;
  VideoController? _controller;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Api.get('/api/student/video-of-day');
      if (!mounted) return;
      setState(() {
        _d = r;
        _loading = false;
      });
      final v = _d['video'] == null ? null : mapOf(_d['video']);
      if (v != null && strOf(v['kind']) == 'file') {
        final url = strOf(v['fileUrl']);
        if (url.isNotEmpty) await _openFile(url);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : tr('تعذر تحميل الفيديو');
        _loading = false;
      });
    }
  }

  /// A file the platform hosts plays inside the app, on the same player the
  /// lessons use (the cookie is required for /m/ links).
  Future<void> _openFile(String url) async {
    try {
      MediaKit.ensureInitialized();
      final player = Player();
      final controller = VideoController(player);
      _player = player;
      _controller = controller;
      await player.open(
        Media(Api.abs(url), httpHeaders: {
          'cookie': Api.cookieHeader,
          'user-agent': Api.userAgent,
          'accept-language': 'ar',
        }),
      );
      if (!mounted) return;
      setState(() {});
      // Ali (1 Jan): the day video opens full screen like a reel - never a
      // small player box on the page.
      _openReels();
    } catch (_) {
      if (mounted) setState(() => _error = tr('الفيديو مش راضي يشتغل'));
    }
  }

  void _openReels() {
    final c = _controller;
    if (c == null) return;
    final v = _d['video'] == null ? null : mapOf(_d['video']);
    final title = strOf(v?['title']);
    Navigator.of(context)
        .push(MaterialPageRoute(
      builder: (_) => ReelsVideoView(controller: c, title: title),
    ))
        // Closing the reel returns to the dashboard, not to a small box.
        .then((_) {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final v = _d['video'] == null ? null : mapOf(_d['video']);
    final kind = strOf(v?['kind']);
    final link = kind == 'file' ? strOf(v?['fileUrl']) : strOf(v?['url']);
    return ShellScaffold(
      title: tr('فيديو اليوم'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          if (_loading)
            const LoadingBox()
          else if (_error != null)
            MessageView(
                title: tr('مش قادر أحمّل الفيديو'),
                detail: _error,
                actionTitle: tr('جرب تاني'),
                onAction: _load)
          else if (v == null)
            MessageView(
                icon: '🎬',
                title: tr('فيديو اليوم'),
                detail: tr('مفيش فيديو النهاردة'))
          else ...[
            if (strOf(v['title']).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(strOf(v['title']),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Theme2.navy)),
              ),
            if (kind == 'file')
              // The reel itself is full screen (Ali, 1 Jan); this page only
              // holds the moment before it opens.
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (link.isNotEmpty)
              CardBox(
                child: Column(
                  children: [
                    Icon(Icons.play_circle_fill,
                        size: 56, color: Theme2.primary),
                    const SizedBox(height: 10),
                    PrimaryButton(tr('شاهد الفيديو'),
                        onTap: () => openUrl(link)),
                  ],
                ),
              ),
            if (strOf(v['desc']).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(strOf(v['desc']),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                        fontSize: 14, height: 1.8, color: Theme2.muted)),
              ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// أخطائي — GET /api/student/mistakes + POST /api/student/mistakes/quiz
// ---------------------------------------------------------------------------

/// The platform's `answer` is a single index or a list of them (a question with
/// more than one right answer).
List<int> answerIndexes(dynamic raw) {
  if (raw is List) {
    return raw.map((e) => intOf(e)).whereType<int>().toList();
  }
  final one = intOf(raw);
  return one == null ? const [] : [one];
}

class MistakesView extends StatefulWidget {
  const MistakesView({super.key});

  @override
  State<MistakesView> createState() => _MistakesViewState();
}

class _MistakesViewState extends State<MistakesView> {
  Map<String, dynamic> _d = const {};
  bool _loading = true;
  String? _error;

  /// 0 = «أخطائي» (still not mastered), 1 = «أتقنتها» (mastered, kept on the
  /// platform and never deleted — Ali, 1 Jan).
  int _tab = 0;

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
      final r = await Api.get('/api/student/mistakes');
      if (!mounted) return;
      setState(() {
        _d = r;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : tr('تعذر تحميل الأخطاء');
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> get _active =>
      listOf(_d['active']).map(mapOf).toList();

  List<Map<String, dynamic>> get _mastered =>
      listOf(_d['mastered']).map(mapOf).toList();

  /// «امتحن أخطائي» carries the multiple-choice questions only, each with one
  /// right answer — the platform's quiz endpoint takes a single index per
  /// question (Ali, 1 Jan).
  List<Map<String, dynamic>> get _quizable => _active
      .where((m) => listOf(m['options']).isNotEmpty && m['answer'] is! List)
      .toList();

  @override
  Widget build(BuildContext context) {
    final active = _active;
    final mastered = _mastered;
    final list = _tab == 0 ? active : mastered;
    return ShellScaffold(
      title: tr('أخطائي'),
      child: RefreshIndicator(
        color: Theme2.primary,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
          children: [
            if (_loading)
              const LoadingBox()
            else if (_error != null)
              MessageView(
                  title: tr('مش قادر أحمّل الأخطاء'),
                  detail: _error,
                  actionTitle: tr('جرب تاني'),
                  onAction: _load)
            else ...[
              _tabs(active.length, mastered.length),
              const SizedBox(height: 12),
              if (_tab == 0 && active.isNotEmpty) ...[
                CardBox(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(tr('عدد الأخطاء: ${active.length}'),
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Theme2.navy)),
                      ),
                      SizedBox(
                        width: 132,
                        child: PrimaryButton(tr('امتحن أخطائي'),
                            onTap: _quizable.isEmpty
                                ? null
                                : () async {
                                    await Navigator.of(context).push(
                                        MaterialPageRoute(
                                            builder: (_) => MistakesQuizView(
                                                mistakes: _quizable)));
                                    _load();
                                  }),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (list.isEmpty)
                MessageView(
                    icon: _tab == 0 ? '✅' : '🎯',
                    title: _tab == 0 ? tr('أخطائي') : tr('أتقنتها'),
                    detail: _tab == 0
                        ? tr('مفيش أخطاء محفوظة')
                        : tr('لسه مفيش أسئلة أتقنتها'))
              else
                for (final m in list) ...[
                  _mistakeCard(m),
                  const SizedBox(height: 10),
                ],
            ],
          ],
        ),
      ),
    );
  }

  /// The two tabs: «أخطائي» and «أتقنتها», with how many are in each.
  Widget _tabs(int activeCount, int masteredCount) => Row(
        children: [
          Expanded(
            child: _tabButton(tr('أخطائي'), activeCount, _tab == 0, () {
              setState(() => _tab = 0);
            }),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _tabButton(tr('أتقنتها'), masteredCount, _tab == 1, () {
              setState(() => _tab = 1);
            }),
          ),
        ],
      );

  Widget _tabButton(String label, int count, bool on, VoidCallback tap) =>
      GestureDetector(
        onTap: tap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? Theme2.primary : Theme2.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: on ? Theme2.primary : Theme2.border),
          ),
          child: Text(count > 0 ? '$label ($count)' : label,
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: on ? Colors.white : Theme2.navy)),
        ),
      );

  Widget _mistakeCard(Map<String, dynamic> m) {
    final options = listOf(m['options']).map((e) => '$e').toList();
    final right = answerIndexes(m['answer']);
    final picked =
        listOf(m['picked']).map((e) => intOf(e)).whereType<int>().toSet();
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (strOf(m['examTitle']).isNotEmpty)
            Text(strOf(m['examTitle']),
                style: TextStyle(fontSize: 11.5, color: Theme2.muted)),
          const SizedBox(height: 6),
          Text(strOf(m['text']),
              style:
                  TextStyle(fontSize: 14.5, height: 1.8, color: Theme2.navy)),
          const SizedBox(height: 8),
          for (var i = 0; i < options.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Icon(
                    right.contains(i)
                        ? Icons.check_circle
                        : (picked.contains(i)
                            ? Icons.cancel
                            : Icons.circle_outlined),
                    size: 17,
                    color: right.contains(i)
                        ? const Color(0xFF16A34A)
                        : (picked.contains(i)
                            ? const Color(0xFFB0203F)
                            : Theme2.muted),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(options[i],
                        style: TextStyle(fontSize: 13.5, color: Theme2.navy)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// «امتحن أخطائي»: the same questions again, one answer each, then the
/// platform's own result (`total`, `correct`, `details`).
class MistakesQuizView extends StatefulWidget {
  const MistakesQuizView({super.key, required this.mistakes});
  final List<Map<String, dynamic>> mistakes;

  @override
  State<MistakesQuizView> createState() => _MistakesQuizViewState();
}

class _MistakesQuizViewState extends State<MistakesQuizView> {
  final Map<String, int> _picked = {};
  bool _busy = false;
  Map<String, dynamic>? _result;

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final answers = <String, int>{};
      for (final m in widget.mistakes) {
        final id = strOf(m['id']);
        final p = _picked[id];
        if (id.isNotEmpty && p != null) answers[id] = p;
      }
      final r =
          await Api.post('/api/student/mistakes/quiz', {'answers': answers});
      if (!mounted) return;
      setState(() {
        _result = r;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e is ApiException ? e.message : tr('حصل خطأ'))));
    }
  }

  Map<String, dynamic> _mistakeOf(String id) {
    for (final m in widget.mistakes) {
      if (strOf(m['id']) == id) return m;
    }
    return const {};
  }

  /// One answered question in the result: its text, right or wrong, and when it
  /// was wrong the correct answer — no explanation line (Ali, 1 Jan).
  Widget _resultRow(Map<String, dynamic> d) {
    final m = _mistakeOf(strOf(d['id']));
    final ok = boolOf(d['ok']) == true;
    final options = listOf(m['options']).map((e) => '$e').toList();
    final right = answerIndexes(d['answer']);
    final rightText = right
        .map((i) => i >= 0 && i < options.length ? options[i] : '')
        .join('، ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(ok ? Icons.check_circle : Icons.cancel,
                size: 18,
                color: ok ? const Color(0xFF16A34A) : const Color(0xFFB0203F)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(strOf(m['text']),
                  style: TextStyle(
                      fontSize: 13.5, height: 1.8, color: Theme2.navy)),
            ),
          ],
        ),
        if (!ok && rightText.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('${tr('الإجابة الصح')}: $rightText',
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF16A34A))),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return ShellScaffold(
      title: tr('امتحن أخطائي'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          if (r != null) ...[
            CardBox(
              child: Column(
                children: [
                  Text(tr('نتيجتك: ${intOf(r['correct']) ?? 0} من ${intOf(r['total']) ?? 0}'),
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Theme2.navy)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (final d in listOf(r['details']).map(mapOf))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: CardBox(child: _resultRow(d)),
              ),
          ] else ...[
            for (final m in widget.mistakes) ...[
              CardBox(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(strOf(m['text']),
                        style: TextStyle(
                            fontSize: 14.5, height: 1.8, color: Theme2.navy)),
                    const SizedBox(height: 8),
                    for (var i = 0; i < listOf(m['options']).length; i++)
                      RadioListTile<int>(
                        value: i,
                        // ignore: deprecated_member_use
                        groupValue: _picked[strOf(m['id'])],
                        // ignore: deprecated_member_use
                        onChanged: (v) => setState(() {
                          if (v != null) _picked[strOf(m['id'])] = v;
                        }),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('${listOf(m['options'])[i]}',
                            style: TextStyle(fontSize: 13.5)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            PrimaryButton(tr('تسليم الامتحان'),
                onTap: _busy ? null : _submit, busy: _busy),
          ],
        ],
      ),
    );
  }
}

/// The reel's frame: the very same layout «بطاقة اليوم» uses - a page with the
/// app's own top bar and the content filling the rest of the screen, with pinch
/// to zoom and drag to move once zoomed (Ali, 1 Jan: «خليه يفتح بالطول جوه
/// التطبيق زي بطاقة اليوم بالظبط»). No full-screen dialog, no overflow box.
class ReelsStage extends StatelessWidget {
  const ReelsStage({super.key, required this.video, this.title = ''});
  final Widget video;
  final String title;

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: title.isEmpty ? tr('فيديو اليوم') : title,
      child: Column(
        children: [
          Expanded(
            // Hard clip: whatever the zoom does, it stays inside the screen.
            child: ClipRect(
              child: InteractiveViewer(
                minScale: 1.0,
                maxScale: 6.0,
                panEnabled: true,
                scaleEnabled: true,
                child: SizedBox.expand(child: video),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// «فيديو اليوم» full screen: the video is the page's body, the way «بطاقة
/// اليوم» is, and the phone stays portrait while it is open.
class ReelsVideoView extends StatefulWidget {
  const ReelsVideoView(
      {super.key, required this.controller, this.title = '', this.autoplay});
  final VideoController controller;
  final String title;

  /// Called once the reel is on screen, so the video starts by itself instead
  /// of behind a page the student has to tap through (Ali, 1 Jan).
  final Future<void> Function()? autoplay;

  @override
  State<ReelsVideoView> createState() => _ReelsVideoViewState();
}

class _ReelsVideoViewState extends State<ReelsVideoView> {
  bool _failed = false;
  @override
  void initState() {
    super.initState();
    // Ali (1 Jan): the reel is portrait, full stop - it never turns sideways,
    // even when zoomed. The lock is put back the moment the reel closes.
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    final start = widget.autoplay;
    if (start != null) {
      () async {
        try {
          await start();
        } catch (_) {
          if (mounted) setState(() => _failed = true);
        }
      }();
    }
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(const []);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return ReelsStage(
        title: widget.title,
        video: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(tr('الفيديو مش راضي يشتغل'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: Theme2.muted)),
          ),
        ),
      );
    }
    return ReelsStage(
      title: widget.title,
      video: Video(
        controller: widget.controller,
        fit: BoxFit.contain,
        controls: NoVideoControls,
      ),
    );
  }
}

/// «بطاقة اليوم» as an image the student can enlarge. Pinch and drag work on a
/// phone; a desktop window has no pinch, so it also gets visible zoom buttons
/// and a reset (Ali, 1 Jan: «مفيش أي أداة تكبير»).
class _ZoomableCard extends StatefulWidget {
  const _ZoomableCard({required this.image, this.showButtons = false});

  final String image;
  final bool showButtons;

  @override
  State<_ZoomableCard> createState() => _ZoomableCardState();
}

class _ZoomableCardState extends State<_ZoomableCard> {
  final _tc = TransformationController();
  double _scale = 1;

  @override
  void initState() {
    super.initState();
    _tc.addListener(() {
      final s = _tc.value.getMaxScaleOnAxis();
      if ((s - _scale).abs() > 0.01 && mounted) setState(() => _scale = s);
    });
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  void _zoomBy(double factor) {
    final next = (_scale * factor).clamp(1.0, 6.0);
    _tc.value = Matrix4.identity()..scale(next);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: InteractiveViewer(
            transformationController: _tc,
            minScale: 1.0,
            maxScale: 6.0,
            panEnabled: true,
            scaleEnabled: true,
            child: SizedBox.expand(
              child: RemoteImage(widget.image,
                  height: double.infinity,
                  width: double.infinity,
                  fit: BoxFit.contain,
                  cacheWidth: 1600,
                  corner: 0),
            ),
          ),
        ),
        if (widget.showButtons)
          Positioned(
            left: 16,
            bottom: 16,
            child: Material(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(24),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: tr('تصغير'),
                      onPressed:
                          _scale <= 1.001 ? null : () => _zoomBy(1 / 1.4),
                      icon: const Icon(Icons.zoom_out, color: Colors.white),
                    ),
                    IconButton(
                      tooltip: tr('تكبير'),
                      onPressed: _scale >= 5.999 ? null : () => _zoomBy(1.4),
                      icon: const Icon(Icons.zoom_in, color: Colors.white),
                    ),
                    IconButton(
                      tooltip: tr('الحجم الأصلي'),
                      onPressed: _scale <= 1.001
                          ? null
                          : () {
                              _tc.value = Matrix4.identity();
                            },
                      icon: const Icon(Icons.fit_screen, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
