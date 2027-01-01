import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart' show openUrl;
import '../platform.dart';
import '../session.dart';
import '../theme.dart';
import '../ui.dart';
import 'change_password.dart';
import 'delete_account.dart';
import '../widgets/student_avatar.dart';
import '../i18n.dart';

/// «حسابي» — the platform's one-page form (app-alielian.com, stuProfile):
/// المعلومات الشخصية، المعلومات الأكاديمية، حفظ التغييرات، تغيير كلمة المرور،
/// then حذف الحساب. Everything else that used to live here moved to the side
/// menu, exactly like the site.
class AccountView extends StatefulWidget {
  const AccountView({super.key});

  @override
  State<AccountView> createState() => _AccountViewState();
}

class _AccountViewState extends State<AccountView> {
  final ScrollController _scrollCtl = ScrollController();
  final GlobalKey _personalKey = GlobalKey();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _parentPhone = TextEditingController();

  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _years = [];
  List<Map<String, dynamic>> _governorates = [];
  String _categoryId = '';
  String _yearId = '';
  String _governorateId = '';
  // «ارفع صورتك» (Ali, 1 Jan): the student's own picture, saved on his account.
  String _photo = '';
  bool _photoBusy = false;
  String? _photoError;

  bool _loading = true;
  bool _busy = false;
  bool _saved = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fill();
    _loadLookups();
  }

  @override
  void dispose() {
    _scrollCtl.dispose();
    _first.dispose();
    _last.dispose();
    _phone.dispose();
    _email.dispose();
    _parentPhone.dispose();
    super.dispose();
  }

  void _fill() {
    final u = Session.i.user ?? <String, dynamic>{};
    _first.text = strOf(u['firstName']);
    _last.text = strOf(u['lastName']);
    _phone.text = strOf(u['phone']);
    _email.text = strOf(u['email']);
    _parentPhone.text = strOf(u['parentPhone']);
    _categoryId = strOf(u['categoryId']);
    _yearId = strOf(u['yearId']);
    _governorateId = strOf(u['governorateId']);
    _photo = strOf(u['photo']).trim();
  }

  Future<void> _pickPhoto() async {
    setState(() {
      _photoBusy = true;
      _photoError = null;
    });
    try {
      final photo = await pickAndUploadStudentPhoto();
      if (!mounted) return;
      if (photo != null) setState(() => _photo = photo);
    } catch (e) {
      if (!mounted) return;
      setState(() => _photoError = photoUploadError(e));
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Future<void> _removePhoto() async {
    setState(() {
      _photoBusy = true;
      _photoError = null;
    });
    try {
      await removeStudentPhoto();
      if (!mounted) return;
      setState(() => _photo = '');
    } catch (e) {
      if (!mounted) return;
      setState(() => _photoError = photoUploadError(e));
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  /// The picture and the one button that changes it, above the personal data.
  Widget _photoCard() {
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          StudentAvatar(size: 84, photo: _photo),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _photoBusy ? null : _pickPhoto,
                icon: _photoBusy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.photo_camera_outlined, size: 18),
                label: Text(tr('ارفع صورتك')),
              ),
              if (_photo.isNotEmpty) ...[
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: _photoBusy ? null : _removePhoto,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: Text(tr('حذف الصورة')),
                ),
              ],
            ],
          ),
          if (_photoError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_photoError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Theme2.danger)),
            ),
        ],
      ),
    );
  }

  Future<void> _loadLookups() async {
    try {
      final d = await Api.publicGet('/api/public/lookups');
      if (!mounted) return;
      setState(() {
        _categories = listOf(d['categories']).map(mapOf).toList();
        _years = listOf(d['years']).map(mapOf).toList();
        _governorates = listOf(d['governorates']).map(mapOf).toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
      _saved = false;
    });
    try {
      // Ali (30 Dec): the name and the email are what is written back. The
      // phone and the parent's number are shown, not edited, and the academic
      // fields (القسم / السنة / المحافظة) are never sent in the save.
      await Api.put('/api/me', {
        'firstName': _first.text.trim(),
        'lastName': _last.text.trim(),
        'email': _email.text.trim(),
        // Ali (1 Jan): the governorate is the student's to change.
        'governorateId': _governorateId,
      });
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
    final name =
        Session.i.displayName.isEmpty ? tr('طالب') : Session.i.displayName;
    final phone = strOf((Session.i.user ?? {})['phone']);
    return Scaffold(
      body: ListView(
        controller: _scrollCtl,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 190),
        children: [
          PageHeader(
            glyph: Icons.person_outline,
            title: tr('حسابي'),
            subtitle: '$name · $phone',
          ),
          const SizedBox(height: 10),
          _photoCard(),
          const SizedBox(height: 14),
          CardBox(
            key: _personalKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('المعلومات الشخصية'),
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Theme2.navy)),
                const SizedBox(height: 12),
                _field(tr('الاسم الأول'), _first),
                _field(tr('الاسم الأخير'), _last),
                // Ali (30 Dec): the phone and the parent's number are locked
                // for display; the email and the name are the editable ones.
                _locked(tr('الهاتف'), _phone.text.trim(), ltr: true),
                _field(tr('البريد الإلكتروني'), _email,
                    keyboard: TextInputType.emailAddress,
                    hint: 'example@mail.com',
                    ltr: true),
                _locked(tr('رقم ولي الأمر'), _parentPhone.text.trim(),
                    ltr: true),
                const SizedBox(height: 6),
                Text(tr('المعلومات الأكاديمية'),
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Theme2.navy)),
                const SizedBox(height: 12),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else ...[
                  // Ali (25 Dec): once the student is registered, the two
                  // academic fields are shown only, not changeable.
                  _locked(tr('فئة السنة الدراسية'),
                      _nameOf(_categories, _categoryId)),
                  _locked(tr('السنة الدراسية'), _nameOf(_years, _yearId)),
                  // Ali (1 Jan): the student writes or changes his own
                  // governorate and it is saved on his account.
                  _dropdown(
                      tr('المحافظة'),
                      _governorateId,
                      _governorates,
                      (v) => setState(() => _governorateId = v)),
                ],
                const SizedBox(height: 6),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(_error!,
                        style: TextStyle(fontSize: 12, color: Theme2.danger)),
                  ),
                if (_saved)
                  Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(tr('تم الحفظ'),
                        style: TextStyle(
                            fontSize: 13,
                            color: Theme2.ok,
                            fontWeight: FontWeight.w700)),
                  ),
                PrimaryButton(tr('حفظ التغييرات'),
                    busy: _busy, onTap: _busy ? null : _save),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // «مظهر التطبيق»: the light direction is the default, the dark one is
          // the option Ali approved. «حسب النظام» follows the phone.
          CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('مظهر التطبيق'),
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Theme2.navy)),
                const SizedBox(height: 10),
                ValueListenableBuilder<String>(
                  valueListenable: ThemeCtl.mode,
                  builder: (context, mode, _) => Row(
                    children: [
                      Expanded(
                        child: _modeButton(
                            ThemeCtl.light, tr('فاتح'), mode == ThemeCtl.light),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _modeButton(
                            ThemeCtl.dark, tr('داكن'), mode == ThemeCtl.dark),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _modeButton(ThemeCtl.system, tr('حسب النظام'),
                            mode == ThemeCtl.system),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // «حجم الخط»: one setting for the whole app.
          CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('حجم الخط'),
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Theme2.navy)),
                const SizedBox(height: 10),
                ValueListenableBuilder<double>(
                  valueListenable: ThemeCtl.scale,
                  builder: (context, scale, _) => Row(
                    children: [
                      Expanded(child: _sizeButton(1.0, tr('عادي'), scale)),
                      const SizedBox(width: 8),
                      Expanded(child: _sizeButton(1.15, tr('كبير'), scale)),
                      const SizedBox(width: 8),
                      Expanded(child: _sizeButton(1.3, tr('أكبر'), scale)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Arabic is the default; English switches the interface and flips the
          // direction. The choice is kept on the device.
          CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('لغة التطبيق'),
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Theme2.navy)),
                const SizedBox(height: 10),
                ValueListenableBuilder<String>(
                  valueListenable: I18n.lang,
                  builder: (context, lang, _) => Row(
                    children: [
                      Expanded(
                        child: _langButton('ar', tr('عربي'), lang == I18n.ar),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _langButton('en', 'English', lang == I18n.en),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('تغيير كلمة المرور'),
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Theme2.navy)),
                const SizedBox(height: 6),
                Text(
                    tr('هتكتب كلمة السر الحالية والجديدة، والتغيير بيتم على المنصة.'),
                    style: TextStyle(fontSize: 12.5, color: Theme2.muted)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const ChangePasswordView())),
                    icon: const Icon(Icons.lock_outline, size: 18),
                    label: Text(tr('تغيير كلمة المرور'),
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme2.primary,
                      side: BorderSide(color: Theme2.primary, width: 1.4),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // App Review 5.1.1(i): the policy has to be reachable from inside
          // the app, and «حسابي» is where a student looks for it.
          if (kIsIOS) ...[
            CardBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(tr('سياسة الخصوصية'),
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(tr('اعرف إزاي بنجمع بياناتك ونستخدمها ونحميها، وإزاي تطلب حذفها.'),
                      style: TextStyle(
                          fontSize: 12.5, color: Theme2.muted, height: 1.7)),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 44,
                    child: OutlinedButton(
                      onPressed: () => openUrl(kPrivacyUrl),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme2.primary,
                        backgroundColor: Theme2.softBrand,
                        side: BorderSide(color: Theme2.softBrand),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(tr('افتح سياسة الخصوصية'),
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('حذف الحساب'),
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFB91C1C))),
                const SizedBox(height: 6),
                Text(
                    tr('يمكنك حذف حسابك وبياناتك نهائياً من المنصة في أي وقت.'),
                    style: TextStyle(
                        fontSize: 12.5, color: Theme2.muted, height: 1.7)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const DeleteAccountView())),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB91C1C),
                      backgroundColor: Theme2.softBrand,
                      side: BorderSide(color: Theme2.softBrand),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(tr('حذف الحساب'),
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _nameOf(List<Map<String, dynamic>> items, String id) {
    if (id.isEmpty) return '-';
    for (final i in items) {
      if (strOf(i['id']) == id) return strOf(i['name']);
    }
    return id;
  }

  /// A value the student can read but not change (locked academic fields).
  Widget _locked(String label, String value, {bool ltr = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Theme2.muted)),
          Container(
            padding: const EdgeInsets.only(bottom: 9, top: 4),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Theme2.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  // The value keeps its own direction (a phone number stays
                  // LTR) but sits on the same edge as every other row, so the
                  // locked rows line up with the rest of the table.
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(value.isEmpty ? '—' : value,
                        textDirection:
                            ltr ? TextDirection.ltr : TextDirection.rtl,
                        style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: Theme2.text)),
                  ),
                ),
                Icon(Icons.lock_outline, size: 14, color: Theme2.muted),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, TextEditingController c,
      {TextInputType? keyboard, String? hint, bool ltr = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Theme2.muted)),
          const SizedBox(height: 2),
          TextField(
            enableInteractiveSelection: false,
            controller: c,
            keyboardType: keyboard,
            textDirection: ltr ? TextDirection.ltr : null,
            textAlign: TextAlign.right,
            style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: Theme2.text),
            decoration: InputDecoration(
              isDense: true,
              hintText: hint,
              hintStyle: TextStyle(fontSize: 13, color: Theme2.muted),
              filled: false,
              contentPadding: const EdgeInsets.only(bottom: 8),
              border: InputBorder.none,
              enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: Theme2.border)),
              focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: Theme2.primary)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dropdown(String label, String value, List<Map<String, dynamic>> items,
      ValueChanged<String> onChanged) {
    final ids = {for (final i in items) strOf(i['id'])};
    final current = ids.contains(value) ? value : '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Theme2.text)),
          const SizedBox(height: 6),
          Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Theme2.card,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme2.border),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: current,
                isExpanded: true,
                icon: const Icon(Icons.expand_more, size: 20),
                style: TextStyle(
                    fontFamily: 'Cairo', fontSize: 14, color: Theme2.text),
                items: [
                  const DropdownMenuItem<String>(value: '', child: Text('-')),
                  for (final i in items)
                    DropdownMenuItem<String>(
                        value: strOf(i['id']), child: Text(strOf(i['name']))),
                ],
                onChanged: (v) => onChanged(v ?? ''),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sizeButton(double value, String label, double active) {
    final on = (active - value).abs() < 0.01;
    return SizedBox(
      height: 42,
      child: OutlinedButton(
        onPressed: on ? null : () => ThemeCtl.setScale(value),
        style: OutlinedButton.styleFrom(
          backgroundColor: on ? Theme2.primary : Theme2.card,
          disabledBackgroundColor: Theme2.primary,
          foregroundColor: on ? Colors.white : Theme2.text,
          disabledForegroundColor: Colors.white,
          side: BorderSide(
              color: on ? Theme2.primary : Theme2.border, width: 1.4),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }

  Widget _modeButton(String value, String label, bool active) {
    return SizedBox(
      height: 42,
      child: OutlinedButton(
        onPressed: active ? null : () => ThemeCtl.set(value),
        style: OutlinedButton.styleFrom(
          backgroundColor: active ? Theme2.primary : Theme2.card,
          disabledBackgroundColor: Theme2.primary,
          foregroundColor: active ? Colors.white : Theme2.text,
          disabledForegroundColor: Colors.white,
          side: BorderSide(
              color: active ? Theme2.primary : Theme2.border, width: 1.4),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }

  Widget _langButton(String code, String label, bool active) {
    return SizedBox(
      height: 42,
      child: OutlinedButton(
        onPressed: active ? null : () => I18n.set(code),
        style: OutlinedButton.styleFrom(
          backgroundColor: active ? Theme2.primary : Theme2.card,
          disabledBackgroundColor: Theme2.primary,
          side: BorderSide(
              color: active ? Theme2.primary : Theme2.border, width: 1.4),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: active ? Colors.white : Theme2.muted)),
      ),
    );
  }
}
