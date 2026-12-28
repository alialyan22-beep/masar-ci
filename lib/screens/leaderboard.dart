import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

/// «لوحة المتصدرين» — the optional leaderboard the web dashboard shows.
/// Participation is opt-in: the toggle sends PUT /api/student/leaderboard
/// with `{joined: bool}`, exactly like the platform's own button.
class LeaderboardView extends StatefulWidget {
  const LeaderboardView({super.key});

  @override
  State<LeaderboardView> createState() => _LeaderboardViewState();
}

class _LeaderboardViewState extends State<LeaderboardView> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await Api.get('/api/student/leaderboard');
      if (!mounted) return;
      setState(() {
        _data = d;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  Future<void> _toggle() async {
    final joined = boolOf(_data?['joined']) == true;
    setState(() => _busy = true);
    try {
      await Api.put('/api/student/leaderboard', {'joined': !joined});
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final joined = boolOf(_data?['joined']) == true;
    final rows = listOf(_data?['rows']);
    return ShellScaffold(
      title: tr('لوحة المتصدرين'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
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
                Text(tr('لوحة المتصدرين'),
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white)),
                const SizedBox(height: 6),
                Text(
                    tr('المشاركة اختيارية. عند الانضمام يظهر اسمك الأول وصورتك ونقاطك للطلاب المشاركين.'),
                    style: TextStyle(
                        fontSize: 12.5, color: Color(0xE6FFFFFF), height: 1.8)),
                const SizedBox(height: 12),
                if (_data != null)
                  InkWell(
                    onTap: _busy ? null : _toggle,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 9),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(10),
                        border:
                            Border.all(color: Colors.white.withOpacity(0.5)),
                      ),
                      child: Text(
                          _busy
                              ? '...'
                              : (joined
                                  ? tr('إخفاء اسمي من اللوحة')
                                  : tr('انضم للوحة المتصدرين')),
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.white)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_error != null)
            MessageView(
              icon: '⚠️',
              title: tr('مش قادر أحمّل لوحة المتصدرين'),
              detail: _error!,
            )
          else if (_data == null)
            const LoadingBox()
          else if (!joined)
            MessageView(
              icon: '🏅',
              title: tr('انضم لعرض ترتيب المشاركين'),
              detail: tr('المشاركة اختيارية، وتقدر تخفي اسمك في أي وقت.'),
            )
          else if (rows.isEmpty)
            MessageView(
              icon: '🏅',
              title: tr('لا يوجد مشاركون بعد'),
              detail: tr('أول ما ينضم طلاب تانيين هيظهر ترتيبهم هنا.'),
            )
          else
            for (var i = 0; i < rows.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _row(i + 1, mapOf(rows[i])),
              ),
        ],
      ),
    );
  }

  Widget _row(int rank, Map<String, dynamic> r) {
    final mine = boolOf(r['mine']) == true;
    final photo = strOf(r['photo']);
    return CardBox(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 26,
            child: Text('$rank',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: rank <= 3 ? Theme2.primary : Theme2.muted)),
          ),
          const SizedBox(width: 6),
          if (photo.isEmpty)
            const Text('👤', style: TextStyle(fontSize: 18))
          else
            RemoteImage(photo, height: 30, width: 30, corner: 15),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
                tr('${strOf(r['firstName'])}${mine ? ' (أنت)' : ''}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: mine ? FontWeight.w700 : FontWeight.w500,
                    color: Theme2.text)),
          ),
          Text(tr('${intOf(r['points']) ?? 0} نقطة'),
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Theme2.muted)),
        ],
      ),
    );
  }
}
