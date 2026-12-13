import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../../love/domain/tap_watcher.dart';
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

  /// Ids of new "thinking of you" taps from [partnerUid], as they arrive while this is listened to.
  /// (Newest-few query on one field: no composite index needed.)
  Stream<String> watchIncomingTaps(String coupleId, String partnerUid) async* {
    final watcher = TapWatcher(partnerUid: partnerUid);
    final snapshots = _db.collection(FirestorePaths.taps(coupleId)).orderBy('createdAt', descending: true).limit(5).snapshots();
    await for (final snap in snapshots) {
      final id = watcher.consume([
        for (final d in snap.docs)
          TapRecord(d.id, d.data()['fromUid'] as String? ?? '', (d.data()['createdAt'] as Timestamp?)?.toDate()),
      ]);
      if (id != null) yield id;
    }
  }
}
