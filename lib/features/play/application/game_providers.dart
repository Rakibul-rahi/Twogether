import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/utils/clock.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/draw_words.dart';
import '../data/game_repository.dart';
import '../data/likely_prompts.dart';
import '../data/sentence_prompts.dart';
import '../data/trivia_prompts.dart';
import '../data/wyr_prompts.dart';
import '../domain/draw_level.dart';
import '../domain/draw_logic.dart';
import '../domain/game_logic.dart';
import '../domain/game_packs.dart';
import '../domain/game_session.dart';
import '../domain/game_round.dart';
import '../domain/likely_prompt.dart';
import '../domain/sentence_prompt.dart';
import '../domain/trivia_prompt.dart';
import '../domain/wyr_prompt.dart';

/// The level a Draw & Guess game starts at when none is chosen (date nights, games in a call).
const drawDefaultLevel = DrawLevel.medium;

/// Rounds in one game.
const gameRounds = 10;

final gameRepositoryProvider = Provider<GameRepository>(
  (ref) =>
      GameRepository(ref.watch(firestoreProvider), ref.watch(backendProvider)),
);

/// The prompt packs published in Firestore (nothing when signed out).
final gamePacksStreamProvider = StreamProvider<GamePacks>((ref) {
  if (ref.watch(currentUidProvider) == null) {
    return Stream.value(GamePacks.empty);
  }
  return ref.watch(gameRepositoryProvider).watchPacks().map(parseGamePacks);
});

/// The published packs; empty until they load, offline with nothing cached, or on error: the bundled
/// prompts always work.
final publishedPacksProvider = Provider<GamePacks>(
  (ref) => ref.watch(gamePacksStreamProvider).value ?? GamePacks.empty,
);

/// Whether the published packs have loaded (or failed to). Until then a game with a prompt this phone
/// doesn't know yet waits instead of saying it can't be shown.
final gamePacksSettledProvider = Provider<bool>((ref) {
  final packs = ref.watch(gamePacksStreamProvider);
  return packs.hasValue || packs.hasError;
});

/// The prompts the app knows, by id: bundled plus published (seams so tests can use their own).
final wyrCatalogProvider = Provider<Map<String, WyrPrompt>>(
  (ref) => mergePrompts(
    wyrPrompts,
    ref.watch(publishedPacksProvider).wyr,
    id: (p) => p.id,
    key: (p) => '${p.a}|${p.b}',
  ),
);

final likelyCatalogProvider = Provider<Map<String, LikelyPrompt>>(
  (ref) => mergePrompts(
    likelyPrompts,
    ref.watch(publishedPacksProvider).likely,
    id: (p) => p.id,
    key: (p) => p.text,
  ),
);

final triviaCatalogProvider = Provider<Map<String, TriviaPrompt>>(
  (ref) => mergePrompts(
    triviaPrompts,
    ref.watch(publishedPacksProvider).trivia,
    id: (p) => p.id,
    key: (p) => p.topic,
  ),
);

final sentenceCatalogProvider = Provider<Map<String, SentencePrompt>>(
  (ref) => mergePrompts(
    [...sentencePrompts, ...sentenceExtraPrompts],
    ref.watch(publishedPacksProvider).sentence,
    id: (p) => p.id,
    key: (p) => p.text,
  ),
);

/// The words a Draw & Guess game of [level] offers (bonus words aside): bundled plus published.
final drawWordsProvider = Provider.family<List<String>, DrawLevel>((
  ref,
  level,
) {
  final packs = ref.watch(publishedPacksProvider);
  return mergeDrawWords(
    drawWordsFor(level),
    packs.drawWords[level] ?? const [],
    packs.retiredWords,
  );
});

/// The rounds of [session] as the screens show them, or null when this version of the app can't show it
/// (a kind or prompt it doesn't know). For Who Is More Likely To, option 0 is whoever started the game and
/// option 1 the other person, so both phones read a pick the same way.
final gameContentProvider = Provider.family<List<GameRound>?, GameSession>((
  ref,
  session,
) {
  final uid = ref.watch(currentUidProvider);
  final partner = ref.watch(
    partnerProfileProvider.select((p) => p.value?.firstName),
  );
  switch (session.kind) {
    case GameKind.wyr:
      final catalog = ref.watch(wyrCatalogProvider);
      final rounds = <GameRound>[];
      for (final id in session.promptIds) {
        final p = catalog[id];
        if (p == null) return null;
        rounds.add(
          GameRound(question: 'Would you rather…', options: [p.a, p.b]),
        );
      }
      return rounds;
    case GameKind.likely:
      final catalog = ref.watch(likelyCatalogProvider);
      // Both people by name, and mine marked: two people with the same (or no) name stay apart, and the
      // choices read the same on both phones.
      final myName = ref.watch(
        currentUserProfileProvider.select((p) => p.value?.displayName.trim()),
      );
      final me = myName == null || myName.isEmpty
          ? 'You'
          : '${myName.split(' ').first} (you)';
      final them = partner ?? 'Your partner';
      final mine = session.invitedBy == uid;
      final inviter = mine ? me : them;
      final other = mine ? them : me;
      final rounds = <GameRound>[];
      for (final id in session.promptIds) {
        final p = catalog[id];
        if (p == null) return null;
        rounds.add(
          GameRound(
            question: 'Who is more likely to…',
            detail: p.text,
            options: [inviter, other],
            nameOptions: true,
          ),
        );
      }
      return rounds;
    case GameKind.sentence:
      final catalog = ref.watch(sentenceCatalogProvider);
      final rounds = <GameRound>[];
      for (final id in session.promptIds) {
        final p = catalog[id];
        if (p == null) return null;
        rounds.add(
          GameRound.text(question: 'Finish the sentence…', detail: p.text),
        );
      }
      return rounds;
    case GameKind.trivia:
      if (uid == null) return null;
      final catalog = ref.watch(triviaCatalogProvider);
      final name = partner ?? 'Your partner';
      final rounds = <GameRound>[];
      for (final (r, id) in session.promptIds.indexed) {
        final p = catalog[id];
        if (p == null) return null;
        // The subject answers about themselves; the other one guesses.
        final aboutMe = roundIsAboutMe(session, r, uid);
        final question = aboutMe
            ? "What's your ${p.topic}?"
            : "What's $name's ${p.topic}?";
        rounds.add(
          GameRound(
            question: question,
            options: p.options,
            headline: question,
            myLabel: aboutMe ? 'Your answer' : 'Your guess',
            theirLabel: aboutMe ? "$name's guess" : "$name's answer",
            matchedText: aboutMe ? '$name knew it!' : 'You knew it!',
            missedText: aboutMe ? "$name didn't guess it" : 'Not quite',
          ),
        );
      }
      return rounds;
    case GameKind.draw || GameKind.date || GameKind.unknown:
      // Draw & Guess has its own screens and no fixed prompts.
      return null;
  }
});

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

