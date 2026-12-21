import 'dart:math' show Random;
import 'dart:ui' show Offset;

import '../../doodle/domain/doodle_canvas.dart';
import 'draw_level.dart';
import 'draw_models.dart';
import 'game_session.dart';

/// Rounds in one Draw & Guess game: each of us draws half of them.
const drawRounds = 6;

/// The longest round (Hard and Classic; each level has its own length, see [DrawLevel.roundLength]). The
/// rules allow 5 more seconds for phones whose clocks disagree.
const drawRoundLength = Duration(seconds: 75);

/// How long the drawer has to pick one of the three words before the first one is taken for them.
const drawChooseTime = Duration(seconds: 20);

/// A game on screen stamps "I'm here" this often, and my partner counts as away after [drawAwayAfter]
/// without a stamp (three missed ones).
const drawPresenceEvery = Duration(seconds: 15);
const drawAwayAfter = Duration(seconds: 45);

/// How long a round's result (the word, the points) stays up before the next round starts.
const drawResultPause = Duration(seconds: 4);

/// Most strokes in a round, and most points kept in one stroke (the rules enforce both).
const drawMaxStrokes = 200;
const drawMaxPoints = 400;

/// Whether I draw [round]: even rounds are drawn by whoever started the game, odd ones by the other.
bool iDrawRound(GameSession session, int round, String myUid) =>
    round.isEven == (session.invitedBy == myUid);

/// Time left in a round of [length] that began at [startedAt] (never negative, never above [length]).
Duration drawRemaining(
  DateTime startedAt,
  DateTime now, {
  Duration length = drawRoundLength,
}) {
  final left = length - now.difference(startedAt);
  if (left.isNegative) return Duration.zero;
  return left > length ? length : left;
}

/// Points for a solved round, the same for both of us: 10 for a quick one, down to 2 at the end. The
/// quicker the guess the more it earns, at the same pace on every level (one point less every 8 seconds
/// of a 75-second round, so faster on shorter rounds).
int drawPoints(
  DateTime startedAt,
  DateTime solvedAt, {
  Duration length = drawRoundLength,
}) {
  final ms = solvedAt.difference(startedAt).inMilliseconds;
  final scaled =
      (ms < 0 ? 0 : ms) * drawRoundLength.inSeconds ~/ length.inMilliseconds;
  return (10 - scaled ~/ 8).clamp(2, 10);
}

/// What a round earned together: [drawPoints] if it was solved, plus [bonusPoints] for a bonus word.
int drawRoundPoints(
  DrawRound r, {
  Duration length = drawRoundLength,
  int bonusPoints = 0,
}) =>
    r.status == DrawRoundStatus.solved &&
        r.startedAt != null &&
        r.solvedAt != null
    ? drawPoints(r.startedAt!, r.solvedAt!, length: length) + bonusPoints
    : 0;

/// Whether the drawer gave up on the word before the time was up (both stamps are the server's).
bool drawSkipped(DrawRound r, {Duration length = drawRoundLength}) =>
    r.status == DrawRoundStatus.timeout &&
    r.startedAt != null &&
    r.endedAt != null &&
    r.endedAt!.difference(r.startedAt!) < length;

/// Our shared score: the points of every solved round, plus [bonus] more for each round in [bonusRounds]
/// (solved rounds whose word was a bonus word).
int drawTeamScore(
  Iterable<DrawRound> rounds, {
  Duration length = drawRoundLength,
  Set<int> bonusRounds = const {},
  int bonus = 0,
}) => rounds.fold(
  0,
  (sum, r) =>
      sum +
      drawRoundPoints(
        r,
        length: length,
        bonusPoints: bonusRounds.contains(r.number) ? bonus : 0,
      ),
);

/// The words offered to the drawer for one round: some of the level's, and maybe one bonus word.
typedef DrawChoices = ({List<String> words, String? bonus});

/// Picks [count] words from [pool] and one from [bonusPool] (if it has any), none of them in [avoid]
/// (words already played or offered). When too few fresh words are left, played ones come back.
DrawChoices pickDrawChoices({
  required List<String> pool,
  required List<String> bonusPool,
  required Set<String> avoid,
  required Random rng,
  int count = 2,
}) {
  List<String> take(List<String> from, int n) {
    final fresh = from.where((w) => !avoid.contains(w)).toList()..shuffle(rng);
    if (fresh.length < n) {
      final rest = from.where((w) => !fresh.contains(w)).toList()..shuffle(rng);
      fresh.addAll(rest);
    }
    return fresh.take(n).toList();
  }

  final words = take(pool, count);
  final bonus = bonusPool.isEmpty ? null : take(bonusPool, 1).firstOrNull;
  return (words: words, bonus: bonus);
}

/// Whether my partner looks gone: no stamp yet, or none for [drawAwayAfter].
bool partnerAway(DateTime? lastSeen, DateTime now) =>
    lastSeen == null || now.difference(lastSeen) > drawAwayAfter;

