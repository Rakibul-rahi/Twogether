import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../domain/milestone.dart';

class TimelineRepository {
  TimelineRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String coupleId) => _db.collection(FirestorePaths.milestones(coupleId));

  /// Newest first. Entries without a readable date are skipped rather than breaking the list.
  Stream<List<Milestone>> watch(String coupleId) => _col(coupleId).orderBy('date', descending: true).snapshots().map((s) => [
        for (final d in s.docs)
          if (d.data()['date'] is Timestamp) Milestone.fromJson(d.dataWithId()),
      ]);

  Future<void> add(String coupleId, String uid, {required String title, required DateTime date, String? note, String? photoUrl}) =>
      _col(coupleId).add({
        'title': title.trim(),
        'date': Timestamp.fromDate(date),
        'note': _blankToNull(note),
        'photoUrl': photoUrl,
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });

  Future<void> update(String coupleId, String id, {required String title, required DateTime date, String? note, String? photoUrl}) =>
      _col(coupleId).doc(id).update({
        'title': title.trim(),
        'date': Timestamp.fromDate(date),
        'note': _blankToNull(note),
        'photoUrl': photoUrl,
      });

  Future<void> delete(String coupleId, String id) => _col(coupleId).doc(id).delete();

  static String? _blankToNull(String? s) => (s?.trim().isEmpty ?? true) ? null : s!.trim();
}
