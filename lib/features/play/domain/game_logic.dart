import 'dart:math';

import 'game_session.dart';

/// Where a game stands, from my point of view.
enum GamePhase {
  /// I still have rounds to answer.
  yourTurn,

  /// I'm done; my partner isn't.
  waitingForPartner,

  /// Both of us answered every round.
  finished,

  /// Someone ended it early.
  ended,

  /// Nobody finished it in time.
  expired,
}

GamePhase phaseFor(GameSession s, String uid, DateTime now) {
  final mine = s.doneBy(uid);
  final bothDone =
      s.progress.length >= 2 &&
      s.progress.values.every((n) => n >= s.roundCount);
  if (bothDone || s.finishedAt != null) return GamePhase.finished;
  if (s.status != GameStatus.open) return GamePhase.ended;
  final end = s.expiresAt;
  if (end != null && now.isAfter(end)) return GamePhase.expired;
  return mine < s.roundCount ? GamePhase.yourTurn : GamePhase.waitingForPartner;
}

/// Both people's picks for one round (null = not answered, or not readable yet).
class RoundPicks {
  const RoundPicks({
    required this.round,
    this.mine,
    this.theirs,
    this.mineText,
    this.theirsText,
  });

  final int round;
  final int? mine;
  final int? theirs;

  /// The written answers of a free-text game.
  final String? mineText;
  final String? theirsText;

  /// Both picks are in: this round can be shown.
  bool get revealed =>
      (mine != null && theirs != null) ||
      (mineText != null && theirsText != null);

  /// Same choice (never true for written answers: they aren't scored).
  bool get matched => mine != null && theirs != null && mine == theirs;
}

/// The score of a "pick the same" game.
class GameSummary {
  const GameSummary({
    required this.rounds,
    required this.revealed,
    required this.matches,
    required this.complete,
  });

  final List<RoundPicks> rounds;

  /// Rounds both of us have answered.
  final int revealed;
  final int matches;

  /// Every round is revealed.
  final bool complete;

  /// 0-100 over the rounds revealed so far (null until there is one).
  int? get percent => revealed == 0 ? null : (matches * 100 / revealed).round();
}

GameSummary summarize(List<RoundPicks> rounds) {
  final revealed = rounds.where((r) => r.revealed).length;
  return GameSummary(
    rounds: rounds,
    revealed: revealed,
    matches: rounds.where((r) => r.matched).length,
    complete: rounds.isNotEmpty && revealed == rounds.length,
  );
}

/// A headline for the final score.
String matchHeadline(int percent) => switch (percent) {
  >= 90 => 'Practically the same person',
  >= 70 => 'So in sync',
  >= 40 => 'Different, in a good way',
  _ => 'Opposites attract',
};

/// [count] prompt ids, preferring ones not in [recent], in random order. If the pool is too small, the
/// recent ones fill the rest.
List<String> pickPrompts(
  List<String> all,
  int count, {
  Set<String> recent = const {},
  Random? random,
}) {
  final rng = random ?? Random();
  final fresh = all.where((id) => !recent.contains(id)).toList()..shuffle(rng);
  final used = all.where(recent.contains).toList()..shuffle(rng);
  return [...fresh, ...used].take(count).toList();
}

/// Games my partner started that I haven't played, still open, newest first.
List<GameSession> openGameInvitesFor(
  String uid,
  Iterable<GameSession> sessions,
  DateTime now,
) => [
  for (final s in sessions)
    if (s.invitedBy != uid &&
        s.kind != GameKind.unknown &&
        s.partOf == null &&
        s.doneBy(uid) == 0 &&
        phaseFor(s, uid, now) == GamePhase.yourTurn)
      s,
];

/// Games in [after] that weren't in [before] (null on the first load, so old invites don't pop up).
List<GameSession> newGames(
  Iterable<GameSession>? before,
  Iterable<GameSession> after,
) {
  if (before == null) return const [];
  final known = {for (final s in before) s.id};
  return [
    for (final s in after)
      if (!known.contains(s.id)) s,
  ];
}

/// Couple Trivia: whether [round] is about me (I answer for myself, my partner guesses). The rounds
/// alternate, starting with whoever started the game, so both phones agree without storing anything.
bool roundIsAboutMe(GameSession session, int round, String myUid) =>
    round.isEven == (session.invitedBy == myUid);

/// How many of each other's answers we guessed right, over the rounds revealed so far.
class TriviaScore {
  const TriviaScore({
    required this.iKnew,
    required this.iGuessed,
    required this.theyKnew,
    required this.theyGuessed,
  });

  /// Right guesses by me, out of [iGuessed] revealed rounds about my partner.
  final int iKnew;
  final int iGuessed;

  /// Right guesses by my partner, out of [theyGuessed] revealed rounds about me.
  final int theyKnew;
  final int theyGuessed;

  int get total => iKnew + theyKnew;
  int get answered => iGuessed + theyGuessed;
}

/// Scores a Couple Trivia game for me, over the rounds both of us have answered.
TriviaScore triviaScore(
  GameSession session,
  List<RoundPicks> rounds,
  String myUid,
) {
  var iKnew = 0, iGuessed = 0, theyKnew = 0, theyGuessed = 0;
  for (final r in rounds) {
    if (!r.revealed) continue;
    if (roundIsAboutMe(session, r.round, myUid)) {
      theyGuessed++;
      if (r.matched) theyKnew++;
    } else {
      iGuessed++;
      if (r.matched) iKnew++;
    }
  }
  return TriviaScore(
    iKnew: iKnew,
    iGuessed: iGuessed,
    theyKnew: theyKnew,
    theyGuessed: theyGuessed,
  );
}

/// The games finished most recently, one entry per kind (newest first, at most [count]), for a "Play again"
/// row. Date nights and the games inside them aren't included.
List<GameKind> playAgainKinds(Iterable<GameSession> sessions, String uid, {int count = 3}) {
  final out = <GameKind>[];
  final finished = [
    for (final s in sessions)
      if (s.partOf == null &&
          s.kind != GameKind.unknown &&
          s.kind != GameKind.date &&
          phaseFor(s, uid, DateTime.now()) == GamePhase.finished)
        s,
  ];
  DateTime when(GameSession s) => s.createdAt ?? DateTime.fromMillisecondsSinceEpoch(8640000000000000);
  finished.sort((a, b) => when(b).compareTo(when(a)));
  for (final s in finished) {
    if (!out.contains(s.kind)) out.add(s.kind);
    if (out.length == count) break;
  }
  return out;
}
