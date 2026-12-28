import 'package:flutter/material.dart';

import '../session.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

class DeleteAccountView extends StatefulWidget {
  const DeleteAccountView({super.key});

  @override
  State<DeleteAccountView> createState() => _DeleteAccountViewState();
}

class _DeleteAccountViewState extends State<DeleteAccountView> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_password.text.isEmpty) {
      setState(() => _error = tr('اكتب كلمة السر للتأكيد'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await Session.i.deleteAccount(_password.text);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _error = err;
        _busy = false;
      });
      return;
    }
    // The account is gone and the session is cleared, so the app is showing the
    // login screen underneath: drop every pushed screen instead of leaving the
    // student on a dead «حذف الحساب» page with a spinner.
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('حذف الحساب'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('تحذير'),
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Theme2.danger)),
                const SizedBox(height: 6),
                Text(
                    tr('حذف الحساب بيشيل كل بياناتك وتقدمك في الكورسات والشهادات، ومش ممكن ترجعه.'),
                    style:
                        TextStyle(fontSize: 13, color: Theme2.muted, height: 1.8)),
                const SizedBox(height: 12),
                Text(tr('كلمة السر للتأكيد'),
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                TextField(
                  enableInteractiveSelection: false,
                  controller: _password,
                  obscureText: true,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: Theme2.bg,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(_error!,
                        style: TextStyle(
                            fontSize: 12, color: Theme2.danger)),
                  ),
                const SizedBox(height: 14),
                PrimaryButton(tr('احذف حسابي نهائي'),
                    busy: _busy,
                    onTap: _busy ? null : _delete),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
