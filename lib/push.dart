import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'firebase_config.dart';
import 'ui.dart';
import 'screens/certificates.dart';
import 'screens/books.dart';
import 'screens/live.dart';
import 'screens/notifications.dart';
import 'screens/orders.dart';
import 'screens/tools.dart';
import 'widgets/shell.dart';
import 'i18n.dart';

/// Push notifications through Firebase Cloud Messaging.
///
/// The platform sends an FCM message to the device token this class registers
/// for the signed-in student; the app shows it in the phone's notification
/// tray when it is closed, and as a small banner when it is open. Tapping it
/// opens the screen the notification points at.
/// Runs when a message arrives while the app is closed. A message that carries
/// a `notification` block is drawn by Android itself; a data-only one is drawn
/// here, because otherwise nothing would ever reach the status bar.
@pragma('vm:entry-point')
Future<void> pushBackgroundHandler(RemoteMessage message) async {
  if (message.notification != null) return;
  await Push.showLocal(
    title: '${message.data['title'] ?? ''}',
    body: '${message.data['body'] ?? message.data['message'] ?? ''}',
    payload: '${message.data['link'] ?? ''}',
  );
}

class Push {
  Push._();

  /// Shown above every screen, so a foreground message can be announced.
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static bool _ready = false;
  static String? _token;

  /// The same channel id the manifest names as Firebase's default, so an
  /// in-app notification and a pushed one share one channel (importance HIGH,
  /// which is what makes it show in the status bar).
  static const String channelId = 'masar_high_v2';
  static const String channelName = 'إشعارات مسار';
  static const String channelDesc = 'إشعارات الحصص والامتحانات والرسائل';

  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  static bool _localReady = false;

  /// Creates the channel and prepares the plugin. Safe to call more than once.
  static Future<void> _initLocal() async {
    if (_localReady) return;
    const android = AndroidInitializationSettings('@drawable/ic_stat_masar');
    const ios = DarwinInitializationSettings();
    await _local.initialize(
      const InitializationSettings(android: android, iOS: ios, macOS: ios),
      // Tapping the notification opens the screen the platform pointed at.
      onDidReceiveNotificationResponse: (r) => openLink(r.payload ?? ''),
    );
    if (Platform.isAndroid) {
      final ch = AndroidNotificationChannel(
        channelId,
        channelName,
        description: channelDesc,
        // Importance.max is what makes the notification drop down over the
        // screen (head-up) and wake the phone; a channel's importance can never
        // be raised after it exists, so this channel carries a new id.
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
        showBadge: true,
      );
      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(ch);
    }
    _localReady = true;
  }

