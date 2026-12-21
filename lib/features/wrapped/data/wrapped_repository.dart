import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../../bucket/domain/bucket_item.dart';
import '../../moments/domain/moment.dart';
import '../../play/data/draw_words.dart';
import '../../play/domain/draw_level.dart';
import '../../play/domain/draw_logic.dart';
import '../../play/domain/draw_models.dart';
import '../../play/domain/game_session.dart';
import '../../quiz/domain/quiz_session.dart';
import '../../together/domain/daily_question.dart';
import '../domain/wrapped_logic.dart';

/// Reads what happened in a week, for Wrapped. Only range queries on a single field (so no new indexes),
/// each capped, and nothing is written. Counting is done by [buildWrapped].
class WrappedRepository {
  WrappedRepository(this._db);

  final FirebaseFirestore _db;

  /// Most of each thing read for one week.
  static const _cap = 300;

  Future<WrapSource> load(String coupleId, WrapWeek week) async {
    final from = Timestamp.fromDate(week.start);
    final to = Timestamp.fromDate(week.endExclusive);

    Query<Map<String, dynamic>> inWeek(String path, String field) => _db
        .collection(path)
        .where(field, isGreaterThanOrEqualTo: from)
        .where(field, isLessThan: to)
        .limit(_cap);

    final results = await Future.wait([
      // The daily questions of the last 60 days up to the end of the week: this week's and the run before it.
      // (An ascending range: Firestore has no descending scan by document id.)
      _db
          .collection(FirestorePaths.questions(coupleId))
          .where(
            FieldPath.documentId,
            isGreaterThanOrEqualTo: week.streakFromKey,
          )
          .where(FieldPath.documentId, isLessThanOrEqualTo: week.lastKey)
          .limit(wrapStreakLookback)
          .get(),
      inWeek(FirestorePaths.moments(coupleId), 'createdAt').get(),
      inWeek(FirestorePaths.gameSessions(coupleId), 'createdAt').get(),
      inWeek(FirestorePaths.quizSessions(coupleId), 'createdAt').get(),
      inWeek(FirestorePaths.milestones(coupleId), 'createdAt').get(),
      inWeek(FirestorePaths.bucketItems(coupleId), 'doneAt').get(),
    ]);

    List<T> parse<T>(
      QuerySnapshot<Map<String, dynamic>> s,
      T Function(Map<String, dynamic>) read,
    ) {
      final out = <T>[];
      for (final d in s.docs) {
        try {
          out.add(read(d.dataWithId()));
        } catch (e) {
          debugPrint('Wrapped skipped ${d.reference.path}: $e');
        }
      }
      return out;
    }

    final games = parse(results[2], GameSession.fromJson);
    return WrapSource(
      questions: parse(results[0], DailyQuestion.fromJson),
      moments: parse(results[1], Moment.fromJson),
      games: games,
      drawScores: await _drawScores(coupleId, games),
      quizzesRevealed: parse(
        results[3],
        QuizSession.fromJson,
      ).where((q) => q.revealed || q.answeredBy.length >= 2).length,
      milestonesAdded: results[4].docs.length,
      bucketDone: [
        for (final b in parse(results[5], BucketItem.fromJson))
          if (b.done) b,
      ],
    );
  }

  /// The team score of each finished Draw & Guess game, bonus words included (the rounds, and the word of
  /// each solved round: a few reads each, at most 5 games).
  Future<Map<String, int>> _drawScores(
    String coupleId,
    List<GameSession> games,
  ) async {
    final finished = [
      for (final g in games)
        if (g.kind == GameKind.draw && g.finishedAt != null) g,
    ].take(5);
    final out = <String, int>{};
    for (final g in finished) {
      try {
        final snap = await _db
            .collection(FirestorePaths.gameRounds(coupleId, g.id))
            .get();
        final rounds = [
          for (final d in snap.docs) DrawRound.fromJson(d.dataWithId()),
        ];
        final level = DrawLevel.fromPackId(g.packId);
        final bonusRounds = <int>{};
        if (level != DrawLevel.classic) {
          for (final r in rounds) {
            if (r.status != DrawRoundStatus.solved) continue;
            final word = await _db
                .doc(FirestorePaths.gameRoundWord(coupleId, g.id, r.number))
                .get();
            if (isDrawBonusWord(word.data()?['word'] as String?)) {
              bonusRounds.add(r.number);
            }
          }
        }
        out[g.id] = drawTeamScore(
          rounds,
          length: level.roundLength,
          bonusRounds: bonusRounds,
          bonus: drawBonusPoints,
        );
      } catch (e) {
        debugPrint('Wrapped skipped the score of ${g.id}: $e');
      }
    }
    return out;
  }
}
