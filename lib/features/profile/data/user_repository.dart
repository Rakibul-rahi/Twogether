import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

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

  /// Registers this device for push. One document per FCM token under the user's private
  /// `devices` collection, so sign-out removes exactly this device and the partner can't read it.
  Future<void> registerDevice(String uid, String token) =>
      _db.doc(FirestorePaths.device(uid, token)).set({
        'token': token,
        'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> removeDevice(String uid, String token) => _db.doc(FirestorePaths.device(uid, token)).delete();

  /// One-time cleanup of the old partner-readable `fcmTokens` array on the user document.
  /// TODO: remove once every install has run it (the rules no longer accept new tokens there).
  Future<void> removeLegacyTokens(String uid) async {
    try {
      await _doc(uid).update({'fcmTokens': FieldValue.delete()});
    } on FirebaseException {
      // No profile document yet, or already clean.
    }
  }

  /// Sets how the user feels (a `Mood.key`), or clears it with null. The partner sees it live.
  Future<void> setMood(String uid, String? moodKey) => _doc(uid).set({
        'mood': moodKey ?? FieldValue.delete(),
        'moodUpdatedAt': moodKey == null ? FieldValue.delete() : FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  Future<void> updateProfile(String uid, {String? displayName, int? sleepStart, int? sleepEnd}) =>
      _doc(uid).set({
        'displayName': ?displayName,
        'sleepStartMinutes': ?sleepStart,
        'sleepEndMinutes': ?sleepEnd,
      }, SetOptions(merge: true));
}
