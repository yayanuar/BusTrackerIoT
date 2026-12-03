import 'package:firebase_core/firebase_core.dart';

import 'firebase_options_dev.dart' as dev;
import 'firebase_options_prod.dart' as prod;

/// Selects which Firebase project the app talks to.
///
/// Firestore, Auth and Realtime Database MUST all come from the same project,
/// otherwise the Auth token is not accepted by the database rules.
///
///   flutter run                              -> prod (default)
///   flutter run --dart-define=APP_ENV=dev    -> dev
enum AppEnvironment { dev, prod }

class AppEnv {
  AppEnv._();

  static const String _raw =
      String.fromEnvironment('APP_ENV', defaultValue: 'prod');

  static AppEnvironment get current =>
      _raw == 'dev' ? AppEnvironment.dev : AppEnvironment.prod;

  static bool get isProd => current == AppEnvironment.prod;

  static FirebaseOptions get firebaseOptions => isProd
      ? prod.DefaultFirebaseOptions.currentPlatform
      : dev.DefaultFirebaseOptions.currentPlatform;

  /// Realtime Database URL used by the IoT GPS trackers.
  /// Confirm the dev URL in Firebase console > Realtime Database.
  /// Set to null to disable the IoT feed for that environment.
  static String? get realtimeDatabaseUrl => isProd
      ? 'https://smart-bus-prod-default-rtdb.asia-southeast1.firebasedatabase.app'
      : 'https://smart-bus-dev-default-rtdb.asia-southeast1.firebasedatabase.app';

  /// Used as the User-Agent for OpenStreetMap tile requests.
  /// Must match your real applicationId / bundle id.
  static const String packageName = 'com.example.bus_tracker';
}
