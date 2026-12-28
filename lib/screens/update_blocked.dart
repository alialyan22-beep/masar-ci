import 'package:flutter/material.dart';

import '../main.dart' show openUrl;
import '../platform.dart';
import '../ui.dart';
import '../i18n.dart';

class UpdateBlockedScreen extends StatelessWidget {
  const UpdateBlockedScreen(
      {super.key,
      required this.minVersion,
      this.storeUrl,
      this.message = '',
      this.onContinue});
  final String minVersion;
  final String? storeUrl;

  /// The platform's own wording (settings.appUpdateMsg).
  final String message;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    // On iOS there may be no App Store listing yet. The screen then says the
    // new version is not out yet and lets the student carry on with this one.
    final softNotice = kIsIOS && storeUrl == null;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.system_update, size: 64, color: Theme2.primary),
              const SizedBox(height: 16),
              Text(softNotice ? tr('نسخة أحدث من التطبيق') : tr('محتاج تحديث للتطبيق'),
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Text(
                softNotice
                    ? tr('فيه نسخة أحدث من التطبيق. النسخة الجديدة لسه مش منشورة على المتجر، وتقدر تكمل على النسخة الحالية لحد ما تنزل.')
                    : (message.isNotEmpty
                        ? message
                        : tr('فيه نسخة أحدث من التطبيق ($minVersion). حدّث التطبيق عشان تكمل.')),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 14, color: Theme2.muted, height: 1.8),
              ),
              const SizedBox(height: 20),
              if (storeUrl != null)
                PrimaryButton(tr('تحديث التطبيق'),
                    onTap: () => openUrl(storeUrl!))
              else if (!softNotice)
                Text(tr('النسخة الجديدة لسه مش منشورة على المتجر.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Theme2.muted)),
              const SizedBox(height: 10),
              if (softNotice && onContinue != null)
                PrimaryButton(tr('متابعة'), onTap: onContinue!)
              else if (!softNotice && onContinue != null)
                TextButton(
                  onPressed: onContinue,
                  child: Text(tr('متابعة'),
                      style: TextStyle(color: Theme2.muted)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
