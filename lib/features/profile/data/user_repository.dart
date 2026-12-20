import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/backend/cloudinary_upload.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../domain/app_user.dart';

class UserRepository {
  UserRepository(this._db, this._backend, {this._upload = uploadSigned});

  final FirebaseFirestore _db;
  final BackendClient _backend;
  final Future<String> Function(Map<String, dynamic> signed, File file) _upload;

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

  /// Uploads [file] and makes it the user's profile photo, then deletes the one it replaces.
  /// Every photo gets a new id, so both phones load the new one instead of a cached copy.
  Future<void> setPhoto(String uid, File file, {String? replacing}) async {
    final id = _db.collection('users').doc().id;
    final signed = await _backend.post('/media/sign', {'profilePhotoId': id});
    final url = await _upload(signed, file);
    try {
      await _doc(uid).set({'photoUrl': url}, SetOptions(merge: true));
    } catch (_) {
      await _deletePhotoFile(uid, url);
      rethrow;
    }
    await _deletePhotoFile(uid, replacing);
  }

  Future<void> removePhoto(String uid, String? current) async {
    await _doc(uid).set({'photoUrl': FieldValue.delete()}, SetOptions(merge: true));
    await _deletePhotoFile(uid, current);
  }

  /// Best effort: a leftover file never fails the change the person made.
  Future<void> _deletePhotoFile(String uid, String? url) async {
    final id = profilePhotoId(uid, url);
    if (id == null) return;
    try {
      await _backend.post('/media/delete', {'profilePhotoId': id});
    } catch (e) {
      debugPrint('Deleting an old profile photo failed: $e');
    }
  }

  /// The id of one of [uid]'s uploaded profile photos, from its delivery URL.
  @visibleForTesting
  static String? profilePhotoId(String uid, String? url) => url == null
      ? null
      : RegExp('/users/${RegExp.escape(uid)}/profile/([A-Za-z0-9]{1,40})(?:[.][A-Za-z0-9]+)?\$').firstMatch(url)?.group(1);

  Future<void> updateProfile(String uid, {String? displayName, int? sleepStart, int? sleepEnd}) =>
      _doc(uid).set({
        'displayName': ?displayName,
        'sleepStartMinutes': ?sleepStart,
        'sleepEndMinutes': ?sleepEnd,
      }, SetOptions(merge: true));
}