  /// Draws a real notification in the status bar. Used for a message that
  /// arrives while the app is open (Firebase never draws those itself) and for
  /// a data-only message while the app is closed.
  static Future<void> showLocal({
    required String title,
    required String body,
    String payload = '',
  }) async {
    if (title.isEmpty && body.isEmpty) return;
    try {
      await _initLocal();
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDesc,
          importance: Importance.max,
          priority: Priority.max,
          visibility: NotificationVisibility.public,
          icon: '@drawable/ic_stat_masar',
          styleInformation: BigTextStyleInformation(''),
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
      );
      await _local.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title.isEmpty ? channelName : title,
        body.isEmpty ? null : body,
        details,
        payload: payload,
      );
    } catch (_) {
      // A refused permission or a missing plugin never breaks the app.
    }
  }

  /// The one topic every student is subscribed to, so the platform can send an
  /// announcement to all of them without knowing their tokens.
  static const String generalTopic = 'masar_all';

  static const String _askedKey = 'masar.push.asked';
  static const String _topicKey = 'masar.push.topic';

  /// Called as soon as the app is up. Never throws: a missing Firebase config
  /// or a refused permission must not break the app.
  static Future<void> init() async {
    try {
      // The configuration is in the code, not in google-services.json: that
      // file is not in the repository, so a CI build had no Firebase at all and
      // registered no device token (Ali, 1 Jan).
      await Firebase.initializeApp(
        options: Platform.isAndroid ? FirebaseConfig.android : null,
      );
      FirebaseMessaging.onBackgroundMessage(pushBackgroundHandler);
      final messaging = FirebaseMessaging.instance;

      // The phone's current answer first (no prompt), then the one prompt the
      // launch shows.
      await refreshPermission();
      await _askOnce(messaging);
      await _subscribeOnce(messaging);
      await _initLocal();

      if (Platform.isAndroid) {
        await FirebaseMessaging.instance
            .setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      _token = await messaging.getToken();
      await _register(_token);

      messaging.onTokenRefresh.listen(_register);

      // App open: show the message as a banner and refresh the bell list.
      FirebaseMessaging.onMessage.listen(_onForeground);

      // App opened by tapping a notification.
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m.data));
      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        // Let the first frame draw before navigating.
        await Future<void>.delayed(const Duration(milliseconds: 600));
        _open(initial.data);
      }

      _ready = true;
    } catch (_) {
      // No Firebase config on this build, or the device refused: the app keeps
      // working without push.
    }
  }

  static bool get ready => _ready;

  /// Whether the phone allows notifications. It starts **false**: until the
  /// app has actually read the phone's answer, notifications are not known to
  /// be allowed, so the «فعّل الإشعارات ليصلك كل جديد» card shows instead of
  /// hiding behind a wrong default (Ali, 1 Jan: he never saw the button).
  static bool permissionGranted = false;

  /// True once the phone's own answer has been read, so a screen can tell
  /// «مرفوضة» from «لسه مش معروفة».
  static bool permissionKnown = false;

  /// Reads the phone's current permission without showing any prompt. Safe to
  /// call any time; a failure leaves the answer unknown, never «allowed».
  static Future<void> refreshPermission() async {
    try {
      final s = await FirebaseMessaging.instance.getNotificationSettings();
      permissionGranted = s.authorizationStatus ==
              AuthorizationStatus.authorized ||
          s.authorizationStatus == AuthorizationStatus.provisional;
      permissionKnown = true;
    } catch (_) {
      permissionKnown = false;
    }
  }

  /// Opens this app's own page in the phone's settings, where notifications can
  /// be turned back on after the system stopped showing its dialog.
  static Future<bool> openSystemSettings() async {
    try {
      return await ph.openAppSettings();
    } catch (_) {
      return false;
    }
  }

  /// Asks the phone again. Returns true when notifications are allowed.
  ///
  /// Android only shows its permission dialog a limited number of times; after
  /// the student has refused it, asking again does nothing at all. So when the
  /// phone says «denied» and we have already asked, the app opens the system
  /// settings page instead (Ali, 1 Jan).
  static Future<bool> askPermission() async {
    try {
      final before = await FirebaseMessaging.instance.getNotificationSettings();
      if (before.authorizationStatus == AuthorizationStatus.denied) {
        // The student (or the phone) has already refused: the system dialog
        // will not appear again, so the button goes straight to this app's own
        // notification settings (Ali, 1 Jan).
        await openSystemSettings();
        await refreshPermission();
        return permissionGranted;
      }
    } catch (_) {}
    try {
      final s = await FirebaseMessaging.instance
          .requestPermission(alert: true, badge: true, sound: true);
      permissionGranted = s.authorizationStatus ==
              AuthorizationStatus.authorized ||
          s.authorizationStatus == AuthorizationStatus.provisional;
      permissionKnown = true;
      if (permissionGranted) await registerToken();
      return permissionGranted;
    } catch (_) {
      return false;
    }
  }

  static String? get token => _token;

  /// The phone's own permission prompt, right when the app opens (Ali, 1 Jan:
  /// «أول ما التطبيق يفتح يطلب الصلاحية»). No in-app dialog in front of it -
  /// the «تفعيل الإشعار الآن» button in the app is where the explanation lives.
  /// Once the student has answered, every later launch still asks the system
  /// quietly: an answer of «allowed» is what lets the token come through.
  static Future<void> _askOnce(FirebaseMessaging messaging) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final status = await messaging.requestPermission(
          alert: true, badge: true, sound: true);
      permissionGranted =
          status.authorizationStatus == AuthorizationStatus.authorized ||
              status.authorizationStatus == AuthorizationStatus.provisional;
      permissionKnown = true;
    } catch (_) {}
    await prefs.setBool(_askedKey, true);
  }

  /// Subscribes to the general topic once per install.
  static Future<void> _subscribeOnce(FirebaseMessaging messaging) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_topicKey) == true) return;
    try {
      await messaging.subscribeToTopic(generalTopic);
      await prefs.setBool(_topicKey, true);
    } catch (_) {}
  }

  /// Sends the device token again after a login, so the account and the device
  /// are linked even when the app started before the student signed in.
  static Future<void> registerToken() async {
    if (!_ready) return;
    final t = await FirebaseMessaging.instance.getToken();
    _token = t;
    await _register(t);
  }

  static Future<void> _register(String? token) async {
    final t = (token ?? '').trim();
    if (t.isEmpty) return;
    try {
      // The platform names the route; until it does, the documented default.
      final path = '${Api.settings['pushTokenPath'] ?? ''}'.trim();
      await Api.post(path.isEmpty ? '/api/me/push-token' : path, {
        'token': t,
        'fcmToken': t,
        'platform': Platform.isWindows
            ? 'windows'
            : Platform.isMacOS
                ? 'mac'
                : Platform.isIOS
                    ? 'ios'
                    : 'android',
        'deviceId': Api.deviceId,
      });
    } catch (_) {
      // The platform side of the token endpoint is not live yet; the token is
      // kept in memory and re-sent on the next launch.
    }
  }

  static void _onForeground(RemoteMessage m) {
    final title = m.notification?.title ??
        '${m.data['title'] ?? ''}';
    final body = m.notification?.body ??
        '${m.data['body'] ?? m.data['message'] ?? ''}';
    if (title.isEmpty && body.isEmpty) return;
    // The status bar first: Firebase does not draw a notification for a message
    // that arrives while the app is open, so the app draws it itself.
    showLocal(
        title: title,
        body: body,
        payload: '${m.data['link'] ?? ''}');
    final messenger = messengerKey.currentState;
    if (messenger == null) return;
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        backgroundColor: Theme2.navy,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title.isNotEmpty)
              Text(title,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800)),
            if (body.isNotEmpty)
              Text(body, style: const TextStyle(fontSize: 12.5)),
          ],
        ),
        action: SnackBarAction(
          label: tr('فتح'),
          textColor: Colors.white,
          onPressed: () => _open(m.data),
        ),
      ),
    );
  }

  /// Where a notification takes the student. The platform sends `link`
  /// (/user/certificates, /user/courses, …).
  static void _open(Map<String, dynamic> data) {
    openLink('${data['link'] ?? ''}');
  }

  /// The same routing for a notification opened from the bell list, so a push
  /// and the list item always land on the same screen.
  static void openLink(String raw) {
    final link = raw.toLowerCase();
    final nav = appNavKey.currentState;
    if (nav == null) return;
    Widget page = const NotificationsView();
    if (link.contains('certificate')) {
      page = const CertificatesView();
    } else if (link.contains('live')) {
      page = const LiveListView();
    } else if (link.contains('tool')) {
      page = const ToolsView();
    } else if (link.contains('store') || link.contains('library')) {
      // «كتبي» follows the platform's /store: الكتب والملازم plus the
      // student's own library (Ali, 30 Dec).
      page = const BooksView();
    } else if (link.contains('order')) {
      page = const OrdersView();
    } else if (link.contains('profile') || link.contains('account')) {
      goBottomTab(4);
      return;
    } else if (link.contains('course')) {
      goBottomTab(1);
      return;
    } else if (link.contains('exam')) {
      goBottomTab(2);
      return;
    }
    nav.push(MaterialPageRoute(builder: (_) => page));
  }
}
