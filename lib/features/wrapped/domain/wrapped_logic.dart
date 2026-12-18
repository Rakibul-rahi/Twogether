import 'package:intl/intl.dart';

import '../../bucket/domain/bucket_item.dart';
import '../../moments/domain/moment.dart';
import '../../play/domain/game_session.dart';
import '../../together/domain/daily_question.dart';

/// Past this many days the streak stops counting (the app reads this many daily questions).
const wrapStreakLookback = 60;

/// One Wrapped week: Monday 00:00 UTC to Sunday 23:59 UTC. UTC, like the daily question's date, so both of
/// us always see the same numbers.
class WrapWeek {
  const WrapWeek(this.start);

  /// Monday 00:00 UTC.
  final DateTime start;

  DateTime get endExclusive => start.add(const Duration(days: 7));
  DateTime get sunday => start.add(const Duration(days: 6));

  /// The first and last day as daily-question keys (yyyy-MM-dd).
  String get firstKey => wrapDayKey(start);
  String get lastKey => wrapDayKey(sunday);

  /// The oldest daily question the streak looks at: [wrapStreakLookback] days up to the end of the week.
  String get streakFromKey =>
      wrapDayKey(sunday.subtract(const Duration(days: wrapStreakLookback - 1)));

  bool contains(DateTime t) {
    final u = t.toUtc();
    return !u.isBefore(start) && u.isBefore(endExclusive);
  }

  /// "14–20 Dec", or "28 Dec – 3 Jan" across months.
  String get label {
    final d = DateFormat('d'), m = DateFormat('MMM');
    return start.month == sunday.month
        ? '${d.format(start)}–${d.format(sunday)} ${m.format(sunday)}'
        : '${d.format(start)} ${m.format(start)} – ${d.format(sunday)} ${m.format(sunday)}';
  }

  @override
  bool operator ==(Object other) => other is WrapWeek && other.start == start;

  @override
  int get hashCode => start.hashCode;
}

String wrapDayKey(DateTime utcDay) => DateFormat('yyyy-MM-dd').format(utcDay);

DateTime? _parseKey(String key) {
  final p = key.split('-');
  if (p.length != 3) return null;
  final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime.utc(y, m, d);
}

/// The week to recap at [now]: on Sunday (UTC) that week, so far; from Monday to Saturday the week that
/// just finished.
WrapWeek wrapWeekFor(DateTime now) {
  final u = now.toUtc();
  final day = DateTime.utc(u.year, u.month, u.day);
  // DateTime.weekday: Monday 1 … Sunday 7. Days back to the latest Sunday: 0 on Sunday, else the weekday.
  final lastSunday = day.subtract(Duration(days: day.weekday % 7));
  return WrapWeek(lastSunday.subtract(const Duration(days: 6)));
}

/// Sunday (UTC): the day Wrapped is announced.
bool isWrapDay(DateTime now) => now.toUtc().weekday == DateTime.sunday;

/// Whether both of us answered that day's question.
bool _bothAnswered(DailyQuestion q) => q.revealed || q.answeredBy.length >= 2;

/// Days in a row, ending at [endKey] (or the day before it, so a day not answered yet doesn't break it),
/// on which both of us answered the daily question. [questions] may be in any order.
int connectionStreak(Iterable<DailyQuestion> questions, String endKey) {
  final both = {
    for (final q in questions)
      if (_bothAnswered(q)) q.id,
  };
  var day = _parseKey(endKey);
  if (day == null) return 0;
  if (!both.contains(wrapDayKey(day))) {
    day = day.subtract(const Duration(days: 1));
  }
  var n = 0;
  while (both.contains(wrapDayKey(day!))) {
    n++;
    day = day.subtract(const Duration(days: 1));
  }
  return n;
}

/// The most used reaction across [moments] (every person's reaction counts once), most used first; ties go
/// to the emoji that sorts first, so both phones agree.
({String emoji, int count})? topReaction(Iterable<Moment> moments) {
  final counts = <String, int>{};
  for (final m in moments) {
    for (final r in m.reactions.values) {
      if (r.isNotEmpty) counts[r] = (counts[r] ?? 0) + 1;
    }
  }
  if (counts.isEmpty) return null;
  final best = counts.entries.toList()
    ..sort(
      (a, b) => b.value != a.value
          ? b.value.compareTo(a.value)
          : a.key.compareTo(b.key),
    );
  return (emoji: best.first.key, count: best.first.value);
}

