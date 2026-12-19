import 'package:intl/intl.dart';

import '../../play/domain/date_theme.dart';
import '../../play/domain/game_logic.dart';
import '../../play/domain/game_session.dart';

/// "Good morning, Rakib": by the phone's local hour. Without a name, just the greeting.
String greetingFor(DateTime now, String? firstName) {
  final h = now.hour;
  final hello = h >= 5 && h < 12
      ? 'Good morning'
      : h >= 12 && h < 17
      ? 'Good afternoon'
      : h >= 17 && h < 22
      ? 'Good evening'
      : 'Good night';
  final name = firstName?.trim() ?? '';
  return name.isEmpty ? hello : '$hello, $name';
}

/// "Saturday 19 December".
String dateLine(DateTime now) => DateFormat('EEEE d MMMM').format(now);

/// Where today's question stands for me, as Home says it.
enum HomeQuestionState {
  /// Nobody has answered.
  open,

  /// My partner answered and I haven't.
  partnerAnswered,

  /// I answered and my partner hasn't.
  waiting,

  /// We both answered: the answers are side by side.
  revealed,
}

HomeQuestionState homeQuestionState({
  required bool iAnswered,
  required bool partnerAnswered,
  required bool revealed,
}) {
  if (revealed || (iAnswered && partnerAnswered)) {
    return HomeQuestionState.revealed;
  }
  if (iAnswered) return HomeQuestionState.waiting;
  return partnerAnswered
      ? HomeQuestionState.partnerAnswered
      : HomeQuestionState.open;
}

/// What a row of "Recent activity" is about.
enum ActivityKind { date, game, quiz, letter }

class ActivityItem {
  const ActivityItem({required this.kind, required this.text, this.id});

  final ActivityKind kind;
  final String text;

  /// The game or date to open (null for quizzes and letters, which open their list).
  final String? id;
}

/// A short list of what needs me, most important first: a date night in progress, games my partner started,
/// quizzes and letters waiting. Nothing here repeats the Moments or Chat tabs; it points to them.
List<ActivityItem> recentActivity({
  required String partner,
  required List<GameSession> invites,
  GameSession? dateInProgress,
  int quizzesWaiting = 0,
  int lettersWaiting = 0,
  int limit = 4,
}) {
  final out = <ActivityItem>[];
  final date = dateInProgress;
  if (date != null) {
    final theme = dateThemeById(date.packId);
    out.add(
      ActivityItem(
        kind: ActivityKind.date,
        id: date.id,
        text: theme == null
            ? 'Your date night is on'
            : 'Your date night is on: ${theme.title}, step ${(date.step + 1).clamp(1, theme.steps.length)} of ${theme.steps.length}',
      ),
    );
  }
  for (final g in invites.take(2)) {
    out.add(
      ActivityItem(
        kind: ActivityKind.game,
        id: g.id,
        text: '$partner wants to play ${g.kind.title}',
      ),
    );
  }
  if (quizzesWaiting > 0) {
    out.add(
      ActivityItem(
        kind: ActivityKind.quiz,
        text: quizzesWaiting == 1
            ? 'A quiz is waiting for you'
            : '$quizzesWaiting quizzes are waiting for you',
      ),
    );
  }
  if (lettersWaiting > 0) {
    out.add(
      ActivityItem(
        kind: ActivityKind.letter,
        text: lettersWaiting == 1
            ? '$partner wrote you a letter'
            : '$lettersWaiting letters from $partner are waiting',
      ),
    );
  }
  return out.take(limit).toList();
}

/// The date night in [sessions] that is still going (not ended, expired or finished), newest first.
GameSession? dateInProgress(
  Iterable<GameSession> sessions,
  String uid,
  DateTime now,
) {
  for (final s in sessions) {
    if (s.kind != GameKind.date) continue;
    final phase = phaseFor(s, uid, now);
    if (phase == GamePhase.finished ||
        phase == GamePhase.ended ||
        phase == GamePhase.expired) {
      continue;
    }
    return s;
  }
  return null;
}

/// The next time the couple's anniversary comes round.
class Anniversary {
  const Anniversary({
    required this.date,
    required this.years,
    required this.daysAway,
  });

  final DateTime date;

  /// How many years it will be (the first anniversary is 1).
  final int years;

  /// 0 on the day itself.
  final int daysAway;
}

/// The next anniversary of [start] on or after today (by calendar day, in the phone's time). A 29 February
/// start is kept on 28 February in years that have none. Null without a start date.
Anniversary? nextAnniversary(DateTime? start, DateTime now) {
  if (start == null) return null;
  final today = DateTime.utc(now.year, now.month, now.day);
  DateTime inYear(int y) {
    final leap = (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;
    final day = start.month == 2 && start.day == 29 && !leap ? 28 : start.day;
    return DateTime.utc(y, start.month, day);
  }

  var year = now.year > start.year ? now.year : start.year + 1;
  var date = inYear(year);
  if (date.isBefore(today)) date = inYear(++year);
  return Anniversary(
    date: date,
    years: year - start.year,
    daysAway: date.difference(today).inDays,
  );
}

/// "Anniversary in 12 days · 2 years", "Happy anniversary! 2 years" on the day.
String anniversaryLine(Anniversary a) {
  final years = '${a.years} ${a.years == 1 ? 'year' : 'years'}';
  if (a.daysAway == 0) return 'Happy anniversary! $years';
  if (a.daysAway == 1) return 'Anniversary tomorrow · $years';
  return 'Anniversary in ${a.daysAway} days · $years';
}
