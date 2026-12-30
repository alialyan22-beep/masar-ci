import 'package:flutter/material.dart';

import '../api.dart';
import '../session.dart';
import '../ui.dart';
import 'forgot_password.dart';
import 'register.dart';
import '../i18n.dart';

/// Login screen, drawn to match the Android app: white top bar with the four
/// icons, a big white card on a light pink page, the teacher photo unframed.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _session = Session.i;
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _remember = true;
  bool _showPassword = false;

  static Color get _pink => Theme2.tint;
  static const _rose = Color(0xFFF4436B);
  static Color get _fieldBorder => Theme2.border;
  static Color get _label => Theme2.text;
  static Color get _muted => Theme2.muted;

  @override
  void initState() {
    super.initState();
    // The fields always open empty. Older builds filled them from a saved
    // login, which showed a stale phone number and password on every open.
    Session.clearSavedLogin();
  }

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      !_session.busy &&
      _login.text.trim().isNotEmpty &&
      _password.text.isNotEmpty;

  Future<void> _submit() async {
    await _session.login(_login.text, _password.text, _remember);
    if (!mounted) return;
    if (!_session.loggedIn) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pink,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _topBar(),
            Expanded(
              child: ListenableBuilder(
                listenable: _session,
                builder: (context, _) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                  child: Column(
                    children: [
                      _card(),
                      if (_session.errorMessage != null)
                        Container(
                          margin: const EdgeInsets.only(top: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme2.danger,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(_session.errorMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  height: 1.6)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    return Container(
      decoration: BoxDecoration(
        color: Theme2.card,
        border: Border(bottom: BorderSide(color: Theme2.border)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset('assets/ali_avatar.png',
                width: 44, height: 44, fit: BoxFit.cover),
          ),
        ],
      ),
    );
  }

  Widget _card() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: Theme2.card,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          // The platform's brand logo (app.brand.logo) when it sends one, the
          // shipped drawing otherwise.
          brandLogo(64),
          const SizedBox(height: 12),
          Text(tr('تسجيل الدخول'),
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Theme2.navy)),
          const SizedBox(height: 4),
          Text(tr('مرحباً بعودتك! سجل دخولك للمتابعة'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: _muted)),
          const SizedBox(height: 8),
          Container(
            width: 44,
            height: 3,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              gradient: LinearGradient(
                  colors: [Color(0xFFF9A8BC), Theme2.primary]),
            ),
          ),
          const SizedBox(height: 12),
          _labelText(tr('رقم الهاتف أو البريد الإلكتروني')),
          const SizedBox(height: 6),
          _fieldBox(
            leading: Icon(Icons.phone, size: 20, color: Theme2.muted),
            child: TextField(
              enableInteractiveSelection: false,
              controller: _login,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              keyboardType: TextInputType.text,
              style: TextStyle(fontSize: 15.5, color: _label),
              decoration: InputDecoration(
                hintText: tr('رقم الهاتف أو البريد الإلكتروني'),
                hintStyle: TextStyle(fontSize: 16, color: Theme2.muted),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          const SizedBox(height: 10),
          _labelText(tr('كلمة المرور')),
          const SizedBox(height: 6),
          _fieldBox(
            trailing: InkWell(
              onTap: () => setState(() => _showPassword = !_showPassword),
              child: Icon(
                  _showPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: Theme2.muted),
            ),
            leading: Icon(Icons.lock, size: 20, color: Theme2.muted),
            child: TextField(
              enableInteractiveSelection: false,
              controller: _password,
              obscureText: !_showPassword,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 15.5, color: _label),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: '••••••••',
                hintStyle: TextStyle(fontSize: 15, color: Theme2.muted),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: () => setState(() => _remember = !_remember),
            child: Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: _remember ? Theme2.primary : Theme2.card,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                        color: _remember
                            ? const Color(0xFF2196F3)
                            : Theme2.muted,
                        width: 1.6),
                  ),
                  child: _remember
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : null,
                ),
                const SizedBox(width: 8),
                Text(tr('تذكرني / حفظ الدخول'),
                    style: TextStyle(fontSize: 14.5, color: _label)),
                const Spacer(),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ForgotPasswordView())),
              child: Text(tr('نسيت كلمة المرور؟'),
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Theme2.primary)),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _canSubmit ? _submit : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _rose,
                disabledBackgroundColor: _rose.withOpacity(0.45),
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: _session.busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.2, color: Colors.white))
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.person, color: Colors.white, size: 22),
                        SizedBox(width: 8),
                        Text(tr('تسجيل الدخول'),
                            style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: Colors.white)),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(tr('ليس لديك حساب؟ '),
                  style: TextStyle(fontSize: 14, color: _label)),
              GestureDetector(
                onTap: _session.busy
                    ? null
                    : () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const RegisterScreen())),
                child: Text(tr('إنشاء حساب جديد'),
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Theme2.primary)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _labelText(String text) => Align(
        alignment: Alignment.centerRight,
        child: Text(text,
            style: TextStyle(
                fontSize: 15.5, fontWeight: FontWeight.w500, color: _label)),
      );

  Widget _fieldBox(
      {required Widget child, Widget? leading, Widget? trailing}) {
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Theme2.cardAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _fieldBorder, width: 1.6),
      ),
      child: Row(
        children: [
          if (leading != null) leading,
          Expanded(child: child),
          if (trailing != null) trailing,
        ],
      ),
    );
  }
}