/// The moment people reacted to most (both of us beats one of us); a tie goes to the newest. Null when
/// nothing got a reaction.
({Moment moment, int reactions})? favoriteMoment(Iterable<Moment> moments) {
  Moment? best;
  var bestCount = 0;
  DateTime when(Moment m) =>
      m.createdAt ?? DateTime.fromMillisecondsSinceEpoch(8640000000000000);
  for (final m in moments) {
    final c = m.reactions.values.where((r) => r.isNotEmpty).length;
    if (c == 0) continue;
    if (best == null ||
        c > bestCount ||
        (c == bestCount && when(m).isAfter(when(best)))) {
      best = m;
      bestCount = c;
    }
  }
  return best == null ? null : (moment: best, reactions: bestCount);
}

/// Everything Wrapped reads for one week, before counting.
class WrapSource {
  const WrapSource({
    this.questions = const [],
    this.moments = const [],
    this.games = const [],
    this.drawScores = const {},
    this.quizzesRevealed = 0,
    this.milestonesAdded = 0,
    this.bucketDone = const [],
  });

  /// The daily questions of the last [wrapStreakLookback] days up to the week's end (the week's own and the
  /// run before it, for the streak), in any order.
  final List<DailyQuestion> questions;

  /// Moments, games and bucket items that fall inside the week.
  final List<Moment> moments;
  final List<GameSession> games;

  /// Draw & Guess team score by finished session id.
  final Map<String, int> drawScores;
  final int quizzesRevealed;
  final int milestonesAdded;
  final List<BucketItem> bucketDone;
}

/// The week in numbers.
class Wrapped {
  const Wrapped({
    required this.week,
    required this.questionDays,
    required this.bothAnsweredDays,
    required this.streak,
    required this.gamesFinished,
    required this.gamesByKind,
    required this.topGame,
    required this.bestDrawScore,
    required this.quizzes,
    required this.momentsMine,
    required this.momentsPartner,
    required this.milestones,
    required this.bucketDone,
    required this.topReaction,
    required this.favorite,
  });

  final WrapWeek week;

  /// Daily questions that exist in the week, and how many we both answered.
  final int questionDays;
  final int bothAnsweredDays;

  /// Days in a row we both answered, up to the week's end.
  final int streak;
  final int gamesFinished;
  final Map<GameKind, int> gamesByKind;
  final GameKind? topGame;
  final int? bestDrawScore;
  final int quizzes;
  final int momentsMine;
  final int momentsPartner;
  final int milestones;
  final int bucketDone;
  final ({String emoji, int count})? topReaction;
  final ({Moment moment, int reactions})? favorite;

  int get momentsTotal => momentsMine + momentsPartner;

  /// Nothing at all happened this week.
  bool get isQuiet =>
      bothAnsweredDays == 0 &&
      gamesFinished == 0 &&
      quizzes == 0 &&
      momentsTotal == 0 &&
      milestones == 0 &&
      bucketDone == 0 &&
      streak == 0;
}

/// Counts [source] for [week], from [myUid]'s point of view (only the moments split "mine" and "theirs").
Wrapped buildWrapped({
  required WrapWeek week,
  required String myUid,
  required WrapSource source,
}) {
  final weekQuestions = [
    for (final q in source.questions)
      if (q.id.compareTo(week.firstKey) >= 0 &&
          q.id.compareTo(week.lastKey) <= 0)
        q,
  ];
  final byKind = <GameKind, int>{};
  var finished = 0;
  for (final g in source.games) {
    if (g.kind == GameKind.unknown) continue;
    final done =
        g.finishedAt != null ||
        (g.progress.length >= 2 &&
            g.progress.values.every((n) => n >= g.roundCount));
    if (!done) continue;
    finished++;
    byKind[g.kind] = (byKind[g.kind] ?? 0) + 1;
  }
  // Most played; a tie goes to the game that comes first in the app's own order.
  GameKind? top;
  for (final k in GameKind.playable) {
    final n = byKind[k] ?? 0;
    if (n > 0 && (top == null || n > byKind[top]!)) top = k;
  }
  final draw = [for (final e in source.drawScores.entries) e.value];
  final mine = source.moments.where((m) => m.authorId == myUid).length;
  return Wrapped(
    week: week,
    questionDays: weekQuestions.length,
    bothAnsweredDays: weekQuestions.where(_bothAnswered).length,
    streak: connectionStreak(source.questions, week.lastKey),
    gamesFinished: finished,
    gamesByKind: byKind,
    topGame: top,
    bestDrawScore: draw.isEmpty ? null : draw.reduce((a, b) => a > b ? a : b),
    quizzes: source.quizzesRevealed,
    momentsMine: mine,
    momentsPartner: source.moments.length - mine,
    milestones: source.milestonesAdded,
    bucketDone: source.bucketDone.length,
    topReaction: topReaction(source.moments),
    favorite: favoriteMoment(source.moments),
  );
}
