import 'package:couple/app/router.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/features/calls/application/call_controller.dart';
import 'package:couple/features/calls/application/call_games.dart';
import 'package:couple/features/calls/application/call_media.dart';
import 'package:couple/features/calls/domain/call.dart';
import 'package:couple/features/calls/presentation/call_actions.dart';
import 'package:couple/features/calls/presentation/call_screen.dart';
import 'package:couple/core/widgets/gradient_button.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/play/application/draw_providers.dart';
import 'package:couple/features/play/application/game_providers.dart';
import 'package:couple/features/play/application/play_sync.dart';
import 'package:couple/features/play/domain/draw_models.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:couple/features/play/presentation/game_screen.dart';
import 'package:couple/features/play/presentation/play_hub_screen.dart';
import 'package:couple/features/play/presentation/widgets/draw_board.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../play/draw_fakes.dart';
import '../play/game_fakes.dart';
import 'call_fakes.dart';

final _now = DateTime(2026, 12, 18, 20);

GameSession _game(
  String id, {
  GameKind kind = GameKind.wyr,
  String by = 'you',
  List<String> prompts = const ['w01', 'w02', 'w03'],
  int? rounds,
  Map<String, int> progress = const {},
  Map<String, String> children = const {},
  String? partOf,
  int step = 0,
}) => GameSession(
  id: id,
  kind: kind,
  packId: kind == GameKind.date ? 'cozy_v1' : 'p',
  promptIds: prompts,
  roundCount: rounds ?? prompts.length,
  invitedBy: by,
  progress: progress,
  children: children,
  partOf: partOf,
  step: step,
  presence: {'me': _now, 'you': _now},
  createdAt: _now,
);

