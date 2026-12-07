import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../domain/daily_question.dart';

class QuestionsRepository {
  QuestionsRepository(this._db);

  final FirebaseFirestore _db;

  Stream<DailyQuestion?> watchQuestion(String coupleId, String dateKey) => _db
      .doc(FirestorePaths.question(coupleId, dateKey))
      .snapshots()
      .map((s) => s.exists ? DailyQuestion.fromJson(s.dataWithId()) : null);

  /// Security rules only let you read your partner's answer once `revealed` is true.
  Stream<Answer?> watchAnswer(String coupleId, String dateKey, String uid) => _db
      .doc(FirestorePaths.answer(coupleId, dateKey, uid))
      .snapshots()
      .map((s) => s.exists ? Answer.fromJson(s.dataWithId()) : null);

  /// Creates the day's question doc if needed, then the answer. A Cloud Function
  /// flips `revealed` when both partners have answered.
  Future<void> submitAnswer({
    required String coupleId,
    required String dateKey,
    required String questionText,
    required String uid,
    required String text,
  }) =>
      _db.runTransaction((tx) async {
        final qRef = _db.doc(FirestorePaths.question(coupleId, dateKey));
        final q = await tx.get(qRef);
        if (!q.exists) {
          tx.set(qRef, {'text': questionText, 'revealed': false, 'createdAt': FieldValue.serverTimestamp()});
        }
        tx.set(_db.doc(FirestorePaths.answer(coupleId, dateKey, uid)), {
          'text': text,
          'createdAt': FieldValue.serverTimestamp(),
        });
      });
}
