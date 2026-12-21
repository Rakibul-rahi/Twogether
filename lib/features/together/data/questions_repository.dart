import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../domain/daily_question.dart';

class QuestionsRepository {
  QuestionsRepository(this._db, this._backend);

  final FirebaseFirestore _db;
  final BackendClient _backend;

  Stream<DailyQuestion?> watchQuestion(String coupleId, String dateKey) => _db
      .doc(FirestorePaths.question(coupleId, dateKey))
      .snapshots()
      .map((s) => s.exists ? DailyQuestion.fromJson(s.dataWithId()) : null);

  /// The daily questions from [fromKey] to [toKey] (inclusive, `yyyy-MM-dd`), at most [limit]: for the streak.
  /// A question that can't be read is skipped.
  Future<List<DailyQuestion>> between(
    String coupleId,
    String fromKey,
    String toKey, {
    required int limit,
  }) async {
    final s = await _db
        .collection(FirestorePaths.questions(coupleId))
        .where(FieldPath.documentId, isGreaterThanOrEqualTo: fromKey)
        .where(FieldPath.documentId, isLessThanOrEqualTo: toKey)
        .limit(limit)
        .get();
    final out = <DailyQuestion>[];
    for (final d in s.docs) {
      try {
        out.add(DailyQuestion.fromJson(d.dataWithId()));
      } catch (_) {
        // An old or broken question doesn't count.
      }
    }
    return out;
  }

  /// Security rules only let you read your partner's answer once you've answered too.
  Stream<Answer?> watchAnswer(String coupleId, String dateKey, String uid) =>
      _db
          .doc(FirestorePaths.answer(coupleId, dateKey, uid))
          .snapshots()
          .map((s) => s.exists ? Answer.fromJson(s.dataWithId()) : null);

  /// Saves the answer and records it on the day's question (creating it if needed). The second
  /// answer of the day flips `revealed`; the rules check the bookkeeping matches the answers.
  Future<void> submitAnswer({
    required String coupleId,
    required String dateKey,
    required String questionText,
    required String uid,
    required String text,
  }) async {
    await _db.runTransaction((tx) async {
      final qRef = _db.doc(FirestorePaths.question(coupleId, dateKey));
      final q = await tx.get(qRef);
      final answeredBy = List<String>.from(
        q.data()?['answeredBy'] as List? ?? const [],
      );
      if (answeredBy.contains(uid)) return;
      final next = [...answeredBy, uid];
      if (q.exists) {
        tx.update(qRef, {'answeredBy': next, 'revealed': next.length >= 2});
      } else {
        tx.set(qRef, {
          'text': questionText,
          'answeredBy': next,
          'revealed': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      tx.set(_db.doc(FirestorePaths.answer(coupleId, dateKey, uid)), {
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
    _backend.notify(coupleId, 'answer', dateKey);
  }
}
