import 'package:firebase_core/firebase_core.dart';

// FlutterFire CLI can replace this file with the project's platform options.
class DefaultFirebaseOptions {
  static FirebaseOptions? get currentPlatform {
    const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
    const appId = String.fromEnvironment('FIREBASE_APP_ID');
    const senderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
    const storageBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

    if ([
      apiKey,
      appId,
      senderId,
      projectId,
      authDomain,
      storageBucket,
    ].every((value) => value.isEmpty)) {
      return null;
    }
    if ([apiKey, appId, senderId, projectId].any((value) => value.isEmpty)) {
      throw StateError('Firebase configuration is incomplete.');
    }
    return const FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: senderId,
      projectId: projectId,
      authDomain: authDomain == '' ? null : authDomain,
      storageBucket: storageBucket == '' ? null : storageBucket,
    );
  }
}
