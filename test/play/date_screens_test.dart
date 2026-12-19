import 'package:couple/app/router.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/play/application/draw_providers.dart';
import 'package:couple/features/play/application/game_providers.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:couple/features/play/presentation/game_screen.dart';
import 'package:couple/features/play/presentation/play_hub_screen.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:couple/features/timeline/application/timeline_providers.dart';
import 'package:couple/features/timeline/data/timeline_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'draw_fakes.dart';
import 'game_fakes.dart';

class _FakeTimeline implements TimelineRepository {
  final added = <String>[];
  bool fail = false;

  @override
  Future<void> add(
    String coupleId,
    String uid, {
    required String title,
    required DateTime date,
    String? note,
    String? photoUrl,
  }) async {
    if (fail) throw StateError('PERMISSION_DENIED');
    added.add(title);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _now = DateTime.utc(2026, 12, 18, 20);

GameSession _date({
  int step = 0,
  Map<String, String> children = const {},
  DateTime? finishedAt,
  GameStatus status = GameStatus.open,
  String theme = 'cozy_v1',
  Map<String, DateTime>? presence,
}) => GameSession(
  id: 'd1',
  kind: GameKind.date,
  packId: theme,
  roundCount: 6,
  invitedBy: 'you',
  step: step,
  children: children,
  finishedAt: finishedAt,
  status: status,
  createdAt: _now.subtract(const Duration(minutes: 5)),
  presence: presence ?? {'me': _now, 'you': _now},
);

GameSession _child(
  String id, {
  GameKind kind = GameKind.wyr,
  List<String> prompts = const ['w01', 'w04', 'w09'],
  Map<String, int> progress = const {},
}) => GameSession(
  id: id,
  kind: kind,
  packId: 'wyr_v1',
  promptIds: prompts,
  roundCount: prompts.length,
  invitedBy: 'you',
  progress: progress,
  partOf: 'd1',
  createdAt: _now.subtract(const Duration(minutes: 1)),
);

void main() {
  late FakeGames games;
  late FakeDraw draw;
  late _FakeTimeline timeline;
  late List<(String, Map<String, Object>?)> analytics;

  setUp(() {
    games = FakeGames();
    draw = FakeDraw(() => _now);
    timeline = _FakeTimeline();
    analytics = [];
  });

  Future<void> pump(WidgetTester tester, String start) async {
    tester.view.physicalSize = const Size(780, 4600);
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
          path: Routes.play,
          builder: (_, _) => const PlayHubScreen(),
          routes: [
            GoRoute(
              path: ':id',
              builder: (_, s) => GameScreen(sessionId: s.pathParameters['id']!),
            ),
          ],
        ),
      ],
    );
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
          gameRepositoryProvider.overrideWithValue(games),
          drawRepositoryProvider.overrideWithValue(draw),
          timelineRepositoryProvider.overrideWithValue(timeline),
          clockProvider.overrideWith((ref) => Stream.value(_now)),
          analyticsProvider.overrideWithValue(
            AppAnalytics((n, p) async => analytics.add((n, p))),
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.light(MoodTheme.forMood(Mood.loved)),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 1));
  }

  List<String> names() => [for (final e in analytics) e.$1];

  group('starting one', () {
    testWidgets('the hub offers a date night; a theme starts it and opens it', (
      tester,
    ) async {
      await pump(tester, Routes.play);
      games.sessions.add(const []);
      await settle(tester);
      await tester.tap(find.text('Virtual Date Night'));
      await settle(tester);
      expect(find.text('Pick your date night'), findsOneWidget);
      for (final t in [
        'Cozy night in',
        'Around the world',
        'Throwback to us',
        'Big dreams',
      ]) {
        expect(find.text(t), findsOneWidget);
      }
      expect(find.text('6 steps · about 42 minutes'), findsNWidgets(4));
      await tester.tap(find.text('Around the world'));
      await settle(tester);
      expect(games.events, ['date world_v1 6']);
      expect(analytics.single.$1, 'date_started');
      expect(analytics.single.$2, {'theme': 'world_v1'});
    });

    testWidgets("a date's own games are not listed in the hub", (tester) async {
      await pump(tester, Routes.play);
      games.sessions.add([_date(), _child('c1')]);
      await settle(tester);
      expect(find.text('YOUR TURN'), findsOneWidget);
      // once in the date-night card and once for the date in progress, never for its game
      expect(find.text('Virtual Date Night'), findsNWidgets(2));
      expect(
        find.text('Would You Rather'),
        findsOneWidget,
      ); // only the "start a game" card
    });
  });

  group('the steps', () {
    testWidgets('an activity: what to do, and Done moves on', (tester) async {
      await pump(tester, '${Routes.play}/d1');
      games.sessions.add([_date()]);
      await settle(tester);
      expect(find.text('Cozy night in'), findsOneWidget);
      expect(find.text('STEP 1 OF 6'), findsOneWidget);
      expect(find.text('Set the scene'), findsWidgets);
      expect(find.textContaining('Make a warm drink'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await settle(tester);
      expect(games.events, ['advance d1 0']);
    });

    testWidgets('a game step starts its game and opens it, inside the date', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/d1');
      games.sessions.add([_date(step: 1), _child('child1')]);
      await settle(tester);
      expect(find.text('Would You Rather · 3 rounds'), findsOneWidget);
      await tester.tap(find.text('Start'));
      await settle(tester);
      expect(games.events, ['step d1 1 wyr w01,w04,w09 3']);
      expect(find.text('Part of your date night'), findsOneWidget);
      expect(find.text('Would you rather…'), findsOneWidget);
    });

    testWidgets('while its game is on: open it, or skip the step', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/d1');
      games.sessions.add([
        _date(step: 1, children: {'1': 'c1'}),
        _child('c1'),
      ]);
      await settle(tester);
      expect(
        find.text('In progress. Open it to play your part.'),
        findsOneWidget,
      );
      expect(find.text('Open the game'), findsOneWidget);
      await tester.tap(find.text('Skip this step'));
      await settle(tester);
      expect(games.events, ['advance d1 1']);
    });

    testWidgets('when its game is over: on to the next step', (tester) async {
      await pump(tester, '${Routes.play}/d1');
      games.sessions.add([
        _date(step: 1, children: {'1': 'c1'}),
        _child('c1', progress: const {'me': 3, 'you': 3}),
      ]);
      await settle(tester);
      expect(find.text('Done! Ready when you are.'), findsOneWidget);
      await tester.tap(find.text('Next step'));
      await settle(tester);
      expect(games.events, ['advance d1 1']);
    });

    testWidgets('the Draw & Guess step says it needs both of you', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/d1');
      games.sessions.add([_date(step: 3)]);
      await settle(tester);
      expect(
        find.text('Draw & Guess · 2 rounds, live: you both need to be here.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'the steps list shows what is done, what is now and what is next',
      (tester) async {
        await pump(tester, '${Routes.play}/d1');
        games.sessions.add([_date(step: 2)]);
        await settle(tester);
        expect(
          find.bySemanticsLabel('Step 1, Set the scene, done'),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel('Step 3, How well do you know me?, now'),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel('Step 6, Before you go, coming up'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'the last step finishes the date, and that is logged by theme',
      (tester) async {
        await pump(tester, '${Routes.play}/d1');
        games.sessions.add([
          _date(step: 5, children: {'5': 'c5'}),
          _child(
            'c5',
            kind: GameKind.sentence,
            prompts: const ['x01'],
            progress: const {'me': 1, 'you': 1},
          ),
        ]);
        await settle(tester);
        await tester.tap(find.text('Finish the date'));
        await settle(tester);
        expect(games.events, ['advance d1 5 finish']);
        expect(analytics.single.$1, 'date_completed');
        expect(analytics.single.$2, {'theme': 'cozy_v1'});
      },
    );

    testWidgets('a failed step says so kindly', (tester) async {
      await pump(tester, '${Routes.play}/d1');
      games.sessions.add([_date()]);
      await settle(tester);
      games.failNext = StateError('PERMISSION_DENIED');
      await tester.tap(find.text('Done'));
      await settle(tester);
      expect(find.textContaining("Couldn't move on"), findsOneWidget);
      expect(find.textContaining('PERMISSION'), findsNothing);
    });
  });

  group('together', () {
    testWidgets(
      'it shows whether the partner is in the date, and offers a call',
      (tester) async {
        await pump(tester, '${Routes.play}/d1');
        games.sessions.add([_date()]);
        await settle(tester);
        expect(find.text('Sara is here'), findsOneWidget);
        expect(find.byTooltip('Start a video call'), findsOneWidget);
        expect(draw.presenceStamps, greaterThanOrEqualTo(1));
      },
    );

    testWidgets('a partner who is not in it', (tester) async {
      await pump(tester, '${Routes.play}/d1');
      games.sessions.add([
        _date(presence: {'me': _now}),
      ]);
      await settle(tester);
      expect(find.text("Sara isn't here right now"), findsOneWidget);
    });

    testWidgets('offline, it says so instead of guessing about the partner', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/d1');
      games.sessions.add([_date()]);
      games.fromCache.add(true);
      await settle(tester);
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(find.text("You're offline. Reconnecting…"), findsOneWidget);
      expect(find.text("Can't tell if Sara is here"), findsOneWidget);
    });

    testWidgets("a step's game leads back to the date", (tester) async {
      await pump(tester, '${Routes.play}/c1');
      games.sessions.add([
        _date(step: 1, children: {'1': 'c1'}),
        _child('c1'),
      ]);
      await settle(tester);
      await tester.tap(find.text('Back to the date'));
      await settle(tester);
      expect(find.text('Cozy night in'), findsOneWidget);
    });
  });

  group('the end', () {
    testWidgets(
      'a finished date can be added to the timeline, once, only when asked',
      (tester) async {
        await pump(tester, '${Routes.play}/d1');
        games.sessions.add([_date(step: 6, finishedAt: _now)]);
        await settle(tester);
        expect(find.text('What a night'), findsOneWidget);
        expect(timeline.added, isEmpty);
        await tester.tap(find.text('Add to our timeline'));
        await settle(tester);
        expect(timeline.added, ['Date night: Cozy night in']);
        expect(find.text('Added to your timeline'), findsOneWidget);
        expect(find.text('Add to our timeline'), findsNothing);
      },
    );

    testWidgets('a failed save says so and can be tried again', (tester) async {
      await pump(tester, '${Routes.play}/d1');
      games.sessions.add([_date(step: 6, finishedAt: _now)]);
      await settle(tester);
      timeline.fail = true;
      await tester.tap(find.text('Add to our timeline'));
      await settle(tester);
      expect(
        find.textContaining("Couldn't add it to your timeline"),
        findsOneWidget,
      );
      expect(find.text('Add to our timeline'), findsOneWidget);
    });

    testWidgets('ending a date early is one tap and is logged', (tester) async {
      await pump(tester, '${Routes.play}/d1');
      games.sessions.add([_date(step: 2)]);
      await settle(tester);
      await tester.tap(find.text('End the date'));
      await settle(tester);
      expect(games.events, ['end d1']);
      expect(names(), ['game_abandoned']);
    });

    testWidgets('an ended date says so', (tester) async {
      await pump(tester, '${Routes.play}/d1');
      games.sessions.add([_date(status: GameStatus.ended)]);
      await settle(tester);
      expect(find.text('This date night was ended'), findsOneWidget);
    });

    testWidgets('a theme this version does not know asks for an update', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/d1');
      games.sessions.add([_date(theme: 'future_v9')]);
      await settle(tester);
      expect(find.text('Update to open this date'), findsOneWidget);
    });
  });
}
