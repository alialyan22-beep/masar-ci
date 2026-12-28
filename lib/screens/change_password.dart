import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

class ChangePasswordView extends StatefulWidget {
  const ChangePasswordView({super.key});

  @override
  State<ChangePasswordView> createState() => _ChangePasswordViewState();
}

class _ChangePasswordViewState extends State<ChangePasswordView> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  bool _done = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_current.text.isEmpty) {
      setState(() => _error = tr('اكتب كلمة السر الحالية'));
      return;
    }
    if (_next.text.length < 6) {
      setState(() => _error = tr('كلمة السر الجديدة 6 حروف على الأقل'));
      return;
    }
    if (_next.text != _again.text) {
      setState(() => _error = tr('كلمة السر الجديدة مش متطابقة'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _done = false;
    });
    try {
      await Api.put('/api/me', {
        'currentPassword': _current.text,
        'newPassword': _next.text,
      });
      if (!mounted) return;
      setState(() {
        _done = true;
        _current.clear();
        _next.clear();
        _again.clear();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error =
          e is ApiException ? e.message : tr('كلمة السر مابتغيرتش، جرب تاني'));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('تغيير كلمة السر'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          CardBox(
            child: Column(
              children: [
                _field(tr('كلمة السر الحالية'), _current),
                _field(tr('كلمة السر الجديدة'), _next),
                _field(tr('تأكيد كلمة السر الجديدة'), _again),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(_error!,
                        style: TextStyle(
                            fontSize: 12, color: Theme2.danger)),
                  ),
                if (_done)
                  Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(tr('تم تغيير كلمة السر ✅'),
                        style: TextStyle(
                            fontSize: 13,
                            color: Theme2.ok,
                            fontWeight: FontWeight.w600)),
                  ),
                PrimaryButton(tr('حفظ'), busy: _busy, onTap: _busy ? null : _save),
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
            obscureText: true,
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
}
