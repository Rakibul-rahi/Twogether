import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/draw_repository.dart';
import '../data/draw_words.dart';
import '../domain/draw_level.dart';
import '../domain/draw_logic.dart';
import '../domain/draw_models.dart';
import '../domain/game_session.dart';
import 'game_providers.dart';

final drawRepositoryProvider = Provider<DrawRepository>(
  (ref) => DrawRepository(ref.watch(firestoreProvider)),
);

/// This phone's clock (a seam so tests can move time).
final drawNowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Picks the words offered for a round: two of the level's and one bonus word, avoiding [avoid] (a seam
/// so tests get known ones). Classic games have no bonus word.
final drawWordPickerProvider =
    Provider<DrawChoices Function(DrawLevel level, Set<String> avoid)>((ref) {
      final rng = Random();
      return (level, avoid) => pickDrawChoices(
        pool: ref.read(drawWordsProvider(level)),
        bonusPool: level == DrawLevel.classic ? const [] : drawBonusWords,
        avoid: avoid,
        rng: rng,
      );
    });

/// The level of a live game (Classic until the game has loaded).
final drawLevelProvider = Provider.family<DrawLevel, String>((ref, sessionId) {
  final packId = ref.watch(gameSessionProvider(sessionId)).value?.packId;
  return packId == null ? DrawLevel.classic : DrawLevel.fromPackId(packId);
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

/// The solved rounds whose word was a bonus word (only known once a round is over, so the same on both
/// phones).
final drawBonusRoundsProvider = Provider.family<Set<int>, String>((
  ref,
  sessionId,
) {
  final rounds = ref.watch(drawRoundsProvider(sessionId)).value ?? const [];
  return {
    for (final r in rounds)
      if (r.status == DrawRoundStatus.solved &&
          isDrawBonusWord(
            ref
                .watch(
                  drawWordProvider((sessionId: sessionId, round: r.number)),
                )
                .value,
          ))
        r.number,
  };
});

/// Our team score so far, bonus words included.
final drawScoreProvider = Provider.family<int, String>((ref, sessionId) {
  final rounds = ref.watch(drawRoundsProvider(sessionId)).value ?? const [];
  return drawTeamScore(
    rounds,
    length: ref.watch(drawLevelProvider(sessionId)).roundLength,
    bonusRounds: ref.watch(drawBonusRoundsProvider(sessionId)),
    bonus: drawBonusPoints,
  );
});

/// The words offered to me for a round I'm about to draw.
typedef DrawOffer = ({
  int round,
  List<String> words,
  String? bonus,
  bool rerolled,
  DateTime offeredAt,
});

/// The drawer's word choice: three words are offered (the engine asks for them when my round is next),
/// I can swap them for three new ones once, and choosing one starts the round. Words already played in
/// this game are not offered again while fresh ones are left.
class DrawChoiceController extends Notifier<DrawOffer?> {
  DrawChoiceController(this.sessionId);

  final String sessionId;

  /// Words chosen on this phone (the partner's are known once their round is over).
  final _chosen = <String>{};
  bool _starting = false;

  @override
  DrawOffer? build() => null;

  Set<String> _played() {
    final rounds = ref.read(drawRoundsProvider(sessionId)).value ?? const [];
    return {
      ..._chosen,
      for (final r in rounds)
        if (r.isOver)
          ?ref
              .read(drawWordProvider((sessionId: sessionId, round: r.number)))
              .value,
    };
  }

  DrawOffer _pick(int round, Set<String> avoid, {required bool rerolled}) {
    final c = ref.read(drawWordPickerProvider)(
      ref.read(drawLevelProvider(sessionId)),
      avoid,
    );
    return (
      round: round,
      words: c.words,
      bonus: c.bonus,
      rerolled: rerolled,
      offeredAt: ref.read(drawNowProvider)(),
    );
  }

  /// Offers words for [round] (once: asking again keeps the same ones).
  void offer(int round) {
    if (state?.round == round) return;
    state = _pick(round, _played(), rerolled: false);
  }

  /// Swaps the offered words for new ones, once per round. The clock to choose starts again.
  void reroll() {
    final o = state;
    if (o == null || o.rerolled) return;
    state = _pick(o.round, {
      ..._played(),
      ...o.words,
      ?o.bonus,
    }, rerolled: true);
  }

  /// Starts the offered round with [word]. Throws on failure (screens wrap calls in `guarded`).
  Future<void> choose(String word) async {
    final o = state;
    if (o == null || _starting) return;
    if (!o.words.contains(word) && o.bonus != word) {
      throw StateError('Not an offered word');
    }
    final coupleId = ref.read(currentCoupleIdProvider);
    final uid = ref.read(currentUidProvider);
    if (coupleId == null || uid == null) throw StateError('Not paired');
    _starting = true;
    try {
      await ref
          .read(drawRepositoryProvider)
          .startRound(
            coupleId: coupleId,
            sessionId: sessionId,
            round: o.round,
            uid: uid,
            word: word,
          );
      _chosen.add(word);
      if (state?.round == o.round) state = null;
    } finally {
      _starting = false;
    }
  }
}

final drawChoiceProvider = NotifierProvider.autoDispose
    .family<DrawChoiceController, DrawOffer?, String>(DrawChoiceController.new);

/// Keeps a live game going while its screen is open: stamps "I'm here", and does what
/// [nextDrawAction] says is next (offer me words for my round and take the first if I don't choose in
/// time, mark it solved, end it on time, finish the game).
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
  final choice = ref.watch(drawChoiceProvider(sessionId).notifier);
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
      length: ref.read(drawLevelProvider(sessionId)).roundLength,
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
          choice.offer(round);
          final offer = ref.read(drawChoiceProvider(sessionId));
          // Not chosen in time: the first word it is, so the game goes on.
          if (offer != null &&
              offer.round == round &&
              t.difference(offer.offeredAt) >= drawChooseTime) {
            await choice.choose(offer.words.firstOrNull ?? offer.bonus!);
          }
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
