import 'package:couple/app/router.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/core/widgets/access_gate.dart';
import 'package:couple/core/widgets/mood_avatar.dart';
import 'package:couple/core/widgets/network_photo.dart';
import 'package:couple/core/widgets/pressable.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/couple/domain/couple.dart';
import 'package:couple/features/home/presentation/home_screen.dart';
import 'package:couple/features/letters/application/letters_providers.dart';
import 'package:couple/features/moments/application/moments_providers.dart';
import 'package:couple/features/play/application/game_providers.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:couple/features/quiz/application/quiz_providers.dart';
import 'package:couple/features/quiz/domain/quiz_session.dart';
import 'package:couple/features/together/application/together_providers.dart';
import 'package:couple/features/together/domain/daily_question.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../play/game_fakes.dart';

final _evening = DateTime(2026, 12, 19, 19, 30);

DailyQuestion _q({List<String> by = const [], bool revealed = false}) =>
    DailyQuestion(
      id: '2026-12-19',
      text: 'What made you smile today?',
      answeredBy: by,
      revealed: revealed,
    );

void main() {
  late FakeGames games;

  setUp(() => games = FakeGames()..sessions.add(const []));

  Future<GoRouter> pump(
    WidgetTester tester, {
    Access access = Access.paired,
    DailyQuestion? question,
    bool iAnswered = false,
    List<GameSession> sessions = const [],
    List<QuizSession> quizzes = const [],
    String? partnerPhoto,
  }) async {
    tester.view.physicalSize = const Size(780, 3600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    games.sessions.add(sessions);
    final paired = access == Access.paired;
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
        GoRoute(
          path: Routes.together,
          builder: (_, _) => const Scaffold(body: Text('TOGETHER TAB')),
        ),
        GoRoute(
          path: Routes.play,
          builder: (_, _) => const Scaffold(body: Text('GAMES')),
          routes: [
            GoRoute(
              path: ':id',
              builder: (_, s) =>
                  Scaffold(body: Text('GAME ${s.pathParameters['id']}')),
            ),
          ],
        ),
        GoRoute(
          path: Routes.quizzes,
          builder: (_, _) => const Scaffold(body: Text('QUIZZES')),
        ),
        GoRoute(
          path: Routes.signIn,
          builder: (_, _) => const Scaffold(body: Text('SIGN IN')),
        ),
      ],
    );
    final me = AppUser(
      id: 'me',
      displayName: 'Rakib Islam',
      coupleId: paired ? 'c1' : null,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          accessProvider.overrideWith((ref) => access),
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue(paired ? 'c1' : null),
          partnerIdProvider.overrideWithValue(paired ? 'you' : null),
          currentUserProfileProvider.overrideWith((ref) => Stream.value(me)),
          partnerProfileProvider.overrideWith(
            (ref) => Stream.value(
              paired
                  ? AppUser(
                      id: 'you',
                      displayName: 'Sam Lee',
                      coupleId: 'c1',
                      photoUrl: partnerPhoto,
                    )
                  : null,
            ),
          ),
          currentCoupleProvider.overrideWith(
            (ref) => Stream.value(
              paired ? const Couple(id: 'c1', members: ['me', 'you']) : null,
            ),
          ),
          latestPartnerMomentProvider.overrideWith((ref) => Stream.value(null)),
          inviteLetterProvider.overrideWithValue(null),
          todayQuestionProvider.overrideWith((ref) => Stream.value(question)),
          myAnswerProvider.overrideWith(
            (ref) => Stream.value(
              iAnswered ? const Answer(id: 'me', text: 'Coffee') : null,
            ),
          ),
          gameRepositoryProvider.overrideWithValue(games),
          quizSessionsProvider.overrideWith((ref) => Stream.value(quizzes)),
          lettersProvider.overrideWith((ref) => Stream.value(const [])),
          clockProvider.overrideWith((ref) => Stream.value(_evening)),
          analyticsProvider.overrideWithValue(AppAnalytics((_, _) async {})),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.light(),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    return router;
  }

  double y(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

  testWidgets(
    'answers "how are we doing and what next?" in order, and no longer carries the Play card',
    (tester) async {
      await pump(tester, question: _q());
      final order = [
        y(tester, find.text('Good evening, Rakib')),
        y(tester, find.text('Sam')),
        y(tester, find.text('Send love')),
        y(tester, find.text("TODAY'S QUESTION")),
        y(tester, find.text('Set your mood')),
      ];
      expect(
        order,
        [...order]..sort(),
        reason: 'greeting, partner, quick actions, question, mood',
      );
      expect(find.text('Saturday 19 December'), findsOneWidget);
      for (final a in ['Send love', 'Call', 'Video', 'Doodle', 'Moment']) {
        expect(find.text(a), findsOneWidget, reason: a);
      }
      expect(find.text('Play together'), findsNothing);
      // One connection card: their time, the next visit and the numbers sit above the quick actions.
      expect(find.textContaining('there ·'), findsOneWidget);
      expect(
        y(tester, find.text('days together')),
        lessThan(y(tester, find.text('Send love'))),
      );
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets("the partner's profile photo is on the hero banner", (
    tester,
  ) async {
    NetworkPhoto.testMode = true;
    addTearDown(() => NetworkPhoto.testMode = false);
    const url =
        'https://res.cloudinary.com/demo/image/upload/v1/users/you/profile/p1.jpg';
    final avatar = find.byWidgetPredicate(
      (w) => w is MoodAvatar && w.name == 'Sam Lee',
    );
    await pump(tester, partnerPhoto: url);
    expect(
      find.descendant(of: avatar, matching: find.byKey(const ValueKey(url))),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 2));
  });

  group("today's question", () {
    final cases = {
      'open': (
        _q(),
        false,
        'Answer, and see Sam\'s once you both have.',
        'Answer',
      ),
      'partner answered': (
        _q(by: ['you']),
        false,
        'Sam answered. Your turn.',
        'Answer',
      ),
      'waiting': (_q(by: ['me']), true, 'Waiting for Sam to answer.', 'Open'),
      'revealed': (
        _q(by: ['me', 'you'], revealed: true),
        true,
        'You both answered. See each other\'s.',
        'See answers',
      ),
    };
    for (final e in cases.entries) {
      testWidgets(e.key, (tester) async {
        final (q, mine, text, button) = e.value;
        await pump(tester, question: q, iAnswered: mine);
        expect(find.text('What made you smile today?'), findsOneWidget);
        expect(find.text(text), findsOneWidget);
        // The card's one action: a tappable pill with this label.
        expect(
          find.ancestor(
            of: find.text(button),
            matching: find.byWidgetPredicate(
              (w) => w is Pressable && w.semanticLabel == button,
            ),
          ),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 2));
      });
    }

    testWidgets(
      'shows the day\'s question even before anyone has answered it, and opens it to answer right here',
      (tester) async {
        final router = await pump(tester); // no question document yet
        expect(find.text("TODAY'S QUESTION"), findsOneWidget);
        await tester.tap(find.text("TODAY'S QUESTION"));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        // A sheet over Home with the answer box, not another tab.
        expect(find.byType(TextField), findsOneWidget);
        expect(
          router.routerDelegate.currentConfiguration.last.matchedLocation,
          '/',
        );
        await tester.pump(const Duration(seconds: 2));
      },
    );
  });

  group('recent activity', () {
    testWidgets('nothing waiting: no heading, no rows', (tester) async {
      await pump(tester, question: _q());
      expect(find.text('RECENT ACTIVITY'), findsNothing);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets(
      'a game from my partner, and a quiz, each open what they are about',
      (tester) async {
        final router = await pump(
          tester,
          question: _q(),
          sessions: [
            GameSession(
              id: 'g1',
              kind: GameKind.wyr,
              packId: 'wyr_v1',
              promptIds: const ['w01'],
              roundCount: 1,
              invitedBy: 'you',
              createdAt: _evening.subtract(const Duration(minutes: 5)),
            ),
          ],
          quizzes: [
            QuizSession(
              id: 'q1',
              quizId: 'deep_talk_v1',
              quizTitle: 'Deep talk',
              questionCount: 8,
              invitedBy: 'you',
              createdAt: _evening.subtract(const Duration(hours: 1)),
            ),
          ],
        );
        expect(find.text('RECENT ACTIVITY'), findsOneWidget);
        expect(find.text('Sam wants to play Would You Rather'), findsOneWidget);
        expect(find.text('A quiz is waiting for you'), findsOneWidget);
        await tester.tap(find.text('Sam wants to play Would You Rather'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          router.routerDelegate.currentConfiguration.last.matchedLocation,
          '/play/g1',
        );
        await tester.pump(const Duration(seconds: 2));
      },
    );
  });

  testWidgets(
    'before pairing: no greeting, question or activity, but the quick actions are there',
    (tester) async {
      await pump(tester, access: Access.signedIn);
      expect(find.text('Good evening, Rakib'), findsNothing);
      expect(find.text("TODAY'S QUESTION"), findsNothing);
      expect(find.text('RECENT ACTIVITY'), findsNothing);
      expect(find.text('Send love'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    },
  );
}
