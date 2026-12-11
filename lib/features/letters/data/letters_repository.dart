import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../domain/letter.dart';

class LettersRepository {
  LettersRepository(this._db, this._backend);

  final FirebaseFirestore _db;
  final BackendClient _backend;

  CollectionReference<Map<String, dynamic>> _col(String coupleId) => _db.collection(FirestorePaths.letters(coupleId));

  Stream<List<Letter>> watchAll(String coupleId) => _col(coupleId)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map((d) => Letter.fromJson(d.dataWithId())).toList());

  Stream<Letter?> watchLetter(String coupleId, String id) =>
      _col(coupleId).doc(id).snapshots().map((s) => s.exists ? Letter.fromJson(s.dataWithId()) : null);

  Future<LetterContent?> readContent(String coupleId, String id) async {
    final snap = await _db.doc(FirestorePaths.letterContent(coupleId, id)).get();
    return snap.exists ? LetterContent.fromJson(snap.dataWithId()) : null;
  }

  /// Envelope + body are written atomically; rules check the body's author matches the envelope.
  Future<void> write({
    required String coupleId,
    required String authorId,
    required String recipientId,
    required String title,
    required String body,
    required UnlockType unlockType,
    DateTime? unlockAt,
  }) async {
    final letter = _col(coupleId).doc();
    final batch = _db.batch()
      ..set(letter, {
        'authorId': authorId,
        'recipientId': recipientId,
        'title': title,
        'unlockType': unlockType.name,
        'unlockAt': unlockAt == null ? null : Timestamp.fromDate(unlockAt),
        'status': LetterStatus.sealed.name,
        'createdAt': FieldValue.serverTimestamp(),
      })
      ..set(_db.doc(FirestorePaths.letterContent(coupleId, letter.id)), {
        'authorId': authorId,
        'body': body,
      });
    await batch.commit();
    _backend.notify(coupleId, 'letter', letter.id);
  }

  Future<void> open(String coupleId, String id) async {
    await _col(coupleId).doc(id).update({
      'status': LetterStatus.opened.name,
      'openedAt': FieldValue.serverTimestamp(),
    });
    _backend.notify(coupleId, 'letter_opened', id);
  }
}
