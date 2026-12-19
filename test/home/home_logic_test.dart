import 'package:couple/features/home/domain/home_logic.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:flutter_test/flutter_test.dart';

GameSession game(String id, {GameKind kind = GameKind.wyr}) => GameSession(
  id: id,
  kind: kind,
  packId: 'p',
  roundCount: 2,
  invitedBy: 'you',
  createdAt: DateTime(2026, 12, 19, 9),
);

GameSession date(
  String id, {
  int step = 2,
  String theme = 'cozy_v1',
  GameStatus status = GameStatus.open,
  DateTime? finishedAt,
  DateTime? at,
}) => GameSession(
  id: id,
  kind: GameKind.date,
  packId: theme,
  roundCount: 6,
  invitedBy: 'you',
  step: step,
  status: status,
  finishedAt: finishedAt,
  createdAt: at ?? DateTime(2026, 12, 19, 9),
);

void main() {
  anniversaryTests();
  group('greeting', () {
    String at(int hour, [String? name = 'Rakib']) =>
        greetingFor(DateTime(2026, 12, 19, hour), name);

    test('follows the hour', () {
      expect(at(5), 'Good morning, Rakib');
      expect(at(11), 'Good morning, Rakib');
      expect(at(12), 'Good afternoon, Rakib');
      expect(at(16), 'Good afternoon, Rakib');
      expect(at(17), 'Good evening, Rakib');
      expect(at(21), 'Good evening, Rakib');
      expect(at(22), 'Good night, Rakib');
      expect(at(3), 'Good night, Rakib');
      expect(at(0), 'Good night, Rakib');
    });

    test('without a name it is just the greeting', () {
      expect(at(9, null), 'Good morning');
      expect(at(9, ''), 'Good morning');
      expect(at(9, '  '), 'Good morning');
    });

    test('the date is the weekday, day and month', () {
      expect(dateLine(DateTime(2026, 12, 19)), 'Saturday 19 December');
      expect(dateLine(DateTime(2027, 1, 3)), 'Sunday 3 January');
    });
  });

  group("today's question", () {
    HomeQuestionState s({
      bool me = false,
      bool partner = false,
      bool revealed = false,
    }) => homeQuestionState(
      iAnswered: me,
      partnerAnswered: partner,
      revealed: revealed,
    );

    test('each of the four states', () {
      expect(s(), HomeQuestionState.open);
      expect(s(partner: true), HomeQuestionState.partnerAnswered);
      expect(s(me: true), HomeQuestionState.waiting);
      expect(s(me: true, partner: true), HomeQuestionState.revealed);
      expect(s(revealed: true), HomeQuestionState.revealed);
    });

    test('both having answered wins even before the revealed flag arrives', () {
      expect(
        s(me: true, partner: true, revealed: false),
        HomeQuestionState.revealed,
      );
    });
  });

  group('recent activity', () {
    List<ActivityItem> build({
      List<GameSession> invites = const [],
      GameSession? dateOn,
      int quizzes = 0,
      int letters = 0,
      int limit = 4,
    }) => recentActivity(
      partner: 'Sara',
      invites: invites,
      dateInProgress: dateOn,
      quizzesWaiting: quizzes,
      lettersWaiting: letters,
      limit: limit,
    );

    test('nothing needs me: nothing is shown', () {
      expect(build(), isEmpty);
    });

    test('most important first: a date night, games, quizzes, letters', () {
      final items = build(
        invites: [game('g1', kind: GameKind.trivia)],
        dateOn: date('d1'),
        quizzes: 2,
        letters: 1,
      );
      expect(items.map((i) => i.kind), [
        ActivityKind.date,
        ActivityKind.game,
        ActivityKind.quiz,
        ActivityKind.letter,
      ]);
      expect(
        items[0].text,
        'Your date night is on: Cozy night in, step 3 of 6',
      );
      expect(items[0].id, 'd1');
      expect(items[1].text, 'Sara wants to play Couple Trivia');
      expect(items[1].id, 'g1');
      expect(items[2].text, '2 quizzes are waiting for you');
      expect(items[3].text, 'Sara wrote you a letter');
    });

    test('singular and plural', () {
      expect(build(quizzes: 1).single.text, 'A quiz is waiting for you');
      expect(build(letters: 3).single.text, '3 letters from Sara are waiting');
    });

    test('at most two games, and at most four rows in all', () {
      final many = build(
        invites: [game('a'), game('b'), game('c')],
        quizzes: 1,
        letters: 1,
        dateOn: date('d'),
      );
      expect(many, hasLength(4));
      expect(many.where((i) => i.kind == ActivityKind.game), hasLength(2));
      expect(build(invites: [game('a'), game('b'), game('c')]).length, 2);
      expect(build(quizzes: 1, letters: 1, limit: 1), hasLength(1));
    });

    test('a date night from a newer app version still says something', () {
      expect(
        build(dateOn: date('d', theme: 'future_v9')).single.text,
        'Your date night is on',
      );
    });

    test('a finished date night does not push past the last step', () {
      expect(
        build(dateOn: date('d', step: 6)).single.text,
        contains('step 6 of 6'),
      );
    });
  });

  group('the date night still going', () {
    final now = DateTime(2026, 12, 19, 12);

    test('is the newest one that is open and not expired', () {
      expect(dateInProgress([date('d1'), date('d2')], 'me', now)?.id, 'd1');
    });

    test('not finished, ended or expired ones', () {
      expect(dateInProgress([date('f', finishedAt: now)], 'me', now), isNull);
      expect(
        dateInProgress([date('e', status: GameStatus.ended)], 'me', now),
        isNull,
      );
      expect(
        dateInProgress(
          [date('old', at: now.subtract(const Duration(days: 4)))],
          'me',
          now,
        ),
        isNull,
      );
      expect(
        dateInProgress([date('f', finishedAt: now), date('ok')], 'me', now)?.id,
        'ok',
      );
    });

    test('games and nothing at all are not dates', () {
      expect(dateInProgress([game('g')], 'me', now), isNull);
      expect(dateInProgress(const [], 'me', now), isNull);
    });
  });
}

