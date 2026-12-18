import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../domain/bucket_item.dart';
import '../domain/bucket_logic.dart';

/// The shared bucket list in Firestore. The rules check the shape, that photos are this couple's album
/// photos, and that ticking off is stamped with the time and by whoever did it.
class BucketRepository {
  BucketRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String coupleId) =>
      _db.collection(FirestorePaths.bucketItems(coupleId));

  /// Everything on the list, newest first. A bad document is skipped rather than breaking the list.
  Stream<List<BucketItem>> watch(String coupleId) =>
      _col(coupleId)
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((s) {
            final out = <BucketItem>[];
            for (final d in s.docs) {
              try {
                out.add(BucketItem.fromJson(d.dataWithId()));
              } catch (e) {
                debugPrint('Skipping bucket item ${d.id}: $e');
              }
            }
            return out;
          });

  Future<void> add(
    String coupleId,
    String uid, {
    required String title,
    required BucketCategory category,
    String? note,
    List<String> photoUrls = const [],
  }) => _col(coupleId).add({
    'title': cleanBucketTitle(title),
    'category': category.name,
    'note': _blankToNull(note),
    'done': false,
    'photoUrls': photoUrls,
    'createdBy': uid,
    'createdAt': FieldValue.serverTimestamp(),
  });

  Future<void> update(
    String coupleId,
    String id, {
    required String title,
    required BucketCategory category,
    String? note,
    List<String> photoUrls = const [],
  }) => _col(coupleId).doc(id).update({
    'title': cleanBucketTitle(title),
    'category': category.name,
    'note': _blankToNull(note),
    'photoUrls': photoUrls,
  });

  /// Ticks an item off (stamped with now and by [uid]) or puts it back on the to-do list.
  Future<void> setDone(
    String coupleId,
    String id,
    String uid, {
    required bool done,
  }) => _col(coupleId)
      .doc(id)
      .update(
        done
            ? {
                'done': true,
                'doneAt': FieldValue.serverTimestamp(),
                'doneBy': uid,
              }
            : {
                'done': false,
                'doneAt': FieldValue.delete(),
                'doneBy': FieldValue.delete(),
              },
      );

  Future<void> delete(String coupleId, String id) =>
      _col(coupleId).doc(id).delete();

  static String? _blankToNull(String? s) {
    final t = s?.trim() ?? '';
    return t.isEmpty ? null : (t.length > 500 ? t.substring(0, 500) : t);
  }
}
