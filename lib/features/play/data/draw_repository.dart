import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../domain/draw_models.dart';

/// Draw & Guess in Firestore: the rounds of a live game, the drawing as it is made, the guesses and the
/// secret word. The rules decide who may write what and when (see `rounds` in firestore.rules).
class DrawRepository {
  DrawRepository(this._db);

  final FirebaseFirestore _db;

  /// The rounds so far, in order. Bad documents are skipped.
  Stream<List<DrawRound>> watchRounds(String coupleId, String sessionId) => _db
      .collection(FirestorePaths.gameRounds(coupleId, sessionId))
      .snapshots()
      .map((s) {
        final out = <DrawRound>[];
        for (final d in s.docs) {
          try {
            out.add(DrawRound.fromJson(d.dataWithId()));
          } catch (_) {}
        }
        return out..sort((a, b) => a.number.compareTo(b.number));
      });

  /// The drawing of one round, stroke by stroke in the order they were made.
  Stream<List<DrawStroke>> watchStrokes(
    String coupleId,
    String sessionId,
    int round,
  ) => _db
      .collection(FirestorePaths.gameStrokes(coupleId, sessionId, round))
      .orderBy('n')
      .snapshots()
      .map((s) {
        final out = <DrawStroke>[];
        for (final d in s.docs) {
          try {
            out.add(DrawStroke.fromJson(d.dataWithId()));
          } catch (_) {}
        }
        return out;
      });

  Stream<List<DrawGuess>> watchGuesses(
    String coupleId,
    String sessionId,
    int round,
  ) => _db
      .collection(FirestorePaths.gameGuesses(coupleId, sessionId, round))
      .orderBy('createdAt')
      .snapshots()
      .map((s) {
        final out = <DrawGuess>[];
        for (final d in s.docs) {
          try {
            out.add(DrawGuess.fromJson(d.dataWithId()));
          } catch (_) {}
        }
        return out;
      });

  /// The round's secret word. Only readable by the drawer until the round is over (the rules refuse the
  /// guesser's read, so only subscribe when that is allowed).
  Stream<String?> watchWord(String coupleId, String sessionId, int round) => _db
      .doc(FirestorePaths.gameRoundWord(coupleId, sessionId, round))
      .snapshots()
      .map((s) => (s.data()?['word']) as String?);

  /// Starts [round] with its secret [word], in one write.
  Future<void> startRound({
    required String coupleId,
    required String sessionId,
    required int round,
    required String uid,
    required String word,
  }) {
    final batch = _db.batch();
    batch.set(_db.doc(FirestorePaths.gameRound(coupleId, sessionId, round)), {
      'drawerId': uid,
      'status': 'drawing',
      'startedAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      _db.doc(FirestorePaths.gameRoundWord(coupleId, sessionId, round)),
      {'word': word},
    );
    return batch.commit();
  }

  /// Saves one finished stroke as number [n] of the round.
  Future<void> addStroke({
    required String coupleId,
    required String sessionId,
    required int round,
    required int n,
    required ({int c, int w, List<int> pts}) stroke,
  }) => _db
      .doc('${FirestorePaths.gameStrokes(coupleId, sessionId, round)}/$n')
      .set({
        'n': n,
        'c': stroke.c,
        'w': stroke.w,
        'pts': stroke.pts,
        'createdAt': FieldValue.serverTimestamp(),
      });

  /// Takes strokes back (undo is one, clear is all of them).
  Future<void> removeStrokes({
    required String coupleId,
    required String sessionId,
    required int round,
    required Iterable<int> ns,
  }) {
    final batch = _db.batch();
    for (final n in ns) {
      batch.delete(
        _db.doc('${FirestorePaths.gameStrokes(coupleId, sessionId, round)}/$n'),
      );
    }
    return batch.commit();
  }

  Future<void> addGuess({
    required String coupleId,
    required String sessionId,
    required int round,
    required String uid,
    required String text,
  }) => _db
      .collection(FirestorePaths.gameGuesses(coupleId, sessionId, round))
      .doc()
      .set({
        'authorId': uid,
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
      });

  /// The drawer's phone saw the right guess.
  Future<void> markSolved({
    required String coupleId,
    required String sessionId,
    required int round,
  }) => _db.doc(FirestorePaths.gameRound(coupleId, sessionId, round)).update({
    'status': 'solved',
    'solvedAt': FieldValue.serverTimestamp(),
  });

  /// Time is up (or the drawer gives up).
  Future<void> endRound({
    required String coupleId,
    required String sessionId,
    required int round,
  }) => _db.doc(FirestorePaths.gameRound(coupleId, sessionId, round)).update({
    'status': 'timeout',
    'endedAt': FieldValue.serverTimestamp(),
  });

  /// The last round is over.
  Future<void> finish({required String coupleId, required String sessionId}) =>
      _db.doc(FirestorePaths.gameSession(coupleId, sessionId)).update({
        'finishedAt': FieldValue.serverTimestamp(),
      });

  /// "I'm in the game right now."
  Future<void> stampPresence({
    required String coupleId,
    required String sessionId,
    required String uid,
  }) => _db.doc(FirestorePaths.gameSession(coupleId, sessionId)).update({
    'presence.$uid': FieldValue.serverTimestamp(),
  });
}
