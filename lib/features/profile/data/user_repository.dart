import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../domain/app_user.dart';

class UserRepository {
  UserRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) => _db.doc(FirestorePaths.user(uid));

  Stream<AppUser?> watchUser(String uid) => _doc(uid)
      .snapshots()
      .map((s) => s.exists ? AppUser.fromJson(s.dataWithId()) : null);

  /// Called on app open: keeps "their local time" and "last active" accurate for the partner.
  Future<void> updatePresence(String uid) => _doc(uid).set({
        'utcOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
        'lastActiveAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  Future<void> addFcmToken(String uid, String token) => _doc(uid).set({
        'fcmTokens': FieldValue.arrayUnion([token]),
      }, SetOptions(merge: true));

  Future<void> updateProfile(String uid, {String? displayName, int? sleepStart, int? sleepEnd}) =>
      _doc(uid).set({
        'displayName': ?displayName,
        'sleepStartMinutes': ?sleepStart,
        'sleepEndMinutes': ?sleepEnd,
      }, SetOptions(merge: true));
}
