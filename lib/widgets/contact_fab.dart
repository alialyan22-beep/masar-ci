import 'package:flutter/material.dart';

import '../main.dart'
    show kMessenger, kWhatsApp, openMessenger, openTelegram, openWhatsApp;
import '../ui.dart';
import '../i18n.dart';

/// Floating contact button: a small transparent overlay that cycles WhatsApp /
/// Telegram / Messenger and opens a sheet with the three channels, each one
/// opening its own app. It reserves no space: the page keeps its full height.
/// It hides itself while the keyboard is open, so it never sits on top of a
/// text field or a send button.
/// Turned off while the store screenshots are rendered, so the floating button
/// does not sit on top of the artwork. Always true in the app itself.
bool kContactFabVisible = true;

/// Hidden while the page is scrolling down, back as soon as it stops or the
/// student scrolls up, so the button never sits over a card or a button.
final ValueNotifier<bool> fabHidden = ValueNotifier<bool>(false);

class ContactFab extends StatefulWidget {
  const ContactFab({super.key});

  @override
  State<ContactFab> createState() => _ContactFabState();
}

class _ContactFabState extends State<ContactFab> {
  static List<List<Object>> get _channels => [
        [
          Icons.chat,
          Color(0xFF25D366),
          tr('واتساب'),
          'https://wa.me/$kWhatsApp'
        ],
        [
          Icons.send,
          Color(0xFF229ED9),
          tr('تيليجرام'),
          'https://t.me/+$kWhatsApp'
        ],
        [
          Icons.messenger_outline,
          Color(0xFF0084FF),
          tr('ماسنجر'),
          'https://m.me/$kMessenger'
        ],
      ];

  @override
  Widget build(BuildContext context) {
    if (!kContactFabVisible) return const SizedBox.shrink();
    // A steady WhatsApp button: the student recognises it at once, and the
    // other channels wait inside the sheet.
    const icon = Icons.chat;
    final color = _channels[0][1] as Color;
    final label = tr('تواصل معنا');
    return ValueListenableBuilder<bool>(
      valueListenable: fabHidden,
      builder: (context, hidden, child) => AnimatedSlide(
        offset: hidden ? const Offset(0, 1.4) : Offset.zero,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        child: AnimatedOpacity(
          opacity: hidden ? 0 : 1,
          duration: const Duration(milliseconds: 180),
          child: IgnorePointer(ignoring: hidden, child: child),
        ),
      ),
      child: FloatingActionButton(
        // Out of the Hero system: several screens keep one of these alive at the
        // same time, and the default shared hero tag makes the button vanish
        // during navigation.
        heroTag: null,
        mini: false,
        backgroundColor: color,
        tooltip: label,
        onPressed: () {
          showModalBottomSheet(
            context: context,
            backgroundColor: Theme2.card,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            builder: (ctx) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(tr('تواصل معنا'),
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Theme2.text)),
                  ),
                  for (final c in _channels)
                    ListTile(
                      leading: Icon(c[0] as IconData, color: c[1] as Color),
                      title: Text(c[2] as String),
                      onTap: () {
                        Navigator.pop(ctx);
                        if (c[2] == tr('واتساب')) {
                          openWhatsApp();
                        } else if (c[2] == tr('تيليجرام')) {
                          openTelegram();
                        } else {
                          openMessenger();
                        }
                      },
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          );
        },
        child: Icon(icon, size: 26, color: Colors.white),
      ),
    );
  }
}
