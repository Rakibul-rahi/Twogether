import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../domain/quiz.dart';
import '../domain/quiz_session.dart';

/// Quiz sessions and answers in Firestore. The rules hide a partner's answers until you have answered
/// too and check the answered/revealed bookkeeping, as for the daily question.
class QuizRepository {
  QuizRepository(this._db, this._backend);

  final FirebaseFirestore _db;
  final BackendClient _backend;

  /// Quizzes published in Firestore. Bad documents are skipped, and an error (offline, no access)
  /// yields nothing: the bundled quizzes always work.
  Stream<List<QuizDefinition>> watchPublished() => _db
      .collection(FirestorePaths.quizzes)
      .snapshots()
      .map((snap) {
        final out = <QuizDefinition>[];
        for (final d in snap.docs) {
          try {
            out.add(QuizDefinition.fromJson(d.dataWithId()));
          } catch (e) {
            debugPrint('Skipping published quiz ${d.id}: $e');
          }
        }
        return out;
      })
      .handleError(
        (Object e) => debugPrint('Published quizzes unavailable: $e'),
      );

  /// Newest first; the app shows the latest 30.
  Stream<List<QuizSession>> watchSessions(String coupleId) => _db
      .collection(FirestorePaths.quizSessions(coupleId))
      .orderBy('createdAt', descending: true)
      .limit(30)
      .snapshots()
      .map(
        (s) => s.docs.map((d) => QuizSession.fromJson(d.dataWithId())).toList(),
      );

  Stream<QuizSession?> watchSession(String coupleId, String sessionId) => _db
      .doc(FirestorePaths.quizSession(coupleId, sessionId))
      .snapshots()
      .map((s) => s.exists ? QuizSession.fromJson(s.dataWithId()) : null);

  /// Your partner's answers can only be read once you have answered (the rules enforce it).
  Stream<QuizAnswers?> watchAnswers(
    String coupleId,
    String sessionId,
    String uid,
  ) => _db
      .doc(FirestorePaths.quizAnswers(coupleId, sessionId, uid))
      .snapshots()
      .map((s) => s.exists ? QuizAnswers.fromJson(s.dataWithId()) : null);

  /// Invites the partner to [quiz]. Returns the new session id. The push is best effort.
  Future<String> createSession({
    required String coupleId,
    required String uid,
    required QuizDefinition quiz,
  }) async {
    final ref = _db.collection(FirestorePaths.quizSessions(coupleId)).doc();
    await ref.set({
      'quizId': quiz.id,
      'quizTitle': quiz.title,
      'questionCount': quiz.questions.length,
      'invitedBy': uid,
      'answeredBy': <String>[],
      'revealed': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
    _backend.notify(coupleId, 'quiz', ref.id);
    return ref.id;
  }

  /// Saves my answers and records them on the session; the second person's answers flip `revealed`.
  /// [choices] has one entry per question (option position, or text; blank text is allowed).
  Future<void> submitAnswers({
    required String coupleId,
    required String sessionId,
    required String uid,
    required Map<String, Object> choices,
  }) async {
    await _db.runTransaction((tx) async {
      final ref = _db.doc(FirestorePaths.quizSession(coupleId, sessionId));
      final snap = await tx.get(ref);
      if (!snap.exists) throw StateError('Quiz session not found');
      final answeredBy = List<String>.from(
        snap.data()?['answeredBy'] as List? ?? const [],
      );
      if (answeredBy.contains(uid)) return;
      final next = [...answeredBy, uid];
      tx.update(ref, {'answeredBy': next, 'revealed': next.length >= 2});
      tx.set(_db.doc(FirestorePaths.quizAnswers(coupleId, sessionId, uid)), {
        'choices': choices,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
    _backend.notify(coupleId, 'quiz_answered', sessionId);
  }

  /// A gentle nudge to the partner (at most once a day; the rules enforce it).
  Future<void> remind({
    required String coupleId,
    required String sessionId,
  }) async {
    await _db.doc(FirestorePaths.quizSession(coupleId, sessionId)).update({
      'remindedAt': FieldValue.serverTimestamp(),
    });
    _backend.notify(coupleId, 'quiz_remind', sessionId);
  }

  /// Withdraws an invite that nobody has answered yet.
  Future<void> cancel({required String coupleId, required String sessionId}) =>
      _db.doc(FirestorePaths.quizSession(coupleId, sessionId)).delete();
}
