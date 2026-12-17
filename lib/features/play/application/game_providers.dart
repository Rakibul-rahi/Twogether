import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/utils/clock.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/game_repository.dart';
import '../data/wyr_prompts.dart';
import '../domain/game_logic.dart';
import '../domain/game_session.dart';
import '../domain/wyr_prompt.dart';

/// Rounds in one Would You Rather game.
const wyrRounds = 10;

final gameRepositoryProvider = Provider<GameRepository>(
  (ref) =>
      GameRepository(ref.watch(firestoreProvider), ref.watch(backendProvider)),
);

/// The prompts the app knows, by id (a seam so tests can use their own).
final wyrCatalogProvider = Provider<Map<String, WyrPrompt>>(
  (ref) => {for (final p in wyrPrompts) p.id: p},
);

/// All of the couple's games, newest first.
final gameSessionsProvider = StreamProvider<List<GameSession>>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(const []);
  return ref.watch(gameRepositoryProvider).watchSessions(coupleId);
});

/// One game, live (null if it was withdrawn).
final gameSessionProvider = StreamProvider.family<GameSession?, String>((
  ref,
  sessionId,
) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(null);
  return ref.watch(gameRepositoryProvider).watchSession(coupleId, sessionId);
});

/// Whose pick, in which round, of which game.
typedef PickKey = ({String sessionId, int round, bool mine});

/// One pick. Only subscribes to my partner's once I have answered that round (earlier the rules would
/// reject the read).
final gamePickProvider = StreamProvider.family<int?, PickKey>((ref, key) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final uid = ref.watch(currentUidProvider);
  final partner = ref.watch(partnerIdProvider);
  final owner = key.mine ? uid : partner;
  if (coupleId == null || uid == null || owner == null) {
    return Stream.value(null);
  }
  if (!key.mine) {
    // Only my own counter matters here, so the stream isn't rebuilt when the partner's moves.
    final myDone = ref.watch(
      gameSessionProvider(key.sessionId)
          .select((s) => s.value?.doneBy(uid) ?? 0),
    );
    if (myDone <= key.round) return Stream.value(null);
  }
  return ref
      .watch(gameRepositoryProvider)
      .watchPick(coupleId, key.sessionId, key.round, owner)
      .map((p) => p?.value);
});

/// Both sets of picks for a game, round by round. Loading until every subscribed pick has arrived.
final gameRoundsProvider =
    Provider.family<AsyncValue<List<RoundPicks>>, String>((ref, sessionId) {
      final session = ref.watch(gameSessionProvider(sessionId)).value;
      if (session == null) return const AsyncLoading();
      final rounds = <RoundPicks>[];
      for (var r = 0; r < session.roundCount; r++) {
        final mine = ref.watch(
          gamePickProvider((sessionId: sessionId, round: r, mine: true)),
        );
        final theirs = ref.watch(
          gamePickProvider((sessionId: sessionId, round: r, mine: false)),
        );
        if (mine.hasError) {
          return AsyncError(mine.error!, mine.stackTrace ?? StackTrace.empty);
        }
        if (theirs.hasError) {
          return AsyncError(
            theirs.error!,
            theirs.stackTrace ?? StackTrace.empty,
          );
        }
        if (mine.isLoading || theirs.isLoading) return const AsyncLoading();
        rounds.add(
          RoundPicks(round: r, mine: mine.value, theirs: theirs.value),
        );
      }
      return AsyncData(rounds);
    });

/// Game invites from my partner that I haven't started, for the in-app banner and the hub.
final incomingGameInvitesProvider = Provider<List<GameSession>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return const [];
  final now = ref.watch(clockProvider).value ?? DateTime.now();
  return openGameInvitesFor(
    uid,
    ref.watch(gameSessionsProvider).value ?? const [],
    now,
  );
});

/// The hub's sections.
class GameHub {
  const GameHub({
    required this.yourTurn,
    required this.waiting,
    required this.finished,
    required this.over,
  });

  final List<GameSession> yourTurn;
  final List<GameSession> waiting;
  final List<GameSession> finished;

  /// Ended early or expired.
  final List<GameSession> over;

  factory GameHub.from(String? uid, List<GameSession> all, DateTime now) {
    if (uid == null) {
      return const GameHub(yourTurn: [], waiting: [], finished: [], over: []);
    }
    final turn = <GameSession>[],
        waiting = <GameSession>[],
        finished = <GameSession>[],
        over = <GameSession>[];
    for (final s in all) {
      if (s.kind == GameKind.unknown) continue;
      switch (phaseFor(s, uid, now)) {
        case GamePhase.yourTurn:
          turn.add(s);
        case GamePhase.waitingForPartner:
          waiting.add(s);
        case GamePhase.finished:
          finished.add(s);
        case GamePhase.ended || GamePhase.expired:
          over.add(s);
      }
    }
    return GameHub(
      yourTurn: turn,
      waiting: waiting,
      finished: finished,
      over: over,
    );
  }

  bool get isEmpty =>
      yourTurn.isEmpty && waiting.isEmpty && finished.isEmpty && over.isEmpty;
}

final gameHubProvider = Provider<GameHub>((ref) {
  final now = ref.watch(clockProvider).value ?? DateTime.now();
  return GameHub.from(
    ref.watch(currentUidProvider),
    ref.watch(gameSessionsProvider).value ?? const [],
    now,
  );
});

/// Starts and manages games. Methods throw on failure (screens wrap calls in `guarded`).
class GameActions {
  GameActions(this._ref);

  final Ref _ref;

  (String, String) _who() {
    final coupleId = _ref.read(currentCoupleIdProvider);
    final uid = _ref.read(currentUidProvider);
    if (coupleId == null || uid == null) throw StateError('Not paired');
    return (coupleId, uid);
  }

  /// Starts Would You Rather: [wyrRounds] prompts, avoiding ones from the couple's recent games.
  Future<String> startWyr() {
    final (coupleId, uid) = _who();
    final recent = {
      for (final s
          in (_ref.read(gameSessionsProvider).value ?? const <GameSession>[])
              .take(5))
        if (s.kind == GameKind.wyr) ...s.promptIds,
    };
    final ids = pickPrompts(
      _ref.read(wyrCatalogProvider).keys.toList(),
      wyrRounds,
      recent: recent,
    );
    return _ref
        .read(gameRepositoryProvider)
        .createSession(
          coupleId: coupleId,
          uid: uid,
          kind: GameKind.wyr,
          packId: wyrPackId,
          promptIds: ids,
        );
  }

  Future<void> pick(GameSession session, int value) {
    final (coupleId, uid) = _who();
    final round = session.doneBy(uid);
    return _ref
        .read(gameRepositoryProvider)
        .submitPick(
          coupleId: coupleId,
          sessionId: session.id,
          uid: uid,
          round: round,
          value: value,
          finishing: round + 1 >= session.roundCount,
        );
  }

  Future<void> end(String sessionId) {
    final (coupleId, uid) = _who();
    return _ref
        .read(gameRepositoryProvider)
        .end(coupleId: coupleId, sessionId: sessionId, uid: uid);
  }

  Future<void> cancel(String sessionId) {
    final (coupleId, _) = _who();
    return _ref
        .read(gameRepositoryProvider)
        .cancel(coupleId: coupleId, sessionId: sessionId);
  }
}

final gameActionsProvider = Provider<GameActions>(GameActions.new);
