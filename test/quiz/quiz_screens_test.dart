import 'dart:async';

import 'package:couple/app/router.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/mood/application/mood_providers.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/data/user_repository.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:couple/features/quiz/application/quiz_providers.dart';
import 'package:couple/features/quiz/domain/quiz_session.dart';
import 'package:couple/features/quiz/presentation/quiz_hub_screen.dart';
import 'package:couple/features/quiz/presentation/quiz_play_screen.dart';
import 'package:couple/features/quiz/presentation/quiz_result_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quiz_fakes.dart';

class _FakeUsers implements UserRepository {
  final moods = <String>[];
  @override
  Future<void> setMood(String uid, String? moodKey) async =>
      moods.add('$uid:$moodKey');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _now = DateTime(2026, 12, 13, 12);
final _recent = _now.subtract(const Duration(hours: 2));

QuizSession _s(
  String id, {
  String quizId = 'deep_talk_v1',
  String by = 'you',
  List<String> answeredBy = const [],
  bool revealed = false,
  DateTime? at,
  DateTime? remindedAt,
  int count = 8,
}) => QuizSession(
  id: id,
  quizId: quizId,
  quizTitle: 'Deep talk',
  questionCount: count,
  invitedBy: by,
  answeredBy: answeredBy,
  revealed: revealed,
  createdAt: at ?? _recent,
  remindedAt: remindedAt,
);

void main() {
  late FakeQuizzes repo;
  late _FakeUsers users;
  late List<String> analytics;
  late String location;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = FakeQuizzes();
    users = _FakeUsers();
    analytics = [];
  });

  Future<void> pump(
    WidgetTester tester,
    String start, {
    Brightness brightness = Brightness.light,
    Mood? myMood,
    List<Override> overrides = const [],
  }) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: start,
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('HOME')),
        ),
        GoRoute(
          path: Routes.quizzes,
          builder: (_, _) => const QuizHubScreen(),
          routes: [
            GoRoute(
              path: 'play/:id',
              builder: (_, s) =>
                  QuizPlayScreen(sessionId: s.pathParameters['id']!),
            ),
            GoRoute(
              path: 'result/:id',
              builder: (_, s) =>
                  QuizResultScreen(sessionId: s.pathParameters['id']!),
            ),
          ],
        ),
      ],
    );
    router.routerDelegate.addListener(
      () => location =
          router.routerDelegate.currentConfiguration.last.matchedLocation,
    );
    location = start;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          partnerIdProvider.overrideWithValue('you'),
          partnerProfileProvider.overrideWith(
            (ref) => Stream.value(
              const AppUser(id: 'you', displayName: 'Sara Khan'),
            ),
          ),
          quizRepositoryProvider.overrideWithValue(repo),
          userRepositoryProvider.overrideWithValue(users),
          clockProvider.overrideWith((ref) => Stream.value(_now)),
          myMoodProvider.overrideWithValue(myMood),
          analyticsProvider.overrideWithValue(
            AppAnalytics((n, _) async => analytics.add(n)),
          ),
          ...overrides,
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: brightness == Brightness.light
              ? AppTheme.light(MoodTheme.forMood(Mood.loved))
              : AppTheme.dark(MoodTheme.forMood(Mood.loved)),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    await tester.pump(
      const Duration(seconds: 2),
    ); // staggered entrances that were off-screen
  }

  group('hub', () {
    testWidgets(
      'shows what needs you, what waits on Sara, results, expired, and quizzes to send',
      (tester) async {
        await pump(tester, Routes.quizzes);
        repo.sessions.add([
          _s('a'),
          _s('b', by: 'me', answeredBy: ['me']),
          _s('c', answeredBy: ['me', 'you'], revealed: true),
          _s('d', at: _now.subtract(const Duration(days: 5))),
        ]);
        await settle(tester);
        expect(find.text('YOUR TURN'), findsOneWidget);
        expect(find.text('Sara invited you · Today'), findsOneWidget);
        expect(find.text('WAITING FOR SARA'), findsOneWidget);
        expect(find.text('Waiting for Sara'), findsOneWidget); // the chip
        expect(find.text('RESULTS'), findsOneWidget);
        expect(find.text('See results'), findsOneWidget);
        expect(find.text('EXPIRED'), findsOneWidget);
        expect(find.text('SEND A QUIZ'), findsOneWidget);
        expect(find.text('Little things'), findsOneWidget);
      },
    );

    testWidgets(
      'loading: a spinner for the history, quizzes to send still there',
      (tester) async {
        await pump(tester, Routes.quizzes);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('Little things'), findsOneWidget);
        await tester.pump(
          const Duration(seconds: 1),
        ); // let the cards finish fading in
      },
    );

    testWidgets('error: a kind message with Try again, never the raw error', (
      tester,
    ) async {
      await pump(
        tester,
        Routes.quizzes,
        overrides: [
          quizSessionsProvider.overrideWith(
            (ref) =>
                Stream<List<QuizSession>>.error(Exception('boom internal')),
          ),
        ],
      );
      await settle(tester);
      expect(find.textContaining('boom internal'), findsNothing);
      expect(find.textContaining("Couldn't load your quizzes"), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('nothing sent yet: just the quizzes to send', (tester) async {
      await pump(tester, Routes.quizzes);
      repo.sessions.add([]);
      await settle(tester);
      expect(find.text('YOUR TURN'), findsNothing);
      expect(find.text('Deep talk'), findsOneWidget);
    });

    testWidgets(
      'sending a quiz: the sheet names Sara, sends the invite, counts it and opens the quiz',
      (tester) async {
        await pump(tester, Routes.quizzes);
        repo.sessions.add([]);
        await settle(tester);
        await tester.tap(find.text('Little things'));
        await settle(tester);
        expect(find.text('Send to Sara'), findsOneWidget);
        expect(find.textContaining('3 days'), findsOneWidget);
        await tester.tap(find.text('Send to Sara'));
        await settle(tester);
        expect(repo.events, ['invite little_things_v1']);
        expect(analytics, ['quiz_invited']);
        expect(location, Routes.quizPlay('new1'));
      },
    );
  });

  group('play', () {
    testWidgets(
      'Next stays off until a choice is made, text questions can be skipped, the last button sends',
      (tester) async {
        await pump(tester, Routes.quizPlay('s1'));
        repo.sessions.add([_s('s1')]);
        repo.onSubmit = (id, _) => repo.sessions.add([
          _s(id, answeredBy: ['me']),
        ]);
        await settle(tester);

        final nextBtn = find
            .ancestor(
              of: find.text('Next'),
              matching: find.byType(AnimatedOpacity),
            )
            .first;
        double opacity() => tester.widget<AnimatedOpacity>(nextBtn).opacity;
        expect(opacity(), 0.5);
        // Four choice questions…
        for (final option in [
          'We\'re face to face',
          'Space first',
          'We laugh together',
          'You listen without fixing',
        ]) {
          await tester.tap(find.text(option));
          await settle(tester);
          expect(opacity(), 1);
          await tester.tap(find.text('Next'));
          await settle(tester);
        }
        // …then four written ones, which can all be skipped.
        expect(
          find.text('A moment I realised I\'d fallen for you…'),
          findsOneWidget,
        );
        await tester.enterText(
          find.byType(TextField),
          'the night we talked until sunrise',
        );
        await tester.tap(find.text('Next'));
        await settle(tester);
        await tester.tap(find.text('Next'));
        await settle(tester);
        await tester.tap(find.text('Next'));
        await settle(tester);
        expect(find.text('Send to Sara'), findsOneWidget);
        await tester.tap(find.text('Send to Sara'));
        await settle(tester);

        expect(repo.events, ['submit s1']);
        expect(repo.submitted.single['q1'], 0);
        expect(
          repo.submitted.single['q5'],
          'the night we talked until sunrise',
        );
        expect(repo.submitted.single['q6'], '');
        expect(analytics, ['quiz_answered']);
        expect(location, Routes.quizResult('s1'));
        expect(find.text('Waiting for Sara'), findsOneWidget);
      },
    );

    testWidgets('Back returns to the previous question with the answer kept', (
      tester,
    ) async {
      await pump(tester, Routes.quizPlay('s1'));
      repo.sessions.add([_s('s1')]);
      await settle(tester);
      await tester.tap(find.text('We\'re face to face'));
      await settle(tester);
      await tester.tap(find.text('Next'));
      await settle(tester);
      expect(find.text('Back'), findsOneWidget);
      await tester.tap(find.text('Back'));
      await settle(tester);
      expect(find.text('I open up most when…'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    });

    testWidgets('an unfinished quiz resumes where it was left', (tester) async {
      SharedPreferences.setMockInitialValues({
        'quiz_draft_s1': '{"answers":{"q1":0,"q2":1},"index":2}',
      });
      await pump(tester, Routes.quizPlay('s1'));
      repo.sessions.add([_s('s1')]);
      await settle(tester);
      expect(find.text('I feel closest to you when…'), findsOneWidget);
    });

    testWidgets('withdrawn and expired quizzes each get a clear screen', (
      tester,
    ) async {
      await pump(tester, Routes.quizPlay('s1'));
      repo.sessions.add([]);
      await settle(tester);
      expect(find.text('This quiz was withdrawn'), findsOneWidget);

      repo.sessions.add([_s('s1', at: _now.subtract(const Duration(days: 5)))]);
      await settle(tester);
      expect(find.text('This quiz expired'), findsOneWidget);
    });

    testWidgets('a quiz this version does not know says to update', (
      tester,
    ) async {
      await pump(tester, Routes.quizPlay('s1'));
      repo.sessions.add([_s('s1', quizId: 'future_quiz_v9')]);
      await settle(tester);
      expect(find.text('Update to open this quiz'), findsOneWidget);
    });

    testWidgets('a quiz I already answered goes straight to its result', (
      tester,
    ) async {
      await pump(tester, Routes.quizPlay('s1'));
      repo.sessions.add([
        _s('s1', answeredBy: ['me']),
      ]);
      await settle(tester);
      expect(location, Routes.quizResult('s1'));
    });

    testWidgets(
      'a failed send shows a friendly message and keeps the answers',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'quiz_draft_s1':
              '{"answers":{"q1":0,"q2":1,"q3":1,"q4":2},"index":7}',
        });
        repo.onSubmit = (_, _) => throw Exception('server exploded');
        await pump(tester, Routes.quizPlay('s1'));
        repo.sessions.add([_s('s1')]);
        await settle(tester);
        await tester.tap(find.text('Send to Sara'));
        await settle(tester);
        expect(find.textContaining('server exploded'), findsNothing);
        expect(
          find.textContaining("Couldn't send your answers"),
          findsOneWidget,
        );
        expect(location, Routes.quizPlay('s1'));
        expect(analytics, isEmpty);
      },
    );
  });

  group('result', () {
    testWidgets(
      'waiting: the inviter can remind Sara once; the partner cannot',
      (tester) async {
        await pump(tester, Routes.quizResult('s1'));
        repo.sessions.add([
          _s('s1', by: 'me', answeredBy: ['me']),
        ]);
        await settle(tester);
        expect(find.text('Waiting for Sara'), findsOneWidget);
        expect(find.textContaining('Open until 16 Dec'), findsOneWidget);
        await tester.tap(find.text('Remind Sara'));
        await settle(tester);
        expect(repo.events, ['remind s1']);
        expect(analytics, ['quiz_reminded']);

        repo.sessions.add([
          _s('s1', by: 'me', answeredBy: ['me'], remindedAt: _now),
        ]);
        await settle(tester);
        expect(find.text('Remind Sara'), findsNothing);
        expect(find.textContaining('Reminder sent'), findsOneWidget);

        repo.sessions.add([
          _s('s1', by: 'you', answeredBy: ['me']),
        ]);
        await settle(tester);
        expect(find.textContaining('Remind'), findsNothing);
      },
    );

    testWidgets(
      'your turn: Start, and the inviter can withdraw an unanswered invite after confirming',
      (tester) async {
        await pump(tester, Routes.quizResult('s1'));
        repo.sessions.add([_s('s1', by: 'me')]);
        await settle(tester);
        expect(find.text('Your turn'), findsOneWidget);
        expect(find.text('Start the quiz'), findsOneWidget);
        await tester.tap(find.text('Withdraw invite'));
        await settle(tester);
        expect(find.text('Withdraw this invite?'), findsOneWidget);
        await tester.tap(find.text('Keep it'));
        await settle(tester);
        expect(repo.events, isEmpty);
        await tester.tap(find.text('Withdraw invite'));
        await settle(tester);
        await tester.tap(find.text('Withdraw'));
        await settle(tester);
        expect(repo.events, ['cancel s1']);
      },
    );

    testWidgets('expired: Send again makes a new invite', (tester) async {
      await pump(tester, Routes.quizResult('s1'));
      repo.sessions.add([
        _s(
          's1',
          by: 'me',
          answeredBy: ['me'],
          at: _now.subtract(const Duration(days: 5)),
        ),
      ]);
      await settle(tester);
      expect(find.text('This quiz expired'), findsOneWidget);
      await tester.tap(find.text('Send again'));
      await settle(tester);
      expect(repo.events, ['invite deep_talk_v1']);
      expect(location, Routes.quizPlay('new1'));
    });

    testWidgets('withdrawn quiz', (tester) async {
      await pump(tester, Routes.quizResult('s1'));
      repo.sessions.add([]);
      await settle(tester);
      expect(find.text('This quiz was withdrawn'), findsOneWidget);
    });

    Future<void> reveal(
      WidgetTester tester, {
      required Map<String, dynamic> mine,
      required Map<String, dynamic> theirs,
      Mood? myMood,
      Brightness brightness = Brightness.light,
    }) async {
      await pump(
        tester,
        Routes.quizResult('s1'),
        myMood: myMood,
        brightness: brightness,
      );
      repo.sessions.add([
        _s('s1', answeredBy: ['me', 'you'], revealed: true),
      ]);
      repo.answersFor('s1/me').add(QuizAnswersFor.of('me', mine));
      repo.answersFor('s1/you').add(QuizAnswersFor.of('you', theirs));
      await settle(tester);
    }

    const same = {
      'q1': 0,
      'q2': 0,
      'q3': 0,
      'q4': 0,
      'q5': 'mine',
      'q6': 'x',
      'q7': 'y',
      'q8': 'z',
    };

    testWidgets(
      'both answered: the result card, then each answer side by side',
      (tester) async {
        await reveal(tester, mine: same, theirs: {...same, 'q5': 'theirs'});
        expect(find.text('Perfect match'), findsOneWidget);
        expect(find.text('100%'), findsOneWidget);
        expect(find.text('4 of 4 answers matched'), findsOneWidget);
        expect(find.text('YOU SAID · SARA SAID'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('theirs'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('theirs'), findsOneWidget);
        expect(find.text('mine'), findsOneWidget);
        await tester.pump(
          const Duration(seconds: 2),
        ); // rows that scrolled into view finish fading in
        await settle(tester);
      },
    );

    testWidgets(
      'a perfect match offers (never forces) the Loved mood, and saves it when asked',
      (tester) async {
        await reveal(tester, mine: same, theirs: same);
        expect(users.moods, isEmpty);
        expect(find.text('Set your mood to Loved?'), findsOneWidget);
        await tester.tap(find.text('Set your mood to Loved?'));
        await settle(tester);
        expect(users.moods, ['me:loved']);
        expect(analytics, ['mood_set']);
      },
    );

    testWidgets('already Loved: it just says so', (tester) async {
      await reveal(tester, mine: same, theirs: same, myMood: Mood.loved);
      expect(find.text('Your mood is Loved'), findsOneWidget);
      expect(find.text('Set your mood to Loved?'), findsNothing);
    });

    testWidgets('not a perfect match: no mood offer, and a different band', (
      tester,
    ) async {
      await reveal(
        tester,
        mine: same,
        theirs: {...same, 'q1': 1, 'q2': 1, 'q3': 1},
      );
      expect(find.text('Set your mood to Loved?'), findsNothing);
      expect(find.text('Still discovering'), findsNothing); // 1 of 4 = 25%
      expect(find.text('Opposites attract'), findsOneWidget);
    });

    testWidgets('dark mode renders the whole result', (tester) async {
      await reveal(
        tester,
        mine: same,
        theirs: same,
        brightness: Brightness.dark,
      );
      expect(find.text('Perfect match'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'appears live: waiting, then the partner answers and the result shows',
      (tester) async {
        await pump(tester, Routes.quizResult('s1'));
        repo.sessions.add([
          _s('s1', by: 'me', answeredBy: ['me']),
        ]);
        await settle(tester);
        expect(find.text('Waiting for Sara'), findsOneWidget);

        repo.sessions.add([
          _s('s1', by: 'me', answeredBy: ['me', 'you'], revealed: true),
        ]);
        repo.answersFor('s1/me').add(QuizAnswersFor.of('me', same));
        repo.answersFor('s1/you').add(QuizAnswersFor.of('you', same));
        await settle(tester);
        expect(find.text('Waiting for Sara'), findsNothing);
        expect(find.text('Perfect match'), findsOneWidget);
      },
    );
  });
}
