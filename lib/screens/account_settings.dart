import 'package:flutter/material.dart';

import '../api.dart';
import '../session.dart';
import '../ui.dart';
import 'delete_account.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

class AccountSettingsView extends StatefulWidget {
  const AccountSettingsView({super.key});

  @override
  State<AccountSettingsView> createState() => _AccountSettingsViewState();
}

class _AccountSettingsViewState extends State<AccountSettingsView> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  bool _busy = false;
  bool _saved = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fill();
  }

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    super.dispose();
  }

  void _fill() {
    final u = Session.i.user ?? <String, dynamic>{};
    _first.text = strOf(u['firstName']);
    _last.text = strOf(u['lastName']);
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
      _saved = false;
    });
    final u = Session.i.user ?? <String, dynamic>{};
    final body = <String, dynamic>{
      'firstName': _first.text.trim(),
      'lastName': _last.text.trim(),
    };
    // Ali (30 Dec): the academic fields are never part of the save; the
    // phone and email ride along unchanged only so the server keeps them.
    for (final k in ['phone', 'email', 'parentPhone']) {
      final v = strOf(u[k]);
      if (v.isNotEmpty) body[k] = v;
    }
    try {
      await Api.put('/api/me', body);
      await Session.i.refreshUser();
      if (!mounted) return;
      setState(() {
        _saved = true;
        _fill();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error =
          e is ApiException ? e.message : tr('البيانات ماحفظتش، جرب تاني'));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final u = Session.i.user ?? <String, dynamic>{};
    return ShellScaffold(
      title: tr('إعدادات الحساب'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          CardBox(
            child: Column(
              children: [
                _field(tr('الاسم الأول'), _first),
                _field(tr('اسم العائلة'), _last),
                // ltr: the number reads +201090872990, not 201090872990+.
                _readonly(tr('رقم الموبايل'), strOf(u['phone']), ltr: true),
                if (strOf(u['email']).isNotEmpty)
                  _readonly(tr('الإيميل'), strOf(u['email']), ltr: true),
                if (strOf(u['code']).isNotEmpty)
                  _readonly(tr('كود الطالب'), strOf(u['code'])),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(_error!,
                        style: TextStyle(
                            fontSize: 12, color: Theme2.danger)),
                  ),
                if (_saved)
                  Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(tr('تم الحفظ ✅'),
                        style: TextStyle(
                            fontSize: 13,
                            color: Theme2.ok,
                            fontWeight: FontWeight.w600)),
                  ),
                PrimaryButton(tr('حفظ'), busy: _busy, onTap: _busy ? null : _save),
              ],
            ),
          ),
          const SizedBox(height: 12),
          CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('حذف الحساب'),
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Theme2.danger)),
                const SizedBox(height: 4),
                Text(tr('حذف الحساب نهائي ومش بيرجع، وكل تقدّمك هيتشال.'),
                    style:
                        TextStyle(fontSize: 12, color: Theme2.muted, height: 1.7)),
                const SizedBox(height: 10),
                SizedBox(
                  height: 40,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const DeleteAccountView())),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme2.danger,
                      side: BorderSide(color: Theme2.danger),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(tr('حذف حسابي')),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, TextEditingController c) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 5),
          TextField(
            enableInteractiveSelection: false,
            controller: c,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: Theme2.bg,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none),
            ),
          ),
        ],
      ),
    );
  }

  Widget _readonly(String label, String value, {bool ltr = false}) {
    // A long email or a long code used to run off the right edge (77px on a
    // 360-wide phone): the value now takes the room that is left and wraps.
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(fontSize: 13, color: Theme2.muted)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(value,
                textAlign: ltr ? TextAlign.start : TextAlign.end,
                textDirection: ltr ? TextDirection.ltr : null,
                style: const TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
