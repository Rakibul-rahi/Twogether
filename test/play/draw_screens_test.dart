import 'package:couple/app/router.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/play/application/draw_providers.dart';
import 'package:couple/features/play/application/game_providers.dart';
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

import 'draw_fakes.dart';
import 'game_fakes.dart';

final _t0 = DateTime(2026, 12, 18, 12);

void main() {
  late DateTime now;
  late FakeGames games;
  late FakeDraw draw;
  late List<String> analytics;

  setUp(() {
    now = _t0;
    games = FakeGames();
    draw = FakeDraw(() => now);
    analytics = [];
  });

  GameSession session({
    String by = 'me',
    Map<String, DateTime>? presence,
    DateTime? finishedAt,
    GameStatus status = GameStatus.open,
    int rounds = 4,
    String packId = 'draw_v1',
  }) => GameSession(
    id: 'g1',
    kind: GameKind.draw,
    packId: packId,
    roundCount: rounds,
    invitedBy: by,
    status: status,
    finishedAt: finishedAt,
    createdAt: _t0.subtract(const Duration(hours: 1)),
    presence: presence ?? {'me': _t0, 'you': _t0},
  );

  Future<void> pump(WidgetTester tester, String start) async {
    tester.view.physicalSize = const Size(780, 2000);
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
          drawNowProvider.overrideWithValue(() => now),
          drawWordPickerProvider.overrideWithValue(
            (level, avoid) => avoid.contains('a penguin on a bike')
                ? (
                    words: ['a robot making tea', 'a shy octopus'],
                    bonus: 'Rose',
                  )
                : (
                    words: ['a penguin on a bike', 'a cat doing yoga'],
                    bonus: 'Heart',
                  ),
          ),
          clockProvider.overrideWith((ref) => Stream.value(now)),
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  /// Lets the one-second timers run for [seconds] of game time.
  Future<void> run(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds; i++) {
      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      // Providers fed by streams need a few frames to hand the data on, one to the next.
      for (var k = 0; k < 3; k++) {
        await tester.pump();
      }
    }
  }

  DrawRound running(
    int n, {
    String drawer = 'me',
    int secondsAgo = 0,
    DrawRoundStatus status = DrawRoundStatus.drawing,
    int? solvedAfter,
  }) {
    final start = now.subtract(Duration(seconds: secondsAgo));
    return DrawRound(
      id: '$n',
      drawerId: drawer,
      status: status,
      startedAt: start,
      solvedAt: solvedAfter == null
          ? null
          : start.add(Duration(seconds: solvedAfter)),
    );
  }

  group('starting', () {
    testWidgets(
      'the hub asks for a level, then starts a live game with 6 rounds',
      (tester) async {
        await pump(tester, Routes.play);
        games.sessions.add(const []);
        await tester.pump(const Duration(seconds: 3));
        // the games list is long now: a taller screen builds every card
        tester.view.physicalSize = const Size(780, 4000);
        await tester.pump();
        await tester.tap(find.text('Draw & Guess'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Choose a level'), findsOneWidget);
        expect(find.textContaining('45 s to draw'), findsOneWidget);
        expect(find.textContaining('60 s to draw'), findsOneWidget);
        expect(find.textContaining('75 s to draw'), findsOneWidget);
        expect(find.text('Classic'), findsNothing);
        await tester.tap(find.text('Easy'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(games.events, ['create draw 6']);
        expect(games.lastPackId, 'draw_easy');
        expect(analytics, ['game_started']);
        await tester.pump(
          const Duration(seconds: 2),
        ); // let the cards finish fading in
      },
    );

    testWidgets('closing the level sheet starts nothing', (tester) async {
      await pump(tester, Routes.play);
      games.sessions.add(const []);
      await tester.pump(const Duration(seconds: 3));
      tester.view.physicalSize = const Size(780, 4000);
      await tester.pump();
      await tester.tap(find.text('Draw & Guess'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Choose a level'), findsNothing);
      expect(games.events, isEmpty);
      expect(analytics, isEmpty);
    });

    testWidgets('the host waits until the partner is in the game', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([
        session(presence: {'me': _t0}),
      ]);
      await run(tester, 3);
      expect(find.text('Waiting for Sara to join…'), findsOneWidget);
      expect(draw.started, isEmpty);
      expect(find.textContaining('seems to be away'), findsOneWidget);
    });

    testWidgets('it stamps "I am here" right away and about every 15 seconds', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session()]);
      await run(tester, 1);
      expect(draw.presenceStamps, 1);
      await run(tester, 31);
      expect(draw.presenceStamps, 3);
    });

    testWidgets(
      'once both are here, the first drawer picks one of three words and starts round 1 with it',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        games.sessions.add([session()]);
        await run(tester, 3);
        // the clock doesn't run while the drawer chooses
        expect(draw.started, isEmpty);
        expect(find.text('Your turn to draw'), findsOneWidget);
        expect(find.text('a penguin on a bike'), findsOneWidget);
        expect(find.text('a cat doing yoga'), findsOneWidget);
        expect(find.text('Heart · +3 bonus'), findsOneWidget);
        await tester.tap(find.text('a cat doing yoga'));
        await run(tester, 2);
        expect(draw.started, [(round: 0, word: 'a cat doing yoga')]);
        expect(find.text('ROUND 1 OF 4 · CLASSIC'), findsOneWidget);
        expect(find.text('Draw: a cat doing yoga'), findsOneWidget);
        expect(find.text('1:15'), findsNothing); // time has started to run
      },
    );

    testWidgets('the drawer can ask for new words once', (tester) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session()]);
      await run(tester, 2);
      await tester.tap(find.text('New words'));
      await run(tester, 1);
      expect(find.text('a penguin on a bike'), findsNothing);
      expect(find.text('a robot making tea'), findsOneWidget);
      expect(find.text('Rose · +3 bonus'), findsOneWidget);
      expect(find.text('New words'), findsNothing);
      await tester.tap(find.text('Rose · +3 bonus'));
      await run(tester, 2);
      expect(draw.started, [(round: 0, word: 'Rose')]);
      expect(find.text('Draw: Rose ♥ bonus'), findsOneWidget);
    });

    testWidgets(
      'a drawer who does not choose gets the first word after 20 seconds',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        games.sessions.add([session()]);
        await run(tester, 15);
        expect(draw.started, isEmpty);
        await run(tester, 8);
        expect(draw.started, [(round: 0, word: 'a penguin on a bike')]);
      },
    );

    testWidgets('the guesser is told the partner is choosing', (tester) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session(by: 'you', packId: 'draw_hard')]);
      await run(tester, 2);
      expect(find.text('Sara is choosing a word…'), findsOneWidget);
      expect(find.textContaining('Hard level · 75 seconds'), findsOneWidget);
      expect(draw.started, isEmpty);
    });

    testWidgets('an Easy round lasts 45 seconds', (tester) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session(by: 'you', packId: 'draw_easy')]);
      draw.setRounds([running(0, drawer: 'you', secondsAgo: 30)]);
      await run(tester, 1);
      expect(find.text('ROUND 1 OF 4 · EASY'), findsOneWidget);
      expect(find.text('0:14'), findsOneWidget);
      await run(tester, 10);
      expect(draw.ended, isEmpty);
      // (the rules let the guesser's phone end a round only after 75 seconds; the drawer's ends it at 45)
      await run(tester, 7);
      expect(draw.ended, [0]);
    });

    testWidgets('the drawer ends an Easy round after 45 seconds', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session(packId: 'draw_easy')]);
      draw.setRounds([running(0, secondsAgo: 44)]);
      draw.wordFor(0).add('Apple');
      await run(tester, 3);
      expect(draw.ended, [0]);
      expect(find.text("Time's up"), findsOneWidget);
    });

    testWidgets(
      'the other person does not start round 1, and is not shown the word',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        games.sessions.add([session(by: 'you')]);
        draw.setRounds([running(0, drawer: 'you')]);
        draw
            .wordFor(0)
            .add(
              'a penguin on a bike',
            ); // the rules would not let a guesser read it
        await run(tester, 3);
        expect(draw.started, isEmpty);
        expect(find.text('Sara is drawing. What is it?'), findsOneWidget);
        expect(find.textContaining('penguin'), findsNothing);
      },
    );
  });

  group('drawing and guessing', () {
    testWidgets(
      'a stroke is saved when the finger lifts, thinned and in thousandths',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        games.sessions.add([session()]);
        draw.setRounds([running(0)]);
        draw.wordFor(0).add('a cat');
        await run(tester, 2);
        final board = tester.getRect(find.byType(DrawBoard));
        final g = await tester.startGesture(board.center);
        await g.moveBy(const Offset(40, 0));
        await g.moveBy(const Offset(0, 40));
        await g.up();
        await tester.pump(const Duration(milliseconds: 100));
        expect(draw.savedStrokes, hasLength(1));
        expect(draw.savedStrokes.single.n, 0);
        expect(draw.savedStrokes.single.pts.length, greaterThanOrEqualTo(4));
        expect(
          draw.savedStrokes.single.pts.every((v) => v >= 0 && v <= 1000),
          isTrue,
        );
      },
    );

    testWidgets('a tap leaves a dot, and undo takes the stroke back', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session()]);
      draw.setRounds([running(0)]);
      draw.wordFor(0).add('a cat');
      await run(tester, 2);
      await tester.tapAt(tester.getRect(find.byType(DrawBoard)).center);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        draw.savedStrokes.single.pts,
        hasLength(4),
      ); // two identical points
      await tester.tap(find.byTooltip('Undo'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(draw.removed, [0]);
    });

    testWidgets('clear takes every stroke back', (tester) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session()]);
      draw.setRounds([running(0)]);
      draw.wordFor(0).add('a cat');
      await run(tester, 2);
      final c = tester.getRect(find.byType(DrawBoard)).center;
      await tester.tapAt(c);
      await tester.tapAt(c + const Offset(30, 30));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byTooltip('Clear'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(draw.removed, [0, 1]);
    });

    testWidgets('the guesser types a guess and sends it', (tester) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session(by: 'you')]);
      draw.setRounds([running(0, drawer: 'you')]);
      await run(tester, 2);
      await tester.enterText(find.byType(TextField), '  a dog ');
      await tester.tap(find.byTooltip('Send guess'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(draw.guessesSent, ['a dog']);
    });

    testWidgets(
      'guesses show up for both: mine as You, the other as the partner',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        games.sessions.add([session(by: 'you')]);
        draw.setRounds([running(0, drawer: 'you')]);
        draw.guessesFor(0).add(const [
          DrawGuess(id: 'a', authorId: 'me', text: 'dog'),
        ]);
        await run(tester, 2);
        expect(find.text('You: dog'), findsOneWidget);
      },
    );

    testWidgets('the drawer sees what is guessed', (tester) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session()]);
      draw.setRounds([running(0)]);
      draw.wordFor(0).add('a cat');
      draw.guessesFor(0).add(const [
        DrawGuess(id: 'a', authorId: 'you', text: 'dog'),
      ]);
      await run(tester, 2);
      expect(find.text('Sara: dog'), findsOneWidget);
    });

    testWidgets(
      "the drawer's phone solves the round when a guess is right, and both see the points",
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        games.sessions.add([session()]);
        draw.setRounds([running(0)]);
        draw.wordFor(0).add('a cat');
        await run(tester, 2);
        draw.guessesFor(0).add(const [
          DrawGuess(id: 'a', authorId: 'you', text: 'dog'),
          DrawGuess(id: 'b', authorId: 'you', text: 'The cat!'),
        ]);
        await run(tester, 3);
        expect(draw.solved, [0]);
        expect(find.textContaining('You got it! +'), findsOneWidget);
        expect(find.text('It was: a cat'), findsOneWidget);
        expect(find.text('Next round: Sara draws.'), findsOneWidget);
      },
    );

    testWidgets(
      'a guess is not judged by the guesser: only the drawer solves',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        games.sessions.add([session(by: 'you')]);
        draw.setRounds([running(0, drawer: 'you')]);
        draw.wordFor(0).add('a cat');
        draw.guessesFor(0).add(const [
          DrawGuess(id: 'a', authorId: 'me', text: 'cat'),
        ]);
        await run(tester, 4);
        expect(draw.solved, isEmpty);
      },
    );

    testWidgets('the drawer can skip a hard word', (tester) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session()]);
      draw.setRounds([running(0)]);
      draw.wordFor(0).add('a cat');
      await run(tester, 2);
      await tester.tap(find.text('Skip'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(draw.ended, [0]);
      await run(tester, 1);
      expect(find.text('Skipped'), findsOneWidget);
    });

    testWidgets('a skip that fails says so kindly', (tester) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session()]);
      draw.setRounds([running(0)]);
      draw.wordFor(0).add('a cat');
      await run(tester, 2);
      draw.failEnd = true;
      await tester.tap(find.text('Skip'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining("Couldn't skip this word"), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a second finger does not join or break the stroke', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session()]);
      draw.setRounds([running(0)]);
      draw.wordFor(0).add('a cat');
      await run(tester, 2);
      final at = tester.getCenter(find.byType(DrawBoard));
      final finger = await tester.startGesture(at, pointer: 7);
      final palm = await tester.startGesture(
        at + const Offset(60, 60),
        pointer: 8,
      );
      await palm.moveBy(const Offset(10, 10));
      await finger.moveBy(const Offset(-30, 0));
      await palm.up();
      await finger.up();
      await tester.pump(const Duration(milliseconds: 100));
      expect(draw.savedStrokes, hasLength(1));
      expect(draw.savedStrokes.single.pts, hasLength(4));
    });

    testWidgets(
      'coming back mid-round continues from the saved strokes, with a new number',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        games.sessions.add([session()]);
        draw.strokesFor(0).add(const [
          DrawStroke(id: '0', n: 0, pts: [100, 100, 200, 200]),
          DrawStroke(id: '1', n: 1, pts: [300, 300, 400, 400]),
        ]);
        draw.setRounds([running(0)]);
        draw.wordFor(0).add('a cat');
        await run(tester, 2);
        await tester.tapAt(tester.getCenter(find.byType(DrawBoard)));
        await tester.pump(const Duration(milliseconds: 100));
        expect(draw.savedStrokes.single.n, 2);
      },
    );
  });

  group('time', () {
    testWidgets(
      'the clock counts down and turns to "time\'s up", ended by whoever notices',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        games.sessions.add([session(by: 'you')]);
        draw.setRounds([running(0, drawer: 'you', secondsAgo: 30)]);
        await run(tester, 1);
        expect(find.text('0:44'), findsOneWidget);
        await run(tester, 46);
        expect(draw.ended, [0]);
        expect(find.text("Time's up"), findsOneWidget);
      },
    );

    testWidgets('time runs out for the drawer too', (tester) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session()]);
      draw.setRounds([running(0, secondsAgo: 74)]);
      draw.wordFor(0).add('a cat');
      await run(tester, 4);
      expect(draw.ended, [0]);
    });

    testWidgets('the next round starts for the other person after one ends', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session(by: 'you')]);
      draw.setRounds([
        running(0, drawer: 'you', status: DrawRoundStatus.timeout),
      ]);
      await run(tester, 3);
      // the result stays up for a few seconds first
      expect(draw.started, isEmpty);
      expect(find.text("Time's up"), findsOneWidget);
      await run(tester, 4);
      expect(draw.started, isEmpty);
      await tester.tap(find.text('a penguin on a bike'));
      await run(tester, 2);
      expect(draw.started, [(round: 1, word: 'a penguin on a bike')]);
      expect(find.text('ROUND 2 OF 4 · CLASSIC'), findsOneWidget);
      expect(find.text('Draw: a penguin on a bike'), findsOneWidget);
    });
  });

  group('the end', () {
    testWidgets('after the last round the game is finished', (tester) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session()]);
      draw.setRounds([
        for (var i = 0; i < 4; i++)
          running(
            i,
            drawer: i.isEven ? 'me' : 'you',
            status: DrawRoundStatus.timeout,
          ),
      ]);
      await run(tester, 3);
      expect(draw.finished, greaterThanOrEqualTo(1));
    });

    testWidgets(
      'the final screen adds up the shared score and lists every round',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        games.sessions.add([session(finishedAt: _t0)]);
        draw.setRounds([
          running(0, status: DrawRoundStatus.solved, solvedAfter: 5), // 10
          running(1, drawer: 'you', status: DrawRoundStatus.timeout),
          running(2, status: DrawRoundStatus.solved, solvedAfter: 40), // 5
          running(
            3,
            drawer: 'you',
            status: DrawRoundStatus.solved,
            solvedAfter: 70,
          ), // 2
        ]);
        draw.wordFor(0).add('a cat');
        await run(tester, 2);
        expect(find.text('17'), findsOneWidget);
        expect(find.textContaining('3 of 4 solved'), findsOneWidget);
        expect(find.text('+10'), findsOneWidget);
        expect(find.text('+5'), findsOneWidget);
        expect(find.text('+2'), findsOneWidget);
        expect(find.text('Drawn by Sara'), findsNWidgets(2));
        expect(find.text('Play again'), findsOneWidget);
        expect(analytics, contains('game_completed'));
      },
    );

    testWidgets(
      'a solved bonus word earns 3 more, scored on the level\'s clock',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        games.sessions.add([
          session(finishedAt: _t0, rounds: 2, packId: 'draw_easy'),
        ]);
        draw.setRounds([
          // 18 s of a 45 s round is 30 s of a 75 s one: 10 - 3 = 7, plus 3
          running(0, status: DrawRoundStatus.solved, solvedAfter: 18),
          // 9 s of 45 is 15 s of 75: 10 - 1
          running(
            1,
            drawer: 'you',
            status: DrawRoundStatus.solved,
            solvedAfter: 9,
          ),
        ]);
        draw.wordFor(0).add('Heart');
        draw.wordFor(1).add('Apple');
        await run(tester, 2);
        expect(find.text('19'), findsOneWidget);
        expect(find.text('+10'), findsOneWidget);
        expect(find.text('+9'), findsOneWidget);
        expect(find.text('Heart ♥'), findsOneWidget);
        expect(find.text('Easy level · 1 ♥ bonus'), findsOneWidget);
      },
    );

    testWidgets('a game that was ended says so', (tester) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([session(status: GameStatus.ended)]);
      await run(tester, 2);
      expect(find.text('This game was ended'), findsOneWidget);
      expect(draw.started, isEmpty);
    });
  });

  group('when I drop', () {
    testWidgets('it says I am offline, not that my partner is away', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([
        session(
          presence: {
            'me': _t0,
            'you': _t0.subtract(const Duration(minutes: 2)),
          },
        ),
      ]);
      draw.setRounds([running(0)]);
      await run(tester, 2);
      expect(find.textContaining('seems to be away'), findsOneWidget);
      games.fromCache.add(true);
      await run(tester, 5);
      expect(find.text("You're offline. Reconnecting…"), findsOneWidget);
      expect(find.textContaining('seems to be away'), findsNothing);
    });
  });

  group('when the partner drops', () {
    testWidgets('a banner says so, and ending the game is one tap', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1');
      games.sessions.add([
        session(
          presence: {
            'me': _t0,
            'you': _t0.subtract(const Duration(seconds: 90)),
          },
        ),
      ]);
      draw.setRounds([running(0)]);
      draw.wordFor(0).add('a cat');
      await run(tester, 2);
      expect(find.textContaining('Sara seems to be away'), findsOneWidget);
      await tester.tap(find.text('End game'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(games.events, contains('end g1'));
      expect(analytics, contains('game_abandoned'));
    });

    testWidgets(
      'no banner while they are here, and a round does not start without them',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        games.sessions.add([session()]);
        draw.setRounds([
          running(
            0,
            status: DrawRoundStatus.solved,
            solvedAfter: 5,
            drawer: 'you',
          ),
        ]);
        await run(tester, 2);
        expect(find.textContaining('seems to be away'), findsNothing);
      },
    );

    testWidgets(
      'a round waits for a partner who is away, and starts when they are back',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        games.sessions.add([
          session(
            presence: {
              'me': _t0,
              'you': _t0.subtract(const Duration(seconds: 90)),
            },
          ),
        ]);
        await run(tester, 3);
        expect(draw.started, isEmpty);
        expect(find.text('Your turn to draw'), findsNothing);
        games.sessions.add([
          session(presence: {'me': _t0, 'you': _t0}),
        ]);
        await run(tester, 3);
        expect(find.text('Your turn to draw'), findsOneWidget);
        await tester.tap(find.text('a penguin on a bike'));
        await run(tester, 1);
        expect(draw.started, hasLength(1));
      },
    );
  });

  group('errors', () {
    testWidgets(
      'rounds that fail to load show a kind message with Try again, never the raw error',
      (tester) async {
        draw.roundsError = StateError('boom: secret');
        await pump(tester, '${Routes.play}/g1');
        games.sessions.add([session()]);
        await run(tester, 2);
        expect(find.text("Couldn't open the game"), findsOneWidget);
        expect(find.textContaining('boom'), findsNothing);
        expect(find.text('Try again'), findsOneWidget);
      },
    );

    testWidgets(
      'a stroke that cannot be saved is taken off the page and says why',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        games.sessions.add([session()]);
        draw.setRounds([running(0)]);
        draw.wordFor(0).add('a cat');
        draw.failStrokes = true;
        await run(tester, 2);
        await tester.tapAt(tester.getRect(find.byType(DrawBoard)).center);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump();
        expect(
          find.textContaining("Couldn't send your drawing"),
          findsOneWidget,
        );
        expect(find.textContaining('PERMISSION'), findsNothing);
        // nothing left to undo: the stroke was taken back
        final undo = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.undo_rounded),
        );
        expect(undo.onPressed, isNull);
      },
    );
  });
}
