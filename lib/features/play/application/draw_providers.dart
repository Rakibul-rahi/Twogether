import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/draw_repository.dart';
import '../data/draw_words.dart';
import '../domain/draw_logic.dart';
import '../domain/draw_models.dart';
import '../domain/game_session.dart';
import 'game_providers.dart';

final drawRepositoryProvider = Provider<DrawRepository>(
  (ref) => DrawRepository(ref.watch(firestoreProvider)),
);

/// This phone's clock (a seam so tests can move time).
final drawNowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Picks the next word (a seam so tests get a known one).
final drawWordPickerProvider = Provider<String Function(Set<String> used)>((
  ref,
) {
  final rng = Random();
  return (used) {
    final fresh = drawWords.where((w) => !used.contains(w)).toList();
    final pool = fresh.isEmpty ? drawWords : fresh;
    return pool[rng.nextInt(pool.length)];
  };
});

/// Once a second, for the countdown.
final drawTickProvider = StreamProvider.autoDispose<DateTime>((ref) async* {
  final now = ref.watch(drawNowProvider);
  yield now();
  yield* Stream.periodic(const Duration(seconds: 1), (_) => now());
});

/// The rounds of a live game so far, in order.
final drawRoundsProvider = StreamProvider.family<List<DrawRound>, String>((
  ref,
  sessionId,
) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(const []);
  return ref.watch(drawRepositoryProvider).watchRounds(coupleId, sessionId);
});

typedef DrawRoundKey = ({String sessionId, int round});

/// The drawing of a round, live.
final drawStrokesProvider =
    StreamProvider.family<List<DrawStroke>, DrawRoundKey>((ref, key) {
      final coupleId = ref.watch(currentCoupleIdProvider);
      if (coupleId == null) return Stream.value(const []);
      return ref
          .watch(drawRepositoryProvider)
          .watchStrokes(coupleId, key.sessionId, key.round);
    });

final drawGuessesProvider =
    StreamProvider.family<List<DrawGuess>, DrawRoundKey>((ref, key) {
      final coupleId = ref.watch(currentCoupleIdProvider);
      if (coupleId == null) return Stream.value(const []);
      return ref
          .watch(drawRepositoryProvider)
          .watchGuesses(coupleId, key.sessionId, key.round);
    });

/// A round's word. Only subscribes when the rules allow it: I'm the drawer, or the round is over.
final drawWordProvider = StreamProvider.family<String?, DrawRoundKey>((
  ref,
  key,
) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final uid = ref.watch(currentUidProvider);
  final round = ref
      .watch(drawRoundsProvider(key.sessionId))
      .value
      ?.where((r) => r.number == key.round)
      .firstOrNull;
  if (coupleId == null || uid == null || round == null) {
    return Stream.value(null);
  }
  if (round.drawerId != uid && !round.isOver) return Stream.value(null);
  return ref
      .watch(drawRepositoryProvider)
      .watchWord(coupleId, key.sessionId, key.round);
});

