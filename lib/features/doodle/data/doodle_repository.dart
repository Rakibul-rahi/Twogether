import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/backend/cloudinary_upload.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../domain/doodle.dart';

/// A doodle is one small image per sender, replaced by each new one (no history). The image
/// lives on Cloudinary inside the sender's own folder; the Firestore document points at it.
class DoodleRepository {
  DoodleRepository(this._db, this._backend);

  final FirebaseFirestore _db;
  final BackendClient _backend;

  DocumentReference<Map<String, dynamic>> _doc(
    String coupleId,
    String authorUid,
  ) => _db.doc(FirestorePaths.doodle(coupleId, authorUid));

  Stream<Doodle?> watch(String coupleId, String authorUid) => _doc(
    coupleId,
    authorUid,
  ).snapshots().map((s) => s.exists ? Doodle.fromJson(s.dataWithId()) : null);

  static String newId() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final r = Random.secure();
    return String.fromCharCodes(
      List.generate(20, (_) => chars.codeUnitAt(r.nextInt(chars.length))),
    );
  }

  /// Uploads [png], retires the previous doodle's image, then publishes the new one and pushes the partner.
  Future<void> send({
    required String coupleId,
    required String uid,
    required File png,
    String? caption,
  }) async {
    final id = newId();
    final signed = await _backend.post('/media/sign', {
      'coupleId': coupleId,
      'doodleId': id,
    });
    final url = await uploadSigned(signed, png);
    try {
      await _backend.post('/media/delete', {
        'coupleId': coupleId,
        'doodle': true,
      }); // the one being replaced
    } catch (_) {
      // Leftover media is cleaned up when the couple is purged; never block sending.
    }
    final clean = caption?.trim();
    await _doc(coupleId, uid).set({
      'authorId': uid,
      'mediaPath': FirestorePaths.doodleMedia(coupleId, uid, id),
      'mediaUrl': url,
      'caption': (clean == null || clean.isEmpty) ? null : clean,
      'createdAt': FieldValue.serverTimestamp(),
    });
    _backend.notify(coupleId, 'doodle', uid);
  }
}
