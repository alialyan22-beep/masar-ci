import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart'
    show openEmail, openMessenger, openTelegram, openWhatsApp;
import '../session.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

class ContactView extends StatefulWidget {
  const ContactView({super.key});

  @override
  State<ContactView> createState() => _ContactViewState();
}

class _ContactViewState extends State<ContactView> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _message = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final u = Session.i.user ?? <String, dynamic>{};
    _name.text = Session.i.displayName;
    _phone.text = strOf(u['phone']);
    _email.text = strOf(u['email']);
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_message.text.trim().length < 5) {
      setState(() => _error = tr('اكتب رسالتك الأول'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _sent = false;
    });
    try {
      await Api.post('/api/public/contact', {
        'name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'email': _email.text.trim(),
        'message': _message.text.trim(),
      });
      if (!mounted) return;
      setState(() {
        _sent = true;
        _message.clear();
      });
    } catch (e) {
      if (!mounted) return;
      setState(
          () => _error = e is ApiException ? e.message : tr('الرسالة مابعتتش، جرب تاني'));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('تواصل معنا'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('كلّمنا على اللي يريحك'),
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(tr('كله من جوه التطبيق، من غير متصفح.'),
                    style: TextStyle(fontSize: 12, color: Theme2.muted)),
                const SizedBox(height: 6),
                _channel(Icons.chat, const Color(0xFF25D366), tr('واتساب'),
                    openWhatsApp),
                _channel(Icons.send, const Color(0xFF229ED9), tr('تيليجرام'),
                    openTelegram),
                _channel(Icons.messenger_outline, const Color(0xFF0084FF),
                    tr('ماسنجر'), openMessenger),
                _channel(Icons.mail_outline, Theme2.primary, tr('إيميل'),
                    openEmail),
              ],
            ),
          ),
          const SizedBox(height: 12),
          CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('ابعتلنا رسالة وهنرد عليك في أقرب وقت.'),
                    style: TextStyle(fontSize: 13, color: Theme2.muted)),
                const SizedBox(height: 12),
                _field(tr('الاسم'), _name),
                _field(tr('رقم الموبايل'), _phone,
                    keyboard: TextInputType.phone),
                _field(tr('الإيميل'), _email,
                    keyboard: TextInputType.emailAddress, ltr: true),
                const SizedBox(height: 4),
                Text(tr('رسالتك'),
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                TextField(
                  enableInteractiveSelection: false,
                  controller: _message,
                  minLines: 4,
                  maxLines: 7,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: tr('اكتب هنا…'),
                    filled: true,
                    fillColor: Theme2.bg,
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
                if (_sent)
                  Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text(tr('تم إرسال رسالتك، شكرًا لك ✅'),
                        style: TextStyle(
                            fontSize: 13,
                            color: Theme2.ok,
                            fontWeight: FontWeight.w600)),
                  ),
                const SizedBox(height: 12),
                PrimaryButton(tr('إرسال'),
                    busy: _busy,
                    onTap: _busy ? null : _send),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _channel(
      IconData icon, Color color, String label, Future<void> Function() open) {
    return InkWell(
      onTap: open,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600)),
            ),
            Icon(Icons.chevron_left, size: 18, color: Theme2.muted),
          ],
        ),
      ),
    );
  }

  Widget _field(String label, TextEditingController c,
      {TextInputType? keyboard, bool ltr = false}) {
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
            keyboardType: keyboard,
            textDirection: ltr ? TextDirection.ltr : null,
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