/// How long the server must be out of reach before a game says so (opening a game reads the cache first).
const gameOfflineAfter = Duration(seconds: 3);

/// Whether I'm offline, as seen by an open game. Back online shows at once.
final gameOfflineProvider = StreamProvider.autoDispose.family<bool, String>((
  ref,
  sessionId,
) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(false);
  final out = StreamController<bool>();
  Timer? wait;
  final sub = ref
      .watch(gameRepositoryProvider)
      .watchFromCache(coupleId, sessionId)
      .listen((fromCache) {
        wait?.cancel();
        if (fromCache) {
          wait = Timer(gameOfflineAfter, () => out.add(true));
        } else {
          out.add(false);
        }
      }, onError: (_) {}); // the game's own stream reports errors
  ref.onDispose(() {
    wait?.cancel();
    sub.cancel();
    out.close();
  });
  return out.stream;
});

/// Whose pick, in which round, of which game.
typedef PickKey = ({String sessionId, int round, bool mine});

/// One pick. Only subscribes to my partner's once I have answered that round (earlier the rules would
/// reject the read).
final gamePickProvider = StreamProvider.family<GamePick?, PickKey>((ref, key) {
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
      .watchPick(coupleId, key.sessionId, key.round, owner);
});

/// Both sets of picks for a game, round by round. Loading until every subscribed pick has arrived.
final gameRoundsProvider =
    Provider.family<AsyncValue<List<RoundPicks>>, String>((ref, sessionId) {
      final session = ref.watch(gameSessionProvider(sessionId)).value;
      if (session == null) return const AsyncLoading();
      // Subscribe to every pick first, so they load side by side and not one after the other.
      final picks = [
        for (var r = 0; r < session.roundCount; r++)
          (
            ref.watch(
              gamePickProvider((sessionId: sessionId, round: r, mine: true)),
            ),
            ref.watch(
              gamePickProvider((sessionId: sessionId, round: r, mine: false)),
            ),
          ),
      ];
      final rounds = <RoundPicks>[];
      for (final (r, (mine, theirs)) in picks.indexed) {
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
          RoundPicks(
            round: r,
            mine: mine.value?.value,
            theirs: theirs.value?.value,
            mineText: mine.value?.text,
            theirsText: theirs.value?.text,
          ),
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
      // Games played inside a date night are shown on the date, not here.
      if (s.kind == GameKind.unknown || s.partOf != null) continue;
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

  /// Starts a game of [kind]: [gameRounds] prompts, avoiding ones from the couple's recent games of it.
  /// Draw & Guess has no prompts (the words are secret): its [drawLevel] is stored as the pack id.
  Future<String> start(
    GameKind kind, {
    DrawLevel drawLevel = drawDefaultLevel,
  }) {
    final (coupleId, uid) = _who();
    final recent = {
      for (final s
          in (_ref.read(gameSessionsProvider).value ?? const <GameSession>[])
              .take(8))
        if (s.kind == kind) ...s.promptIds,
    };
    final (packId, catalogIds) = switch (kind) {
      GameKind.wyr => (wyrPackId, _ref.read(wyrCatalogProvider).keys),
      GameKind.likely => (likelyPackId, _ref.read(likelyCatalogProvider).keys),
      GameKind.sentence => (
        sentencePackId,
        // the date-night closers are never picked at random
        _ref
            .read(sentenceCatalogProvider)
            .keys
            .where((id) => !sentenceExtraPrompts.any((p) => p.id == id)),
      ),
      GameKind.trivia => (triviaPackId, _ref.read(triviaCatalogProvider).keys),
      GameKind.draw => (drawLevel.packId, const <String>[]),
      GameKind.date => throw StateError('A date night starts from its theme'),
      GameKind.unknown => throw StateError('Unknown game'),
    };
    final allIds = pickableIds(
      catalogIds,
      _ref.read(publishedPacksProvider).retired,
      atLeast: gameRounds,
    );
    return _ref
        .read(gameRepositoryProvider)
        .createSession(
          coupleId: coupleId,
          uid: uid,
          kind: kind,
          packId: packId,
          promptIds: kind == GameKind.draw
              ? const []
              : pickPrompts(allIds, gameRounds, recent: recent),
          roundCount: kind == GameKind.draw ? drawRounds : null,
        );
  }

  /// Saves my answer for the round I'm on: [value] for a choice game, [text] for a free-text game.
  Future<void> pick(GameSession session, {int? value, String? text}) {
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
          text: text,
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
