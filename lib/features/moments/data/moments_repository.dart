import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../../../core/utils/dates.dart';
import '../domain/moment.dart';

class MomentsRepository {
  MomentsRepository(this._db, this._storage);

  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  CollectionReference<Map<String, dynamic>> _col(String coupleId) => _db.collection(FirestorePaths.moments(coupleId));

  /// Moments from both partners for the given local day.
  Stream<List<Moment>> watchDay(String coupleId, String dateKey) => _col(coupleId)
      .where('localDateKey', isEqualTo: dateKey)
      .snapshots()
      .map((s) => s.docs.map((d) => Moment.fromJson(d.dataWithId())).toList()
        ..sort((a, b) => a.localMinutes.compareTo(b.localMinutes)));

  Stream<Moment?> watchLatestBy(String coupleId, String authorId) => _col(coupleId)
      .where('authorId', isEqualTo: authorId)
      .orderBy('createdAt', descending: true)
      .limit(1)
      .snapshots()
      .map((s) => s.docs.isEmpty ? null : Moment.fromJson(s.docs.first.dataWithId()));

  Future<void> create({
    required String coupleId,
    required String authorId,
    required File file,
    required MomentType type,
    String? caption,
  }) async {
    final doc = _col(coupleId).doc();
    final ext = type == MomentType.video ? 'mp4' : 'jpg';
    final path = FirestorePaths.momentMedia(coupleId, doc.id, ext);
    final ref = _storage.ref(path);
    await ref.putFile(
      file,
      SettableMetadata(
        contentType: type == MomentType.video ? 'video/mp4' : 'image/jpeg',
        customMetadata: {'authorId': authorId},
      ),
    );
    final now = DateTime.now();
    await doc.set({
      'authorId': authorId,
      'type': type.name,
      'storagePath': path,
      'mediaUrl': await ref.getDownloadURL(),
      'caption': (caption?.trim().isEmpty ?? true) ? null : caption!.trim(),
      'localDateKey': localDateKey(now),
      'localMinutes': minutesSinceMidnight(now),
      'reactions': <String, String>{},
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Pass null to remove your reaction.
  Future<void> react(String coupleId, String momentId, String uid, String? emoji) =>
      _col(coupleId).doc(momentId).update({'reactions.$uid': emoji ?? FieldValue.delete()});

  Future<void> delete(String coupleId, Moment moment) async {
    await _col(coupleId).doc(moment.id).delete();
    // Best effort: the couple purge job also cleans Storage when a couple is deleted.
    await _storage.ref(moment.storagePath).delete().catchError((_) {});
  }
}
