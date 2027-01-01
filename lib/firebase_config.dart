import 'package:firebase_core/firebase_core.dart';

/// The Firebase app the push notifications belong to.
///
/// The build needs this configuration, and `android/app/google-services.json`
/// is deliberately not in the repository (the publish guard refuses it, and it
/// must not be published). A CI build therefore had no Firebase at all: the
/// app started, `Firebase.initializeApp()` threw, and no device token was ever
/// registered — which is why the platform had zero tokens for the account.
///
/// These are the same values that file carries. They are the app's public
/// client identifiers (they ship inside every copy of the app), not secrets:
/// the API key only identifies the Firebase project to Google's services.
class FirebaseConfig {
  static const String projectId = 'alielian-masar';
  static const String messagingSenderId = '825169543232';
  static const String storageBucket = 'alielian-masar.firebasestorage.app';
  static const String androidAppId =
      '1:825169543232:android:fa046f1c4cd000419d1fa5';
  static const String apiKey = 'AIzaSyDSb4LRHWIoygEnPKDqS0ILY25tahYL6AY';

  /// The options the Android build starts with.
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: apiKey,
    appId: androidAppId,
    messagingSenderId: messagingSenderId,
    projectId: projectId,
    storageBucket: storageBucket,
  );
}