void main() {
  late FakeCallRepository calls;
  late List<FakeCallMedia> medias;
  late FakeGames games;
  late FakeDraw draw;
  late GoRouter router;
  late ProviderContainer container;

  Future<void> frames(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    Size phone = const Size(390, 844),
    String start = '/',
  }) async {
    tester.view.physicalSize = phone * 2;
    tester.view.devicePixelRatio = 2;
    tester.view.padding = const FakeViewPadding(top: 48);
    addTearDown(tester.view.reset);
    calls = FakeCallRepository();
    medias = [];
    games = FakeGames()..sessions.add(const []);
    draw = FakeDraw(() => _now);
    router = GoRouter(
      initialLocation: start,
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Consumer(
            builder: (context, ref, _) => Scaffold(
              body: Column(
                children: [
                  for (final t in CallType.values)
                    TextButton(
                      onPressed: () => startCallFromUi(context, ref, t),
                      child: Text(t.name),
                    ),
                ],
              ),
            ),
          ),
        ),
        GoRoute(path: Routes.call, builder: (_, _) => const CallScreen()),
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
            (ref) =>
                Stream.value(const AppUser(id: 'you', displayName: 'Sam Lee')),
          ),
          routerProvider.overrideWithValue(router),
          callRepositoryProvider.overrideWithValue(calls),
          callMediaFactoryProvider.overrideWithValue(() {
            final m = FakeCallMedia();
            medias.add(m);
            return m;
          }),
          keepScreenOnProvider.overrideWithValue((_) async {}),
          callNowProvider.overrideWithValue(() => _now),
          clockProvider.overrideWith((ref) => Stream.value(_now)),
          gameRepositoryProvider.overrideWithValue(games),
          drawRepositoryProvider.overrideWithValue(draw),
          drawNowProvider.overrideWithValue(() => _now),
          analyticsProvider.overrideWithValue(AppAnalytics((_, _) async {})),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            container = ProviderScope.containerOf(context);
            ref.watch(callNavigationProvider);
            return MaterialApp.router(
              routerConfig: router,
              theme: AppTheme.light(MoodTheme.forMood(Mood.loved)),
            );
          },
        ),
      ),
    );
    await frames(tester);
  }

  Future<void> connect(WidgetTester tester) async {
    calls.partnerAccepts('k1');
    await frames(tester);
    medias.last.emitLink(MediaLink.connected);
    await frames(tester);
    expect(container.read(callControllerProvider).phase, CallPhase.connected);
  }

  Future<void> callNow(WidgetTester tester, {String type = 'video'}) async {
    await tester.tap(find.text(type));
    await frames(tester);
    expect(find.byTooltip('Play'), findsNothing); // not before we're connected
    await connect(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  String path() =>
      router.routerDelegate.currentConfiguration.last.matchedLocation;
  void expectCallOn() {
    expect(path(), Routes.call);
    expect(container.read(callControllerProvider).phase, CallPhase.connected);
    expect(medias.single.closed, isFalse);
  }

  testWidgets('start a game and play it while the call goes on above it', (
    tester,
  ) async {
    await pumpApp(tester);
    await callNow(tester);
    await tester.tap(find.byTooltip('Play'));
    await frames(tester);
    expect(find.text('Play together'), findsOneWidget);
    expect(find.textContaining('Sam · '), findsOneWidget);
    games.sessions.add([
      _game('new1', by: 'me', prompts: const ['w01']),
    ]);
    // the panel under the call strip is short: bring the list up to the game cards
    await tester.drag(find.byType(PlayHubScreen), const Offset(0, -400));
    await frames(tester);
    await tester.tap(find.text('Would You Rather').first);
    await frames(tester);
    expect(games.events, ['create wyr 10']);
    expectCallOn();

    // The call keeps the top of the screen, the game has the rest.
    final game = tester.getRect(find.byType(GameScreen));
    expect(game.top, greaterThan(130));
    expect(game.bottom, 844);
    for (final b in ['Mute', 'Camera off', 'Back to the call', 'End']) {
      expect(tester.getRect(find.byTooltip(b)).bottom, lessThan(game.top));
    }

    await tester.tap(find.text('Travel anywhere tomorrow'));
    await tester.pump();
    await tester.tap(find.text('Lock in'));
    await frames(tester);
    expect(games.submitted, hasLength(1));
    await tester.tap(find.byTooltip('Mute'));
    await frames(tester);
    expect(medias.single.log, contains('mic false'));
    expectCallOn();
    await close(tester);
  });

  testWidgets('voice calls have games too', (tester) async {
    await pumpApp(tester);
    await callNow(tester, type: 'audio');
    await tester.tap(find.byTooltip('Play'));
    await frames(tester);
    expect(find.text('Play together'), findsOneWidget);
    expect(find.byTooltip('Camera off'), findsNothing);
    expectCallOn();
    await close(tester);
  });

  testWidgets(
    'the partner starts a game: Join opens the same one in the call',
    (tester) async {
      await pumpApp(tester);
      games.sessions.add([_game('old')]); // was already waiting before the call
      await callNow(tester);
      expect(find.textContaining('wants to play'), findsNothing);
      games.sessions.add([_game('g1'), _game('old')]);
      await frames(tester);
      expect(find.text('Sam wants to play Would You Rather'), findsOneWidget);
      await tester.tap(find.text('Join'));
      await frames(tester);
      expect(
        tester.widget<GameScreen>(find.byType(GameScreen)).sessionId,
        'g1',
      );
      expect(find.textContaining('wants to play'), findsNothing);
      expectCallOn();
      await close(tester);
    },
  );

  testWidgets(
    'an invite can be waved away, and reaches me inside another game',
    (tester) async {
      await pumpApp(tester);
      await callNow(tester);
      games.sessions.add([_game('g1')]);
      await frames(tester);
      await tester.tap(find.byTooltip('Not now'));
      await frames(tester);
      expect(find.textContaining('wants to play'), findsNothing);
      await tester.tap(find.byTooltip('Play'));
      await frames(tester);
      games.sessions.add([
        _game('g2', kind: GameKind.likely, prompts: const ['l01']),
        _game('g1'),
      ]);
      await frames(tester);
      expect(
        find.text('Sam wants to play Who Is More Likely To'),
        findsOneWidget,
      );
      await tester.tap(find.text('Join'));
      await frames(tester);
      expect(
        tester.widget<GameScreen>(find.byType(GameScreen)).sessionId,
        'g2',
      );
      expectCallOn();
      await close(tester);
    },
  );

  testWidgets(
    'the system back button steps back through the games, never out of the call',
    (tester) async {
      await pumpApp(tester);
      await callNow(tester);
      container.read(gameOpenerProvider)(
        'g1',
        () => fail('should be in the call'),
      );
      games.sessions.add([_game('g1')]);
      await frames(tester);
      expect(find.byType(GameScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await frames(tester);
      expect(find.byType(GameScreen), findsNothing);
      expect(find.text('Play together'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await frames(tester);
      expect(find.text('Play together'), findsNothing); // the video again
      expect(find.byTooltip('Flip'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await frames(tester);
      expectCallOn();
      await close(tester);
    },
  );

  testWidgets('a look at the full video does not lose the game', (
    tester,
  ) async {
    await pumpApp(tester);
    await callNow(tester);
    games.sessions.add([
      _game('g1', kind: GameKind.sentence, prompts: const ['s01']),
    ]);
    container.read(gameOpenerProvider)('g1', () {});
    await frames(tester);
    await tester.enterText(find.byType(TextField), 'your laugh');
    await tester.tap(find.byTooltip('Back to the call'));
    await frames(tester);
    expect(find.byType(GameScreen), findsNothing);
    await tester.tap(find.byTooltip('Play'));
    await frames(tester);
    expect(find.text('your laugh'), findsOneWidget);
    expectCallOn();
    await close(tester);
  });

  testWidgets('when the call ends mid-game, the game carries on full screen', (
    tester,
  ) async {
    await pumpApp(tester);
    await callNow(tester);
    games.sessions.add([_game('g1')]);
    container.read(gameOpenerProvider)('g1', () {});
    await frames(tester);
    await tester.tap(find.byTooltip('End'));
    await frames(tester);
    await tester.pump(callEndedLinger);
    await frames(tester);
    expect(path(), '/play/g1');
    expect(find.byType(CallScreen), findsNothing);
    expect(find.byType(GameScreen), findsOneWidget);
    router.pop();
    await frames(tester);
    expect(path(), '/');
    await close(tester);
  });

  testWidgets('without a game open, the end of the call goes back as before', (
    tester,
  ) async {
    await pumpApp(tester);
    await callNow(tester);
    await tester.tap(find.byTooltip('Play'));
    await frames(tester);
    await tester.tap(find.byTooltip('End'));
    await frames(tester);
    await tester.pump(callEndedLinger);
    await frames(tester);
    expect(path(), '/');
    await close(tester);
  });

  testWidgets('outside a call, a game opens the normal way', (tester) async {
    await pumpApp(tester);
    var normal = 0;
    container.read(gameOpenerProvider)('g1', () => normal++);
    expect(normal, 1);
    expect(container.read(callGameRequestProvider), isNull);
    await close(tester);
  });

  testWidgets(
    'a date night: calling from it continues it inside the call, and its games lead back to it',
    (tester) async {
      await pumpApp(tester, start: '/play/d1');
      games.sessions.add([
        _game('d1', kind: GameKind.date, prompts: const [], rounds: 6, step: 1),
        _game('child1', partOf: 'd1'),
      ]);
      await frames(tester);
      await tester.tap(find.byTooltip('Start a video call'));
      await frames(tester);
      await connect(tester);
      expectCallOn();
      expect(find.text('Cozy night in'), findsOneWidget);
      expect(find.byTooltip('Start a video call'), findsNothing);
      await tester.ensureVisible(find.text('Start'));
      await frames(tester);
      await tester.tap(find.text('Start'));
      await frames(tester);
      expect(find.text('Part of your date night'), findsOneWidget);
      expectCallOn();
      await tester.tap(find.text('Back to the date'));
      await frames(tester);
      // the date's own list (it is scrolled, so its title is above the part on screen)
      expect(find.text('End the date'), findsOneWidget);
      expect(find.text('Part of your date night'), findsNothing);
      // The same date is right under the call: ending doesn't stack a second one.
      await tester.tap(find.byTooltip('End'));
      await frames(tester);
      await tester.pump(callEndedLinger);
      await frames(tester);
      expect(path(), '/play/d1');
      expect(
        router.routerDelegate.currentConfiguration.matches.where(
          (m) => m.matchedLocation == '/play/d1',
        ),
        hasLength(1),
      );
      await close(tester);
    },
  );

  for (final iDraw in [true, false]) {
    testWidgets(
      'Draw & Guess fits under the video on a small phone (${iDraw ? 'drawing' : 'guessing, keyboard open'})',
      (tester) async {
        await pumpApp(tester, phone: const Size(360, 640));
        await callNow(tester);
        games.sessions.add([
          _game(
            'g1',
            kind: GameKind.draw,
            by: iDraw ? 'me' : 'you',
            prompts: const [],
            rounds: 2,
          ),
        ]);
        draw.setRounds([
          DrawRound(id: '0', drawerId: iDraw ? 'me' : 'you', startedAt: _now),
        ]);
        draw.wordFor(0).add('a cat');
        container.read(gameOpenerProvider)('g1', () {});
        await frames(tester);
        if (iDraw) {
          final board = tester.getRect(find.byType(DrawBoard));
          expect(board.width, greaterThan(120));
          final finger = await tester.startGesture(board.center);
          await finger.moveBy(const Offset(20, 20));
          await finger.up();
          await frames(tester);
          expect(draw.savedStrokes, hasLength(1));
        } else {
          tester.view.viewInsets = const FakeViewPadding(bottom: 520);
          await frames(tester);
          await tester.enterText(find.byType(TextField), 'cat');
          await tester.tap(find.byTooltip('Send guess'));
          await frames(tester);
          expect(draw.guessesSent, ['cat']);
        }
        expect(tester.takeException(), isNull);
        expectCallOn();
        await close(tester);
      },
    );
  }

  group('play in sync', () {
    GameSession wyr({Map<String, int> progress = const {}}) =>
        _game('g1', progress: progress);

    /// In a call, in the game, my pick of round 1 is locked in and my partner's is not.
    Future<void> lockedInAlone(WidgetTester tester) async {
      await pumpApp(tester);
      await callNow(tester);
      games.sessions.add([wyr()]);
      container.read(gameOpenerProvider)('g1', () {});
      await frames(tester);
      await tester.tap(find.text('Travel anywhere tomorrow'));
      await tester.pump();
      await tester.tap(find.text('Lock in'));
      await frames(tester);
      games.sessions.add([
        wyr(progress: const {'me': 1}),
      ]);
      games.setPick('g1', 0, 'me', 0);
      await frames(tester);
    }

    testWidgets(
      'on in a call: the next round waits for Sam, and goes on when Sam has answered',
      (tester) async {
        await lockedInAlone(tester);
        expect(find.text('Waiting for Sam…'), findsOneWidget);
        expect(find.text('Next round'), findsNothing);
        // the button is dimmed and does nothing
        expect(
          tester
              .widget<GradientButton>(
                find.widgetWithText(GradientButton, 'Waiting for Sam\u2026'),
              )
              .onPressed,
          isNull,
        );
        await tester.tap(find.text('Waiting for Sam\u2026'));
        await frames(tester);
        expect(find.text('ROUND 2 OF 3'), findsNothing);

        games.setPick('g1', 0, 'you', 1);
        await frames(tester);
        expect(find.text('Waiting for Sam…'), findsNothing);
        expect(find.text('Next round'), findsOneWidget);
        await tester.tap(find.text('Next round'));
        await frames(tester);
        expect(find.text('ROUND 2 OF 3'), findsOneWidget);
        expectCallOn();
        await close(tester);
      },
    );

    testWidgets('"Don\'t wait" carries on alone, for that round only', (
      tester,
    ) async {
      await lockedInAlone(tester);
      await tester.tap(find.text("Don't wait"));
      await frames(tester);
      expect(find.text('Next round'), findsOneWidget);
      await tester.tap(find.text('Next round'));
      await frames(tester);
      expect(find.text('ROUND 2 OF 3'), findsOneWidget);
      // the next round waits again
      await tester.tap(find.text('Always have to sing instead of speaking'));
      await tester.pump();
      await tester.tap(find.text('Lock in'));
      await frames(tester);
      games.sessions.add([
        wyr(progress: const {'me': 2}),
      ]);
      games.setPick('g1', 1, 'me', 0);
      await frames(tester);
      expect(find.text('Waiting for Sam…'), findsOneWidget);
      await close(tester);
    });

    testWidgets(
      'the switch on the games list turns it off, and then nobody is waited for',
      (tester) async {
        await pumpApp(tester);
        await callNow(tester);
        await tester.tap(find.byTooltip('Play'));
        await frames(tester);
        expect(find.text('Play in sync'), findsOneWidget);
        expect(
          find.text('Each round waits for Sam, so you answer together.'),
          findsOneWidget,
        );
        await tester.tap(find.byType(Switch));
        await frames(tester);
        expect(
          find.text('Go at your own pace; Sam can catch up.'),
          findsOneWidget,
        );

        games.sessions.add([wyr()]);
        container.read(gameOpenerProvider)('g1', () {});
        await frames(tester);
        await tester.tap(find.text('Travel anywhere tomorrow'));
        await tester.pump();
        await tester.tap(find.text('Lock in'));
        await frames(tester);
        games.sessions.add([
          wyr(progress: const {'me': 1}),
        ]);
        games.setPick('g1', 0, 'me', 0);
        await frames(tester);
        expect(find.text('Waiting for Sam…'), findsNothing);
        expect(find.text('Next round'), findsOneWidget);
        await close(tester);
      },
    );

    testWidgets(
      'outside a call there is no switch and nobody is ever waited for',
      (tester) async {
        await pumpApp(tester, start: '/play');
        await frames(tester);
        expect(find.text('Play in sync'), findsNothing);
        games.sessions.add([wyr()]);
        router.push('/play/g1');
        await frames(tester);
        await tester.tap(find.text('Travel anywhere tomorrow'));
        await tester.pump();
        await tester.tap(find.text('Lock in'));
        await frames(tester);
        games.sessions.add([
          wyr(progress: const {'me': 1}),
        ]);
        games.setPick('g1', 0, 'me', 0);
        await frames(tester);
        expect(find.text('Waiting for Sam…'), findsNothing);
        expect(find.text('Next round'), findsOneWidget);
        await close(tester);
      },
    );

    test('the rule, in one place', () {
      bool wait({
        bool inCall = true,
        bool sync = true,
        bool answered = false,
        bool dontWait = false,
      }) => mustWaitForPartner(
        inCall: inCall,
        sync: sync,
        partnerAnswered: answered,
        dontWait: dontWait,
      );
      expect(wait(), isTrue);
      expect(wait(inCall: false), isFalse);
      expect(wait(sync: false), isFalse);
      expect(wait(answered: true), isFalse);
      expect(wait(dontWait: true), isFalse);
    });
  });
}