const _articles = {'a', 'an', 'the'};

/// A guess or word for comparing: lower case, no punctuation, no a/an/the.
String normalizeGuess(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty && !_articles.contains(w))
    .join(' ');

/// Whether [guess] names [word]: the same words (ignoring case, punctuation, spaces and "a/an/the", so
/// "icecream" is "Ice cream"), or one typo away for anything of 5+ letters.
bool guessMatches(String guess, String word) {
  final g = normalizeGuess(guess).replaceAll(' ', ''),
      w = normalizeGuess(word).replaceAll(' ', '');
  if (g.isEmpty || w.isEmpty) return false;
  if (g == w) return true;
  return w.length >= 5 && _distance(g, w) <= 1;
}

int _distance(String a, String b) {
  if ((a.length - b.length).abs() > 1) return 2;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [
        prev[j] + 1,
        cur[j - 1] + 1,
        prev[j - 1] + cost,
      ].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// A stroke as stored: palette positions and x,y integer pairs in thousandths of the canvas side, thinned
/// to at most [drawMaxPoints] points (the first and last are always kept).
({int c, int w, List<int> pts}) encodeStroke(Stroke stroke) {
  final pts = stroke.points;
  final keep = <Offset>[];
  if (pts.length <= drawMaxPoints) {
    keep.addAll(pts);
  } else {
    for (var i = 0; i < drawMaxPoints; i++) {
      keep.add(pts[(i * (pts.length - 1) / (drawMaxPoints - 1)).round()]);
    }
  }
  int q(double v) => (v * 1000).round().clamp(0, 1000);
  var c = doodleColors.indexWhere(
    (x) => x.toARGB32() == stroke.color.toARGB32(),
  );
  if (c < 0) c = 0;
  var w = 0;
  var best = double.infinity;
  for (var i = 0; i < doodleWidths.length; i++) {
    final d = (doodleWidths[i] - stroke.width).abs();
    if (d < best) {
      best = d;
      w = i;
    }
  }
  // A single tap is a dot: store it as two identical points so the rules' "at least one point" holds.
  final out = [
    for (final p in keep) ...[q(p.dx), q(p.dy)],
  ];
  if (out.length == 2) out.addAll(List.of(out));
  return (c: c, w: w, pts: out);
}

/// The stroke to paint for a stored one (positions outside the palette fall back to the first entry).
Stroke decodeStroke(DrawStroke s) => Stroke(
  color: doodleColors[s.c.clamp(0, doodleColors.length - 1)],
  width: doodleWidths[s.w.clamp(0, doodleWidths.length - 1)],
  points: [
    for (var i = 0; i + 1 < s.pts.length; i += 2)
      Offset(s.pts[i] / 1000, s.pts[i + 1] / 1000),
  ],
);

/// What the game needs done next, decided from the shared state. Every phone runs the same decision, so
/// two phones may both try the same thing; the rules let only the first win.
sealed class DrawAction {
  const DrawAction();
}

/// I draw the next round: choose a word, then create the round together with it as the secret.
class StartRound extends DrawAction {
  const StartRound(this.round);
  final int round;
}

/// I'm drawing and my partner's guess is right.
class MarkSolved extends DrawAction {
  const MarkSolved(this.round);
  final int round;
}

/// The time is up.
class EndRound extends DrawAction {
  const EndRound(this.round);
  final int round;
}

/// The last round is over.
class FinishGame extends DrawAction {
  const FinishGame();
}

/// The next thing to do, or null. [rounds] are the rounds so far in order; [guesses] are those of the
/// running round; [word] is the running round's word if I'm its drawer; [partnerHere] says my partner
/// is in the game (a round only starts then).
DrawAction? nextDrawAction({
  required GameSession session,
  required List<DrawRound> rounds,
  required List<DrawGuess> guesses,
  required String? word,
  required String myUid,
  required DateTime now,
  required bool partnerHere,
  Duration length = drawRoundLength,
}) {
  if (session.status != GameStatus.open || session.finishedAt != null) {
    return null;
  }
  final running = rounds.isNotEmpty && !rounds.last.isOver ? rounds.last : null;
  if (running != null) {
    if (running.drawerId == myUid &&
        word != null &&
        guesses.any((g) => g.authorId != myUid && guessMatches(g.text, word))) {
      return MarkSolved(running.number);
    }
    final started = running.startedAt;
    // A second of margin so a phone whose clock runs a little fast doesn't ask too early.
    if (started != null &&
        now.isAfter(started.add(length + const Duration(seconds: 1)))) {
      return EndRound(running.number);
    }
    return null;
  }
  final next = rounds.length;
  if (next >= session.roundCount) return const FinishGame();
  if (partnerHere && iDrawRound(session, next, myUid)) return StartRound(next);
  return null;
}