/// Keeps a live game going while its screen is open: stamps "I'm here", and does what
/// [nextDrawAction] says is next (start my round, mark it solved, end it on time, finish the game).
/// Failures are only logged: the next second tries again, and the rules refuse what is no longer allowed.
final drawEngineProvider = Provider.autoDispose.family<void, String>((
  ref,
  sessionId,
) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final uid = ref.watch(currentUidProvider);
  if (coupleId == null || uid == null) return;
  final repo = ref.watch(drawRepositoryProvider);
  final now = ref.watch(drawNowProvider);
  final pickWord = ref.watch(drawWordPickerProvider);
  final used = <String>{};
  var busy = false;
  DateTime? backoffUntil;

  /// The round I start next, and when (on this phone's clock) I first saw that it was its turn.
  int? upNext;
  DateTime? upNextSince;

  Future<void> beat() async {
    try {
      await repo.stampPresence(
        coupleId: coupleId,
        sessionId: sessionId,
        uid: uid,
      );
    } catch (e) {
      debugPrint('Draw presence failed: $e');
    }
  }

  Future<void> step() async {
    if (busy) return;
    final t = now();
    if (backoffUntil != null && t.isBefore(backoffUntil!)) return;
    final session = ref.read(gameSessionProvider(sessionId)).value;
    final partner = ref.read(partnerIdProvider);
    final rounds = ref.read(drawRoundsProvider(sessionId)).value;
    if (session == null || partner == null || rounds == null) return;
    final running = rounds.isNotEmpty && !rounds.last.isOver
        ? rounds.last
        : null;
    final key = (sessionId: sessionId, round: running?.number ?? 0);
    final guesses = running == null
        ? const <DrawGuess>[]
        : (ref.read(drawGuessesProvider(key)).value ?? const []);
    final word = running == null ? null : ref.read(drawWordProvider(key)).value;
    final action = nextDrawAction(
      session: session,
      rounds: rounds,
      guesses: guesses,
      word: word,
      myUid: uid,
      now: t,
      partnerHere: !partnerAway(
        session.lastSeen(partner),
        session.lastSeen(uid) ?? t,
      ),
    );
    if (action == null) return;
    if (action is StartRound && action.round > 0) {
      // Leave the last round's result up for a moment first.
      if (upNext != action.round) {
        upNext = action.round;
        upNextSince = t;
      }
      if (t.difference(upNextSince!) < drawResultPause) return;
    }
    busy = true;
    try {
      switch (action) {
        case StartRound(:final round):
          final w = pickWord(used);
          used.add(w);
          await repo.startRound(
            coupleId: coupleId,
            sessionId: sessionId,
            round: round,
            uid: uid,
            word: w,
          );
        case MarkSolved(:final round):
          await repo.markSolved(
            coupleId: coupleId,
            sessionId: sessionId,
            round: round,
          );
        case EndRound(:final round):
          await repo.endRound(
            coupleId: coupleId,
            sessionId: sessionId,
            round: round,
          );
        case FinishGame():
          await repo.finish(coupleId: coupleId, sessionId: sessionId);
      }
    } catch (e) {
      // Often just the other phone got there first. Wait a moment before trying again.
      debugPrint('Draw step failed: $e');
      backoffUntil = now().add(const Duration(seconds: 2));
    } finally {
      busy = false;
    }
  }

  unawaited(beat());
  final presence = Timer.periodic(drawPresenceEvery, (_) => unawaited(beat()));
  final loop = Timer.periodic(
    const Duration(seconds: 1),
    (_) => unawaited(step()),
  );
  ref.onDispose(() {
    presence.cancel();
    loop.cancel();
  });
});

/// What the drawer's phone does with the pen: take strokes back or add them. Throws on failure (screens
/// wrap calls in `guarded`).
class DrawActions {
  DrawActions(this._ref);

  final Ref _ref;

  (String, String) _who() {
    final coupleId = _ref.read(currentCoupleIdProvider);
    final uid = _ref.read(currentUidProvider);
    if (coupleId == null || uid == null) throw StateError('Not paired');
    return (coupleId, uid);
  }

  Future<void> addStroke(
    String sessionId,
    int round,
    int n,
    ({int c, int w, List<int> pts}) stroke,
  ) {
    final (coupleId, _) = _who();
    return _ref
        .read(drawRepositoryProvider)
        .addStroke(
          coupleId: coupleId,
          sessionId: sessionId,
          round: round,
          n: n,
          stroke: stroke,
        );
  }

  Future<void> removeStrokes(String sessionId, int round, Iterable<int> ns) {
    final (coupleId, _) = _who();
    return _ref
        .read(drawRepositoryProvider)
        .removeStrokes(
          coupleId: coupleId,
          sessionId: sessionId,
          round: round,
          ns: ns,
        );
  }

  Future<void> guess(String sessionId, int round, String text) {
    final (coupleId, uid) = _who();
    return _ref
        .read(drawRepositoryProvider)
        .addGuess(
          coupleId: coupleId,
          sessionId: sessionId,
          round: round,
          uid: uid,
          text: text,
        );
  }

  /// The drawer gives up on a word.
  Future<void> giveUp(String sessionId, int round) {
    final (coupleId, _) = _who();
    return _ref
        .read(drawRepositoryProvider)
        .endRound(coupleId: coupleId, sessionId: sessionId, round: round);
  }
}

final drawActionsProvider = Provider<DrawActions>(DrawActions.new);

/// Whether my partner looks away right now, by the "I'm here" stamps (both read off the server's clock,
/// so a phone with the wrong time doesn't matter).
bool partnerSeemsAway(
  GameSession session,
  String myUid,
  String partnerUid,
  DateTime now,
) => partnerAway(session.lastSeen(partnerUid), session.lastSeen(myUid) ?? now);
