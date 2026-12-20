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
    // Side by side: each is a round trip. The app shows the name from our own profile document; the copy on the
    // auth account is a nicety, so failing to set it is no reason to fail the sign-up.
    final authName = user.updateDisplayName(name).catchError((_) {});
    final profile = _db.doc(FirestorePaths.user(user.uid)).set({
      'displayName': name,
      'utcOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
      'createdAt': FieldValue.serverTimestamp(),
      'lastActiveAt': FieldValue.serverTimestamp(),
    });
    // If the connection drops now the account exists and Firestore sends the profile later: don't wait forever.
    // Best effort too: the pairing screen can send the email again.
    final verification = user.sendEmailVerification().catchError((_) {});
    await Future.wait([authName, profile, verification]).timeout(const Duration(seconds: 15), onTimeout: () => const []);
  }

  Future<void> sendVerificationEmail() async => _auth.currentUser?.sendEmailVerification();

  /// Whether the email is confirmed, asking Firebase when this phone doesn't know yet. The rules and the Worker
  /// read it from the ID token, so true is only returned once the token says so as well.
  Future<bool> refreshEmailVerified() async {
    var user = _auth.currentUser;
    if (user == null) return false;
    if (!user.emailVerified) {
      await user.reload();
      user = _auth.currentUser; // reload replaces the user object
    }
    if (user == null || !user.emailVerified) return false;
    final token = await user.getIdTokenResult();
    if (token.claims?['email_verified'] != true) await user.getIdToken(true);
    return true;
  }

  /// An unknown email counts as sent: saying otherwise would tell anyone who has an account here.
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      if (e.code != 'user-not-found') rethrow;
    }
  }

  /// Removes this device's push token first, so a signed-out phone stops receiving
  /// the partner's notifications. Best effort: signing out never fails because of it.
  Future<void> signOut() async {
    final uid = _auth.currentUser?.uid;
    try {
      // ignore: deprecated_member_use
      final token = await _messaging.getToken();
      if (uid != null && token != null) {
        await _db.doc(FirestorePaths.device(uid, token)).delete();
      }
      // ignore: deprecated_member_use
      await _messaging.deleteToken();
    } catch (_) {
      // Offline or no token: carry on and sign out.
    }
    await _auth.signOut();
  }
}
