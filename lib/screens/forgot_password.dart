import 'package:flutter/material.dart';

import '../api.dart';
import '../session.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

/// «نسيت كلمة المرور؟» — the same two steps the platform's page has:
/// 1. the student sends their phone or email; the platform's admin sets the new
///    password and sends it on WhatsApp (`requested`), or a 6-digit code goes to
///    the account's email;
/// 2. with a code, the student types it with the new password.
class ForgotPasswordView extends StatefulWidget {
  const ForgotPasswordView({super.key});

  @override
  State<ForgotPasswordView> createState() => _ForgotPasswordViewState();
}

class _ForgotPasswordViewState extends State<ForgotPasswordView> {
  final _login = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _requested = false;
  bool _needCode = false;
  String? _error;
  String _sentTo = '';

  @override
  void dispose() {
    _login.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final login = _login.text.trim();
    if (login.isEmpty) {
      setState(() => _error = tr('اكتب رقم الهاتف أو البريد الإلكتروني'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await Api.post('/api/auth/forgot', {'login': login});
      if (!mounted) return;
      setState(() {
        _sentTo = login;
        if (boolOf(r['requested']) == true) {
          _requested = true;
        } else {
          _needCode = true;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e is ApiException ? e.message : tr('تعذر إرسال الطلب'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final code = _code.text.replaceAll(RegExp(r'[^0-9]'), '');
    final pass = _password.text;
    if (code.length != 6) {
      setState(() => _error = tr('رمز الاستعادة 6 أرقام'));
      return;
    }
    if (pass.length < 8) {
      setState(() => _error = tr('كلمة المرور الجديدة 8 أحرف على الأقل'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await Api.post('/api/auth/reset',
          {'login': _sentTo, 'code': code, 'newPassword': pass});
      final u = r['user'];
      if (u is Map && (u['role'] ?? '') == 'student') {
        Session.i.user = Map<String, dynamic>.from(u);
        if (!mounted) return;
        Navigator.of(context).popUntil((route) => route.isFirst);
        return;
      }
      if (!mounted) return;
      setState(() {
        _needCode = false;
        _requested = false;
        _error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('تم تغيير كلمة المرور. يمكنك تسجيل الدخول الآن.'))));
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() =>
          _error = e is ApiException ? e.message : tr('تعذر تغيير كلمة المرور'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('استعادة كلمة المرور'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionTitle(tr('نسيت كلمة المرور؟')),
                const SizedBox(height: 8),
                if (_requested)
                  Text(
                      tr('تم إرسال طلبك إلى إدارة المنصة. هتوصلك كلمة المرور الجديدة على رقم الواتساب بتاعك.'),
                      style: TextStyle(fontSize: 14, height: 1.8))
                else if (_needCode) ...[
                  Text(
                      tr('أرسلنا رمز من 6 أرقام إلى بريدك الإلكتروني ($_sentTo). اكتبه هنا مع كلمة المرور الجديدة.'),
                      style: const TextStyle(fontSize: 14, height: 1.8)),
                  const SizedBox(height: 12),
                  _label(tr('رمز الاستعادة')),
                  _field(_code,
                      hint: tr('6 أرقام'),
                      keyboard: TextInputType.number,
                      maxLength: 6),
                  const SizedBox(height: 10),
                  _label(tr('كلمة المرور الجديدة')),
                  _field(_password, hint: tr('8 أحرف على الأقل'), obscure: true),
                  const SizedBox(height: 14),
                  PrimaryButton(_busy ? tr('جاري…') : tr('تغيير كلمة المرور'),
                      onTap: _busy ? null : _reset),
                ] else ...[
                  Text(
                      tr('اكتب بريدك الإلكتروني أو رقم هاتفك المسجل، وهنبعت طلبك لإدارة المنصة.'),
                      style: TextStyle(fontSize: 14, height: 1.8)),
                  const SizedBox(height: 12),
                  _label(tr('رقم الهاتف أو البريد الإلكتروني')),
                  _field(_login, hint: tr('رقم الهاتف أو البريد الإلكتروني')),
                  const SizedBox(height: 14),
                  PrimaryButton(_busy ? tr('جاري…') : tr('إرسال الطلب'),
                      onTap: _busy ? null : _send),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Theme2.danger)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Align(
          alignment: Alignment.centerRight,
          child: Text(text,
              style: const TextStyle(
                  fontSize: 13.5, fontWeight: FontWeight.w500)),
        ),
      );

  Widget _field(TextEditingController c,
      {String hint = '',
      bool obscure = false,
      TextInputType? keyboard,
      int? maxLength}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Theme2.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme2.softBrand, width: 1.6),
      ),
      child: TextField(
        controller: c,
        obscureText: obscure,
        keyboardType: keyboard,
        maxLength: maxLength,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.right,
        style: const TextStyle(fontSize: 15),
        decoration: InputDecoration(
          hintText: hint,
          counterText: '',
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }
}
