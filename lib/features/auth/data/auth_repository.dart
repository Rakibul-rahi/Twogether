import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../../../core/firebase/firestore_paths.dart';

class AuthRepository {
  AuthRepository(this._auth, this._db, this._messaging);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final FirebaseMessaging _messaging;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  Future<void> signIn({required String email, required String password}) =>
      _auth.signInWithEmailAndPassword(email: email, password: password);

  Future<void> signUp({required String name, required String email, required String password}) async {
    final cred = await _auth.createUserWithEmailAndPassword(email: email, password: password);
    final user = cred.user!;
    await user.updateDisplayName(name);
    await _db.doc(FirestorePaths.user(user.uid)).set({
      'displayName': name,
      'utcOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
      'createdAt': FieldValue.serverTimestamp(),
      'lastActiveAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> sendPasswordReset(String email) => _auth.sendPasswordResetEmail(email: email);

  /// Removes this device's push token first, so a signed-out phone stops receiving
  /// the partner's notifications. Best effort: signing out never fails because of it.
  Future<void> signOut() async {
    final uid = _auth.currentUser?.uid;
    try {
      // ignore: deprecated_member_use
      final token = await _messaging.getToken();
      if (uid != null && token != null) {
        await _db.doc(FirestorePaths.user(uid)).update({
          'fcmTokens': FieldValue.arrayRemove([token]),
        });
      }
      // ignore: deprecated_member_use
      await _messaging.deleteToken();
    } catch (_) {
      // Offline or no token: carry on and sign out.
    }
    await _auth.signOut();
  }
}
