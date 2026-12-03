import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';

class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// All authentication + role checks live here.
///
/// * Students: anonymous Firebase Auth session (lets security rules require
///   `request.auth != null`, which blocks unauthenticated scraping).
/// * Drivers / admins / super admins: email + password, and a Firestore
///   `users/{uid}` profile whose `role` and `active` fields are enforced by
///   BOTH this client check and the security rules (the rules are what
///   actually protect the data).
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;

  /// Make sure there is *some* signed-in user (anonymous for students).
  Future<void> ensureStudentSession() async {
    if (_auth.currentUser != null) return;
    try {
      await _auth.signInAnonymously();
    } catch (e) {
      // Offline or Anonymous provider disabled. Reads will fail with
      // permission-denied and the UI shows a friendly message.
      debugPrint('Anonymous sign-in failed: $e');
    }
  }

  DocumentReference<Map<String, dynamic>> profileRef(String uid) =>
      _db.collection('users').doc(uid);

  Future<AppUser?> fetchProfile(String uid) async {
    final snap = await profileRef(uid).get();
    final data = snap.data();
    if (!snap.exists || data == null) return null;
    return AppUser.fromMap(uid, data);
  }

  Stream<AppUser?> watchProfile(String uid) => profileRef(uid)
      .snapshots()
      .map((s) => s.data() == null ? null : AppUser.fromMap(uid, s.data()!));

  /// Returns the signed-in staff profile if it has one of [allowed] roles.
  Future<AppUser?> currentStaff(Set<UserRole> allowed) async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) return null;
    try {
      final profile = await fetchProfile(user.uid);
      if (profile != null && profile.active && allowed.contains(profile.role)) {
        return profile;
      }
    } catch (_) {}
    return null;
  }

  Future<AppUser> signInStaff({
    required String email,
    required String password,
    required Set<UserRole> allowed,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      if (user == null) throw const AuthFailure('Unable to sign in.');
      final profile = await fetchProfile(user.uid);
      if (profile == null || !profile.active || !allowed.contains(profile.role)) {
        await signOutStaff();
        throw const AuthFailure(
            'This account does not have access to this area.');
      }
      return profile;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(friendlyAuthError(e));
    } on FirebaseException catch (e) {
      await signOutStaff();
      throw AuthFailure(e.code == 'permission-denied'
          ? 'This account does not have access to this area.'
          : 'Could not verify your account. Check your connection.');
    }
  }

  /// Signs the staff member out and returns to an anonymous student session.
  Future<void> signOutStaff() async {
    await _auth.signOut();
    await ensureStudentSession();
  }

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  /// Generic messages: never reveal whether an email exists.
  static String friendlyAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a few minutes and try again.';
      case 'network-request-failed':
        return 'No internet connection.';
      default:
        return 'Incorrect email or password.';
    }
  }
}