void anniversaryTests() {
  group('nextAnniversary', () {
    final start = DateTime(2024, 12, 25);

    test('no start date, no anniversary', () {
      expect(nextAnniversary(null, DateTime(2026, 12, 20)), isNull);
    });

    test('counts the days to the next one, and which year it will be', () {
      final a = nextAnniversary(start, DateTime(2026, 12, 20, 18))!;
      expect(a.daysAway, 5);
      expect(a.years, 2);
      expect(a.date, DateTime.utc(2026, 12, 25));
    });

    test('on the day itself it is 0 days away', () {
      final a = nextAnniversary(start, DateTime(2026, 12, 25, 23, 59))!;
      expect(a.daysAway, 0);
      expect(a.years, 2);
    });

    test('the day after, the next one is a year away', () {
      final a = nextAnniversary(start, DateTime(2026, 12, 26))!;
      expect(a.years, 3);
      expect(a.daysAway, 364);
    });

    test(
      'a couple that started this year has its first anniversary next year',
      () {
        final a = nextAnniversary(
          DateTime(2026, 3, 1),
          DateTime(2026, 12, 20),
        )!;
        expect(a.years, 1);
        expect(a.date, DateTime.utc(2027, 3, 1));
      },
    );

    test('29 February is kept on the 28th in years without one', () {
      final a = nextAnniversary(DateTime(2024, 2, 29), DateTime(2026, 2, 1))!;
      expect(a.date, DateTime.utc(2026, 2, 28));
      expect(
        nextAnniversary(DateTime(2024, 2, 29), DateTime(2027, 12, 1))!.date,
        DateTime.utc(2028, 2, 29),
      );
    });

    test('says it plainly', () {
      String line(int days, int years) => anniversaryLine(
        Anniversary(date: DateTime.utc(2026), years: years, daysAway: days),
      );
      expect(line(0, 2), 'Happy anniversary! 2 years');
      expect(line(1, 1), 'Anniversary tomorrow · 1 year');
      expect(line(12, 3), 'Anniversary in 12 days · 3 years');
    });
  });
}
