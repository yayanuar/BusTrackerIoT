import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'config/app_env.dart';
import 'core/settings/settings_controller.dart';
import 'core/theme/app_theme.dart';
import 'screens/role_selection_screen.dart';
import 'services/announcement_repository.dart';
import 'services/auth_service.dart';
import 'services/live_bus_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: AppEnv.firebaseOptions);

  // App Check: only genuine builds of this app can call Firestore/RTDB/Auth.
  // Debug builds print a debug token in the console -> add it in
  // Firebase console > App Check > Apps > Manage debug tokens.
  try {
    // firebase_app_check >= 0.5.0 API (providerAndroid / providerApple).
    await FirebaseAppCheck.instance.activate(
      providerAndroid:
          kDebugMode ? AndroidDebugProvider() : AndroidPlayIntegrityProvider(),
      providerApple:
          kDebugMode ? AppleDebugProvider() : AppleDeviceCheckProvider(),
    );
  } catch (e) {
    debugPrint('App Check not activated: $e');
  }

  await settingsController.load();

  // Students get an anonymous session so security rules can require auth.
  await AuthService.instance
      .ensureStudentSession()
      .timeout(const Duration(seconds: 6), onTimeout: () {});

  // When the signed-in user changes (anonymous <-> staff), restart the shared
  // listeners so they use the new credentials.
  String? lastUid = FirebaseAuth.instance.currentUser?.uid;
  FirebaseAuth.instance.authStateChanges().listen((user) {
    if (user != null && user.uid != lastUid) {
      lastUid = user.uid;
      LiveBusRepository.instance.retry();
      AnnouncementRepository.instance.retry();
    } else if (user == null) {
      lastUid = null;
    }
  });

  runApp(const SmartBusTrackerApp());
}

class SmartBusTrackerApp extends StatelessWidget {
  const SmartBusTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'UPM Smart Bus',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      themeMode: ThemeMode.light,
      home: const RoleSelectionScreen(),
    );
  }
}
