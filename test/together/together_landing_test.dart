import 'package:couple/app/router.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/core/widgets/access_gate.dart';
import 'package:couple/features/bucket/application/bucket_providers.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/play/application/game_providers.dart';
import 'package:couple/features/play/domain/game_info.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:couple/features/play/presentation/play_hub_screen.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:couple/features/quiz/application/quiz_providers.dart';
import 'package:couple/features/together/presentation/together_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../play/game_fakes.dart';

final _day = DateTime(2026, 12, 19, 10);

void main() {
  late FakeGames games;
  late List<String> analytics;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    games = FakeGames();
    analytics = [];
  });

  Future<GoRouter> pump(WidgetTester tester, {bool paired = true}) async {
    tester.view.physicalSize = const Size(780, 7000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const TogetherScreen()),
        GoRoute(path: Routes.play, builder: (_, _) => const PlayHubScreen()),
        GoRoute(
          path: Routes.pair,
          builder: (_, _) => const Scaffold(body: Text('PAIRING')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accessProvider.overrideWith(
            (ref) => paired ? Access.paired : Access.guest,
          ),
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          partnerIdProvider.overrideWithValue('you'),
          currentUserProfileProvider.overrideWith(
            (ref) => Stream.value(
              const AppUser(id: 'me', displayName: 'Me', coupleId: 'c1'),
            ),
          ),
          partnerProfileProvider.overrideWith(
            (ref) => Stream.value(
              const AppUser(
                id: 'you',
                displayName: 'Sara Khan',
                coupleId: 'c1',
              ),
            ),
          ),
          gameRepositoryProvider.overrideWithValue(games),
          quizSessionsProvider.overrideWith((ref) => Stream.value(const [])),
          bucketItemsProvider.overrideWith((ref) => Stream.value(const [])),
          clockProvider.overrideWith((ref) => Stream.value(_day)),
          analyticsProvider.overrideWithValue(
            AppAnalytics((n, p) async => analytics.add(n)),
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.light(MoodTheme.forMood(Mood.loved)),
        ),
      ),
    );
    games.sessions.add(const []);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    return router;
  }

  Future<void> done(WidgetTester tester) =>
      tester.pump(const Duration(seconds: 2));

  testWidgets(
    'answers "what can we do together?" in four groups, games first',
    (tester) async {
      await pump(tester);
      final y = {
        for (final h in [
          'PLAY TOGETHER',
          'CONNECT',
          'SPEND TIME TOGETHER',
          'GROW TOGETHER',
        ])
          h: tester.getTopLeft(find.text(h)).dy,
      };
      final ordered = y.values.toList();
      expect(
        ordered,
        [...ordered]..sort(),
        reason: 'the groups come in this order',
      );
      expect(y.keys.toList(), [
        'PLAY TOGETHER',
        'CONNECT',
        'SPEND TIME TOGETHER',
        'GROW TOGETHER',
      ]);

      // Connect: the daily question, quizzes, a doodle
      expect(find.text('How alike are you?'), findsOneWidget);
      expect(find.text('Send a doodle'), findsOneWidget);
      // Spend time together
      expect(find.text('Virtual Date Night'), findsOneWidget);
      expect(find.text('Call & Play'), findsOneWidget);
      expect(find.text('Plan our next visit'), findsOneWidget);
      expect(
        find.text('Pick the date you see each other next.'),
        findsOneWidget,
      );
      expect(find.text('Coming soon'), findsNothing);
      // Grow together
      expect(find.text('Our bucket list'), findsOneWidget);
      expect(find.text('Weekly Wrapped'), findsOneWidget);
      await done(tester);
    },
  );

  testWidgets(
    "the albums and timeline now live in Memories, and one game list instead of a link",
    (tester) async {
      await pump(tester);
      expect(find.text('Our photos'), findsNothing);
      expect(find.text('Our story'), findsNothing);
      expect(find.text('Play together'), findsNothing); // the old single card
      await done(tester);
    },
  );

  testWidgets(
    'three games are featured, today\'s three, each with what it is and how long',
    (tester) async {
      await pump(tester);
      final today = featuredGames(_day);
      expect(today, hasLength(3));
      for (final g in today) {
        expect(find.text(g.kind.title), findsOneWidget, reason: g.kind.title);
        expect(find.text(g.description), findsOneWidget);
      }
      final others = gameInfos.where((g) => !today.contains(g));
      for (final g in others) {
        expect(
          find.text(g.kind.title),
          findsNothing,
          reason: '${g.kind.title} is not featured today',
        );
      }
      await done(tester);
    },
  );

  testWidgets('tapping a featured game starts it with the partner', (
    tester,
  ) async {
    await pump(tester);
    final first = featuredGames(_day).first;
    await tester.tap(find.text(first.kind.title));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(games.events.single, startsWith('create ${first.kind.name}'));
    expect(analytics, ['game_started']);
    await done(tester);
  });

  testWidgets('"All games" opens the games screen', (tester) async {
    final router = await pump(tester);
    await tester.tap(find.text('All games'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      router.routerDelegate.currentConfiguration.last.matchedLocation,
      Routes.play,
    );
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets(
    'how many games are waiting for you shows next to Play Together',
    (tester) async {
      await pump(tester);
      expect(find.textContaining('waiting for you'), findsNothing);
      games.sessions.add([
        GameSession(
          id: 'g1',
          kind: GameKind.wyr,
          packId: 'wyr_v1',
          promptIds: const ['w01'],
          roundCount: 1,
          invitedBy: 'you',
          createdAt: DateTime.now(),
        ),
      ]);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('1 waiting for you'), findsOneWidget);
      await done(tester);
    },
  );

  testWidgets(
    'without an account, starting a game sends you to sign in instead of failing',
    (tester) async {
      final router = await pump(tester, paired: false);
      await tester.tap(find.text(featuredGames(_day).first.kind.title));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(games.events, isEmpty);
      expect(
        router.routerDelegate.currentConfiguration.last.matchedLocation,
        Routes.signIn,
      );
      await done(tester);
    },
  );
}
