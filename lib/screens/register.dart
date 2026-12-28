import 'package:flutter/material.dart';

import '../api.dart';
import '../session.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String _categoryId = '';
  String _yearId = '';
  List<dynamic> _categories = [];
  List<dynamic> _years = [];
  bool _loadingLists = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadLookups();
  }

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _loadLookups() async {
    try {
      final l = await Api.get('/api/public/lookups');
      if (!mounted) return;
      setState(() {
        _categories = listOf(l['categories']);
        _years = listOf(l['years']);
        _loadingLists = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : tr('تعذر تحميل بيانات التسجيل');
        _loadingLists = false;
      });
    }
  }

  bool get _canSubmit =>
      !_busy &&
      _first.text.trim().isNotEmpty &&
      _phone.text.trim().isNotEmpty &&
      _categoryId.isNotEmpty &&
      _yearId.isNotEmpty &&
      _password.text.isNotEmpty &&
      _confirm.text.isNotEmpty;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    if (_password.text != _confirm.text) {
      setState(() {
        _error = tr('كلمتا المرور غير متطابقتين');
        _busy = false;
      });
      return;
    }
    try {
      await Api.post('/api/auth/register', {
        'firstName': _first.text.trim(),
        'lastName': _last.text.trim(),
        'phone': _phone.text.trim(),
        'categoryId': _categoryId,
        'yearId': _yearId,
        'password': _password.text,
        'confirm': _confirm.text,
      });
      await Session.i.bootstrap();
      if (!mounted) return;
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _busy = false;
      });
    } catch (_) {
      setState(() {
        _error = tr('تعذر إنشاء الحساب');
        _busy = false;
      });
    }
  }

  List<dynamic> get _yearsForCategory {
    if (_categoryId.isEmpty) return const [];
    return _years
        .where((y) => strOf(mapOf(y)['categoryId']) == _categoryId)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('إنشاء حساب'),
      child: _loadingLists
          ? const LoadingBox()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
              children: [
                CardBox(
                  child: Column(
                    children: [
                      _field(tr('الاسم الأول'), _first),
                      _field(tr('الاسم الأخير'), _last),
                      _field(tr('رقم الموبايل'), _phone,
                          keyboard: TextInputType.phone),
                      _picker(
                        label: tr('القسم'),
                        value: _categoryId,
                        items: _categories,
                        placeholder: tr('اختر القسم'),
                        onChanged: (v) => setState(() {
                          _categoryId = v;
                          _yearId = '';
                        }),
                      ),
                      _picker(
                        label: tr('الصف الدراسي'),
                        value: _yearId,
                        items: _yearsForCategory,
                        placeholder: tr('اختر الصف'),
                        onChanged: (v) => setState(() => _yearId = v),
                      ),
                      _field(tr('كلمة المرور'), _password, obscure: true),
                      _field(tr('تأكيد كلمة المرور'), _confirm, obscure: true),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(_error!,
                              style: TextStyle(
                                  color: Theme2.danger,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                        ),
                      const SizedBox(height: 14),
                      PrimaryButton(tr('إنشاء الحساب'),
                          onTap: _canSubmit ? _submit : null,
                          enabled: _canSubmit,
                          busy: _busy),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _field(String label, TextEditingController controller,
      {bool obscure = false, TextInputType? keyboard}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Theme2.text)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Theme2.bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: TextField(
              enableInteractiveSelection: false,
              controller: controller,
              obscureText: obscure,
              keyboardType: keyboard,
              decoration: const InputDecoration(
                  border: InputBorder.none, isDense: true),
            ),
          ),
        ],
      ),
    );
  }

  Widget _picker({
    required String label,
    required String value,
    required List<dynamic> items,
    required String placeholder,
    required ValueChanged<String> onChanged,
  }) {
    final selected = items
        .map(mapOf)
        .where((i) => strOf(i['id']) == value)
        .map((i) => strOf(i['name']))
        .toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Theme2.text)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Theme2.bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: value.isEmpty ? null : value,
                hint: Text(placeholder,
                    style:
                        TextStyle(fontSize: 14, color: Theme2.muted)),
                items: [
                  for (final i in items)
                    DropdownMenuItem(
                      value: strOf(mapOf(i)['id']),
                      child: Text(strOf(mapOf(i)['name']),
                          style: const TextStyle(fontSize: 14)),
                    ),
                ],
                onChanged: (v) => onChanged(v ?? ''),
              ),
            ),
          ),
          if (selected.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(selected.first,
                  style:
                      TextStyle(fontSize: 11, color: Theme2.muted)),
            ),
        ],
      ),
    );
  }
}
