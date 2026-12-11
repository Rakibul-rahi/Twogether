import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../domain/couple.dart';

class CoupleRepository {
  CoupleRepository(this._db, this._backend);

  final FirebaseFirestore _db;
  final BackendClient _backend;

  Stream<Couple?> watchCouple(String coupleId) => _db
      .doc(FirestorePaths.couple(coupleId))
      .snapshots()
      .map((s) => s.exists ? Couple.fromJson(s.dataWithId()) : null);

  Future<void> setNextVisit(String coupleId, DateTime? at) => _db.doc(FirestorePaths.couple(coupleId)).update({
        'nextVisitAt': at == null ? null : Timestamp.fromDate(at),
      });

  Future<void> setRelationshipStart(String coupleId, DateTime date) =>
      _db.doc(FirestorePaths.couple(coupleId)).update({'relationshipStart': Timestamp.fromDate(date)});

  /// "Thinking of you": the Worker turns this into a push + haptic buzz on the partner's phone.
  Future<void> sendTap(String coupleId, String fromUid) async {
    final tap = await _db.collection(FirestorePaths.taps(coupleId)).add({
      'fromUid': fromUid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    _backend.notify(coupleId, 'tap', tap.id);
  }
}
