import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Datos públicos del proyecto de Firebase «Runa Fire» (no son secretos: van dentro de cualquier app).
///
/// Se copian de los archivos que da Firebase al registrar cada app:
/// - Android (`google-services.json`): `mobilesdk_app_id` → [androidAppId], `current_key` → [androidApiKey].
/// - iOS (`GoogleService-Info.plist`): `GOOGLE_APP_ID` → [iosAppId], `API_KEY` → [iosApiKey].
/// - Ambos: `project_number`/`GCM_SENDER_ID` → [senderId], `project_id` → [projectId].
///
/// Mientras estén vacíos, la app funciona igual pero sin notificaciones push.
/// También se pueden pasar al compilar: `--dart-define=FIREBASE_PROJECT_ID=…` etc.
class RunaFirebaseConfig {
  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID', defaultValue: 'apixd-8370e');
  static const senderId = String.fromEnvironment('FIREBASE_SENDER_ID', defaultValue: '333749131965');
  static const androidAppId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID', defaultValue: '1:333749131965:android:548692721eac260af5f5d4');
  static const androidApiKey = String.fromEnvironment('FIREBASE_ANDROID_API_KEY', defaultValue: 'AIzaSyASGwdWcyxf3WZUzNhZ32YsptG796S0qXo');
  static const iosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID', defaultValue: '1:333749131965:ios:e6f1508c02798c08f5f5d4');
  static const iosApiKey = String.fromEnvironment('FIREBASE_IOS_API_KEY', defaultValue: 'AIzaSyBBJcJlZ22pgvJuafLCGFKVJOJqc33ssEo');
  static const iosBundleId = 'com.runafire.app';

  /// Opciones para el teléfono actual, o null si aún no se configuró Firebase para esa plataforma.
  static FirebaseOptions? get current {
    if (kIsWeb || projectId.isEmpty || senderId.isEmpty) return null;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        if (androidAppId.isEmpty || androidApiKey.isEmpty) return null;
        return const FirebaseOptions(apiKey: androidApiKey, appId: androidAppId, messagingSenderId: senderId, projectId: projectId);
      case TargetPlatform.iOS:
        if (iosAppId.isEmpty || iosApiKey.isEmpty) return null;
        return const FirebaseOptions(apiKey: iosApiKey, appId: iosAppId, messagingSenderId: senderId, projectId: projectId, iosBundleId: iosBundleId);
      default:
        return null;
    }
  }
}
