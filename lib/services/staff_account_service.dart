import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/app_user.dart';
import 'auth_service.dart';

/// Creates driver/admin login accounts from the admin app WITHOUT signing the
/// admin out, by using a secondary Firebase app instance.
///
/// Security model:
///  * The new account gets a random password nobody knows; the staff member
///    receives a password-reset email to choose their own password.
///  * The Firestore `users/{uid}` profile (role) is written by the signed-in
///    admin, and the security rules decide whether that admin may grant that
///    role (admins -> drivers only; super admins -> drivers and admins).
///  * Deactivating a profile immediately removes all access (rules check
///    `active == true`), even though the Auth account still exists.
class StaffAccountService {
  StaffAccountService._();
  static final StaffAccountService instance = StaffAccountService._();

  static const _secondaryName = 'staff-provisioning';
  static final RegExp busIdPattern = RegExp(r'^[A-Z0-9_-]{2,24}$');

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  Future<FirebaseApp> _secondaryApp() async {
    for (final app in Firebase.apps) {
      if (app.name == _secondaryName) return app;
    }
    return Firebase.initializeApp(
      name: _secondaryName,
      options: Firebase.app().options,
    );
  }

  static String normaliseBusId(String raw) =>
      raw.trim().toUpperCase().replaceAll(' ', '-');

  static String _randomPassword() {
    const chars =
        'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#%^*';
    final r = Random.secure();
    return List.generate(24, (_) => chars[r.nextInt(chars.length)]).join();
  }

  Future<void> createStaff({
    required UserRole role,
    required String email,
    required String name,
    String phone = '',
    String driverId = '',
    String busId = '',
  }) async {
    final app = await _secondaryApp();
    final secondaryAuth = FirebaseAuth.instanceFor(app: app);
    String? uid;
    try {
      final cred = await secondaryAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: _randomPassword(),
      );
      uid = cred.user!.uid;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(e.code == 'email-already-in-use'
          ? 'An account with this email already exists.'
          : e.code == 'invalid-email'
              ? 'Enter a valid email address.'
              : 'Could not create the account (${e.code}).');
    } finally {
      await secondaryAuth.signOut();
    }

    final me = FirebaseAuth.instance.currentUser;
    await _db.collection('users').doc(uid).set({
      'role': roleToString(role),
      'active': true,
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'phone': phone.trim(),
      'driverId': driverId.trim(),
      'busId': normaliseBusId(busId),
      'createdBy': me?.uid,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await AuthService.instance.sendPasswordReset(email);
  }

  Future<void> updateStaff(
    String uid, {
    String? name,
    String? phone,
    String? driverId,
    String? busId,
    bool? active,
  }) {
    return _db.collection('users').doc(uid).update({
      if (name != null) 'name': name.trim(),
      if (phone != null) 'phone': phone.trim(),
      if (driverId != null) 'driverId': driverId.trim(),
      if (busId != null) 'busId': normaliseBusId(busId),
      'active': ?active,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Removes the profile (and therefore all access). The Auth account itself
  /// can be deleted in Firebase console > Authentication if needed.
  Future<void> deleteProfile(String uid) =>
      _db.collection('users').doc(uid).delete();
}
