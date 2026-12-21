import 'dart:async';

import 'package:couple/app/router.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/play/application/game_providers.dart';
import 'package:couple/features/play/domain/game_packs.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:couple/features/play/presentation/game_screen.dart';
import 'package:couple/features/play/presentation/play_hub_screen.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'game_fakes.dart';

final _now = DateTime(2026, 12, 18, 12);

GameSession _g(
  String id, {
  String by = 'you',
  Map<String, int> progress = const {},
  GameStatus status = GameStatus.open,
  DateTime? at,
  GameKind kind = GameKind.wyr,
  int rounds = 3,
  List<String>? prompts,
}) => GameSession(
  id: id,
  kind: kind,
  packId: 'wyr_v1',
  promptIds: prompts ?? [for (var i = 1; i <= rounds; i++) 'w0$i'],
  roundCount: rounds,
  invitedBy: by,
  progress: progress,
  status: status,
  createdAt: at ?? _now.subtract(const Duration(hours: 2)),
);

void main() {
  late FakeGames repo;
  late List<String> analytics;

  setUp(() {
    repo = FakeGames();
    analytics = [];
  });

  Future<void> pump(
    WidgetTester tester,
    String start, {
    List<Override> overrides = const [],
    String myName = 'Rakib R',
  }) async {
    tester.view.physicalSize = const Size(780, 5200);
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
          currentUserProfileProvider.overrideWith(
            (ref) => Stream.value(AppUser(id: 'me', displayName: myName)),
          ),
          partnerProfileProvider.overrideWith(
            (ref) => Stream.value(
              const AppUser(id: 'you', displayName: 'Sara Khan'),
            ),
          ),
          gameRepositoryProvider.overrideWithValue(repo),
          clockProvider.overrideWith((ref) => Stream.value(_now)),
          analyticsProvider.overrideWithValue(
            AppAnalytics((n, p) async => analytics.add(n)),
          ),
          ...overrides,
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
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
  }

  group('hub', () {
    testWidgets('sections: your turn, waiting for Sara, results, ended', (
      tester,
    ) async {
      await pump(tester, Routes.play);
      repo.sessions.add([
        _g('a'),
        _g('b', by: 'me', progress: {'me': 3}),
        _g('c', progress: {'me': 3, 'you': 3}),
        _g('d', at: _now.subtract(const Duration(days: 5))),
        _g('e', kind: GameKind.unknown),
      ]);
      await settle(tester);
      expect(find.text('GAMES'), findsOneWidget);
      expect(find.text('YOUR TURN'), findsOneWidget);
      expect(find.text('WAITING FOR SARA'), findsOneWidget);
      expect(find.text('RESULTS'), findsOneWidget);
      expect(find.text('ENDED'), findsOneWidget);
      // the game card, a "Play again" chip (a Would You Rather finished), and the four games in the lists;
      // the one from a newer app version is not listed
      expect(find.text('Play again'), findsOneWidget);
      expect(find.text('Would You Rather'), findsNWidgets(6));
    });

    testWidgets('empty: a gentle line, the game to start is still there', (
      tester,
    ) async {
      await pump(tester, Routes.play);
      repo.sessions.add(const []);
      await settle(tester);
      expect(
        find.text('No games yet. Start one and Sara gets an invite.'),
        findsOneWidget,
      );
      expect(find.text('Would You Rather'), findsOneWidget);
    });

    testWidgets('loading: a spinner for the list', (tester) async {
      await pump(tester, Routes.play);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('error: a kind message, never the raw error', (tester) async {
      await pump(
        tester,
        Routes.play,
        overrides: [
          gameSessionsProvider.overrideWith(
            (ref) => Stream.error(StateError('boom: secret')),
          ),
        ],
      );
      await settle(tester);
      expect(find.textContaining("Couldn't load your games"), findsOneWidget);
      expect(find.textContaining('boom'), findsNothing);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets(
      'starting a game creates it with 10 rounds, logs it and opens it',
      (tester) async {
        await pump(tester, Routes.play);
        repo.sessions.add(const []);
        await settle(tester);
        await tester.tap(find.text('Would You Rather'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(repo.events, ['create wyr 10']);
        expect(analytics, ['game_started']);
      },
    );
  });

  group('playing', () {
    testWidgets(
      'pick, lock in, see the wait, then the partner\'s pick shows up live',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        repo.sessions.add([_g('g1')]);
        await settle(tester);
        expect(find.text('ROUND 1 OF 3'), findsOneWidget);
        expect(find.text('Would you rather…'), findsOneWidget);
        // Lock in does nothing until something is chosen
        await tester.tap(find.text('Lock in'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(repo.submitted, isEmpty);

        await tester.tap(find.textContaining('Travel anywhere tomorrow'));
        await tester.pump();
        await tester.tap(find.text('Lock in'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(repo.submitted, [(round: 0, value: 0, finishing: false)]);

        // the session now says I answered round 1
        repo.sessions.add([
          _g('g1', progress: {'me': 1}),
        ]);
        repo.setPick('g1', 0, 'me', 0);
        await settle(tester);
        expect(find.textContaining("Waiting for Sara's pick"), findsOneWidget);

        // Sara locks in the same choice: it appears without leaving the screen
        repo.setPick('g1', 0, 'you', 0);
        await settle(tester);
        expect(find.text('You matched!'), findsOneWidget);
        expect(find.textContaining("Waiting for Sara's pick"), findsNothing);

        await tester.tap(find.text('Next round'));
        await settle(tester);
        expect(find.text('ROUND 2 OF 3'), findsOneWidget);
      },
    );

    testWidgets(
      'the last round says "See results" and logs the game as completed',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        repo.sessions.add([
          _g('g1', progress: {'me': 2}),
        ]);
        await settle(tester);
        expect(find.text('ROUND 3 OF 3'), findsOneWidget);
        await tester.tap(
          find.text('Only eat ice cream forever'),
        ); // round 3 is w03: pizza or ice cream
        await tester.pump();
        await tester.tap(find.text('Lock in'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(repo.submitted.single.finishing, isTrue);
        expect(analytics, ['game_completed']);
        repo.sessions.add([
          _g('g1', progress: {'me': 3}),
        ]);
        repo.setPick('g1', 2, 'me', 1);
        await settle(tester);
        expect(find.text('See results'), findsOneWidget);
      },
    );

    testWidgets(
      'when I am done: results fill in as Sara plays, and the score appears',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        repo.sessions.add([
          _g('g1', progress: {'me': 3}),
        ]);
        for (var r = 0; r < 3; r++) {
          repo.setPick('g1', r, 'me', 0);
        }
        await settle(tester);
        expect(find.text('Waiting for Sara'), findsOneWidget);
        expect(find.text('End this game'), findsOneWidget);

        repo.sessions.add([
          _g('g1', progress: {'me': 3, 'you': 3}),
        ]);
        repo.setPick('g1', 0, 'you', 0);
        repo.setPick('g1', 1, 'you', 0);
        repo.setPick('g1', 2, 'you', 1);
        await settle(tester);
        expect(find.text('67%'), findsOneWidget);
        expect(
          find.text('Different, in a good way'),
          findsOneWidget,
        ); // 67% is in the 40-69 band
        expect(find.text('Play again'), findsOneWidget);
        expect(find.text('End this game'), findsNothing);
      },
    );

    testWidgets('ending a game logs it as abandoned', (tester) async {
      await pump(tester, '${Routes.play}/g1');
      repo.sessions.add([
        _g('g1', progress: {'me': 3}),
      ]);
      for (var r = 0; r < 3; r++) {
        repo.setPick('g1', r, 'me', 1);
      }
      await settle(tester);
      await tester.tap(find.text('End this game'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(repo.events, ['end g1']);
      expect(analytics, ['game_abandoned']);
    });

    testWidgets('an expired invite says so, with a way to play again', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1');
      repo.sessions.add([_g('g1', at: _now.subtract(const Duration(days: 4)))]);
      await settle(tester);
      expect(find.text('This game expired'), findsOneWidget);
      expect(find.text('Play again'), findsOneWidget);
    });

    testWidgets('a game from a newer app version asks for an update', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1');
      repo.sessions.add([_g('g1', kind: GameKind.unknown)]);
      await settle(tester);
      expect(find.text('Update to open this game'), findsOneWidget);
    });

    testWidgets(
      'a game with a newly published prompt waits for the packs, then plays it',
      (tester) async {
        final packs = StreamController<GamePacks>();
        addTearDown(packs.close);
        await pump(
          tester,
          '${Routes.play}/g1',
          overrides: [
            gamePacksStreamProvider.overrideWith((ref) => packs.stream),
          ],
        );
        repo.sessions.add([
          _g('g1', prompts: ['wr001', 'w01', 'w02']),
        ]);
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('Update to open this game'), findsNothing);
        packs.add(
          parseGamePacks({
            'wyr': {
              'prompts': {
                'wr001': {'a': 'Stargaze', 'b': 'Cloud-watch'},
              },
            },
          }),
        );
        await settle(tester);
        expect(find.text('Stargaze'), findsOneWidget);
        expect(find.text('Cloud-watch'), findsOneWidget);
      },
    );

    testWidgets(
      'a prompt that is still unknown once the packs load asks for an update',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        repo.sessions.add([
          _g('g1', prompts: ['wr404', 'w01', 'w02']),
        ]);
        await settle(tester);
        expect(find.text('Update to open this game'), findsOneWidget);
      },
    );

    testWidgets('a game that was withdrawn', (tester) async {
      await pump(tester, '${Routes.play}/zzz');
      repo.sessions.add([_g('g1')]);
      await settle(tester);
      expect(find.text('This game was withdrawn'), findsOneWidget);
    });

    testWidgets('error: a kind message with Try again', (tester) async {
      await pump(
        tester,
        '${Routes.play}/g1',
        overrides: [
          gameSessionProvider.overrideWith(
            (ref, id) => Stream.error(StateError('boom')),
          ),
        ],
      );
      await settle(tester);
      expect(find.text("Couldn't open the game"), findsOneWidget);
      expect(find.textContaining('boom'), findsNothing);
    });
  });

  group('offline', () {
    final message = find.textContaining("You're offline");

    testWidgets(
      'says so after a moment, keeps what I typed, and goes away when back',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        repo.sessions.add([
          _g('g1', kind: GameKind.sentence, prompts: ['s01', 's02', 's03']),
        ]);
        await settle(tester);
        await tester.enterText(find.byType(TextField), 'my words');
        repo.fromCache.add(true);
        await tester.pump(const Duration(seconds: 1));
        expect(message, findsNothing);
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();
        expect(message, findsOneWidget);
        expect(find.text('my words'), findsOneWidget);
        repo.fromCache.add(false);
        await settle(tester);
        expect(message, findsNothing);
        expect(find.text('my words'), findsOneWidget);
      },
    );

    testWidgets('a short hiccup (or opening a game) shows nothing', (
      tester,
    ) async {
      repo.fromCache.add(true);
      await pump(tester, '${Routes.play}/g1');
      repo.sessions.add([_g('g1')]);
      await tester.pump(const Duration(seconds: 1));
      repo.fromCache.add(false);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(message, findsNothing);
    });
  });

  group('who is more likely to', () {
    testWidgets('starting it from the hub creates a likely game', (
      tester,
    ) async {
      await pump(tester, Routes.play);
      repo.sessions.add(const []);
      await settle(tester);
      expect(find.text('Who Is More Likely To'), findsOneWidget);
      await tester.tap(find.text('Who Is More Likely To'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(repo.events, ['create likely 10']);
      expect(analytics, ['game_started']);
    });

    testWidgets(
      'invited by Sara: option A is Sara, B is me; picking me stores 1',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        repo.sessions.add([
          _g('g1', kind: GameKind.likely, prompts: ['l01', 'l02', 'l03']),
        ]);
        await settle(tester);
        expect(find.text('Who is more likely to…'), findsOneWidget);
        expect(find.text('forget where they parked'), findsOneWidget);
        expect(find.text('Sara'), findsOneWidget);
        await tester.tap(find.text('Rakib (you)'));
        await tester.pump();
        await tester.tap(find.text('Lock in'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(repo.submitted, [(round: 0, value: 1, finishing: false)]);
      },
    );

    testWidgets('I invited: option A is me, B is Sara; picking Sara stores 1', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1');
      repo.sessions.add([
        _g(
          'g1',
          by: 'me',
          kind: GameKind.likely,
          prompts: ['l01', 'l02', 'l03'],
        ),
      ]);
      await settle(tester);
      await tester.tap(find.text('Sara'));
      await tester.pump();
      await tester.tap(find.text('Lock in'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(repo.submitted.single.value, 1);
    });

    testWidgets('two people with the same name are still told apart', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1', myName: 'Sara');
      repo.sessions.add([
        _g('g1', kind: GameKind.likely, prompts: ['l01', 'l02', 'l03']),
      ]);
      await settle(tester);
      expect(find.text('Sara'), findsOneWidget);
      expect(find.text('Sara (you)'), findsOneWidget);
      // the same initial says nothing, so the badges are A and B
      expect(find.text('A'), findsOneWidget);
      expect(find.text('B'), findsOneWidget);
    });

    testWidgets('someone without a name reads "You"', (tester) async {
      await pump(tester, '${Routes.play}/g1', myName: '');
      repo.sessions.add([
        _g('g1', kind: GameKind.likely, prompts: ['l01', 'l02', 'l03']),
      ]);
      await settle(tester);
      expect(find.text('You'), findsOneWidget);
    });

    testWidgets(
      'while a pick is being saved, its question stays up (no flash of the next one)',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        GameSession g(Map<String, int> progress) => _g(
          'g1',
          kind: GameKind.likely,
          prompts: ['l01', 'l02', 'l03'],
          progress: progress,
        );
        repo.sessions.add([g(const {})]);
        await settle(tester);
        await tester.tap(find.text('Sara'));
        await tester.pump();
        final server = Completer<void>();
        repo.holdPick = server.future;
        await tester.tap(find.text('Lock in'));
        // Firestore shows my own write at once, before the server has answered
        repo.sessions.add([
          g(const {'me': 1}),
        ]);
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(find.text('forget where they parked'), findsOneWidget);
        expect(find.text('cry at a movie'), findsNothing);
        server.complete();
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(find.text('Next round'), findsOneWidget);
      },
    );

    testWidgets(
      'results name who each of us picked, and agreeing on the same person is a match',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        final g = _g(
          'g1',
          by: 'me',
          kind: GameKind.likely,
          prompts: ['l01', 'l02', 'l03'],
          progress: {'me': 3, 'you': 3},
        );
        repo.sessions.add([g]);
        // round 1: both say it's me (0); round 2: both say Sara (1); round 3: we disagree
        for (final (r, mine, theirs) in [(0, 0, 0), (1, 1, 1), (2, 0, 1)]) {
          repo.setPick('g1', r, 'me', mine);
          repo.setPick('g1', r, 'you', theirs);
        }
        await settle(tester);
        expect(find.text('67%'), findsOneWidget);
        expect(
          find.text('Who is more likely to… forget where they parked'),
          findsOneWidget,
        );
        expect(find.text('Sara: Rakib (you)'), findsOneWidget);
      },
    );

    testWidgets(
      'a likely game with a prompt this app does not know asks for an update',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        repo.sessions.add([
          _g('g1', kind: GameKind.likely, prompts: ['l01', 'l99', 'l03']),
        ]);
        await settle(tester);
        expect(find.text('Update to open this game'), findsOneWidget);
      },
    );
  });

  group('finish my sentence', () {
    GameSession sentence({Map<String, int> progress = const {}}) => _g(
      'g1',
      kind: GameKind.sentence,
      prompts: ['s01', 's02', 's03'],
      progress: progress,
    );

    testWidgets('starting it from the hub creates a sentence game', (
      tester,
    ) async {
      await pump(tester, Routes.play);
      repo.sessions.add(const []);
      await settle(tester);
      await tester.tap(find.text('Finish My Sentence'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(repo.events, ['create sentence 10']);
      expect(analytics, ['game_started']);
    });

    testWidgets(
      'write an answer, lock in, then see Sara\'s words appear live',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        repo.sessions.add([sentence()]);
        await settle(tester);
        expect(find.text('Finish the sentence…'), findsOneWidget);
        expect(find.text('My favorite thing about you is…'), findsOneWidget);

        // Nothing to send until something is written (blank spaces don't count)
        await tester.tap(find.text('Lock in'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(repo.submitted, isEmpty);
        await tester.enterText(find.byType(TextField), '   ');
        await tester.pump();
        await tester.tap(find.text('Lock in'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(repo.submittedTexts, isEmpty);

        await tester.enterText(find.byType(TextField), '  how you laugh  ');
        await tester.pump();
        await tester.tap(find.text('Lock in'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(repo.submittedTexts, ['how you laugh']); // trimmed

        repo.sessions.add([
          sentence(progress: {'me': 1}),
        ]);
        repo.setPick('g1', 0, 'me', null, text: 'how you laugh');
        await settle(tester);
        expect(
          find.textContaining("Waiting for Sara's answer"),
          findsOneWidget,
        );
        expect(find.text('how you laugh'), findsOneWidget);

        repo.setPick('g1', 0, 'you', null, text: 'your kindness');
        await settle(tester);
        expect(find.text('your kindness'), findsOneWidget);
        // no scoring for written answers
        expect(find.text('You matched!'), findsNothing);
        expect(find.text('Different picks'), findsNothing);
      },
    );

    testWidgets('results list both answers per round with no percentage', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1');
      repo.sessions.add([
        sentence(progress: {'me': 3, 'you': 3}),
      ]);
      for (var r = 0; r < 3; r++) {
        repo.setPick('g1', r, 'me', null, text: 'mine $r');
        repo.setPick('g1', r, 'you', null, text: 'hers $r');
      }
      await settle(tester);
      expect(find.text('All in'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
      expect(find.text('You: mine 0'), findsOneWidget);
      expect(find.text('Sara: hers 2'), findsOneWidget);
      expect(find.text('Play again'), findsOneWidget);
    });

    testWidgets('while Sara has not finished, her answers show as waiting', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1');
      repo.sessions.add([
        sentence(progress: {'me': 3}),
      ]);
      for (var r = 0; r < 3; r++) {
        repo.setPick('g1', r, 'me', null, text: 'mine $r');
      }
      await settle(tester);
      expect(find.text('Waiting for Sara'), findsOneWidget);
      expect(find.text('Sara: waiting…'), findsNWidgets(3));
    });
  });

  group('couple trivia', () {
    GameSession trivia({
      String by = 'you',
      Map<String, int> progress = const {},
    }) => _g(
      'g1',
      by: by,
      kind: GameKind.trivia,
      prompts: ['t01', 't02', 't03'],
      progress: progress,
    );

    testWidgets('starting it from the hub creates a trivia game', (
      tester,
    ) async {
      await pump(tester, Routes.play);
      repo.sessions.add(const []);
      await settle(tester);
      await tester.tap(find.text('Couple Trivia'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(repo.events, ['create trivia 10']);
      expect(analytics, ['game_started']);
    });

    testWidgets(
      'round 1 is about Sara when she started it: I guess among four options; round 2 is about me',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        repo.sessions.add([trivia()]);
        await settle(tester);
        expect(find.text("What's Sara's favorite season?"), findsOneWidget);
        for (final o in ['Spring', 'Summer', 'Autumn', 'Winter']) {
          expect(find.text(o), findsOneWidget);
        }
        await tester.tap(find.text('Autumn'));
        await tester.pump();
        await tester.tap(find.text('Lock in'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(repo.submitted, [(round: 0, value: 2, finishing: false)]);

        repo.sessions.add([
          trivia(progress: {'me': 1}),
        ]);
        repo.setPick('g1', 0, 'me', 2);
        repo.setPick('g1', 0, 'you', 2);
        await settle(tester);
        expect(find.text('You knew it!'), findsOneWidget);
        expect(find.text('Your guess'.toUpperCase()), findsOneWidget);
        expect(find.text("Sara's answer".toUpperCase()), findsOneWidget);

        await tester.tap(find.text('Next round'));
        await settle(tester);
        expect(find.text("What's your ideal weekend?"), findsOneWidget);
      },
    );

    testWidgets(
      'when I started it, round 1 is about me and round 2 is about Sara',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        repo.sessions.add([trivia(by: 'me')]);
        await settle(tester);
        expect(find.text("What's your favorite season?"), findsOneWidget);
        repo.sessions.add([
          trivia(by: 'me', progress: {'me': 1}),
        ]);
        await settle(tester);
        expect(find.text("What's Sara's ideal weekend?"), findsOneWidget);
      },
    );

    testWidgets(
      'a wrong guess is told kindly; the subject hears that Sara guessed',
      (tester) async {
        await pump(tester, '${Routes.play}/g1');
        repo.sessions.add([trivia()]);
        await settle(tester);
        await tester.tap(find.text('Spring'));
        await tester.pump();
        await tester.tap(find.text('Lock in'));
        await tester.pump(const Duration(milliseconds: 100));
        repo.sessions.add([
          trivia(progress: {'me': 1}),
        ]);
        repo.setPick('g1', 0, 'me', 0);
        repo.setPick('g1', 0, 'you', 3);
        await settle(tester);
        expect(find.text('Not quite'), findsOneWidget);
        expect(
          find.text('Winter'),
          findsOneWidget,
        ); // Sara's real answer is shown
      },
    );

    testWidgets('results: who knew what, with each answer labelled', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1');
      repo.sessions.add([
        trivia(by: 'me', progress: {'me': 3, 'you': 3}),
      ]);
      // round 0 about me (Sara knew), round 1 about Sara (I missed), round 2 about me (Sara knew)
      for (final (r, mine, theirs) in [(0, 0, 0), (1, 2, 1), (2, 3, 3)]) {
        repo.setPick('g1', r, 'me', mine);
        repo.setPick('g1', r, 'you', theirs);
      }
      await settle(tester);
      expect(find.text('You knew 0 of 1'), findsOneWidget);
      expect(find.text('Sara knew 2 of 2'), findsOneWidget);
      expect(find.text('Your answer: Spring'), findsOneWidget);
      expect(find.text("Sara's guess: Spring"), findsOneWidget);
      expect(find.text('Your guess: Seeing friends'), findsOneWidget);
      expect(find.text("Sara's answer: Cozy at home"), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
    });

    testWidgets('a trivia question this app does not know asks for an update', (
      tester,
    ) async {
      await pump(tester, '${Routes.play}/g1');
      repo.sessions.add([
        _g('g1', kind: GameKind.trivia, prompts: ['t01', 't99', 't03']),
      ]);
      await settle(tester);
      expect(find.text('Update to open this game'), findsOneWidget);
    });
  });

  group('the games on the hub', () {
    testWidgets(
      'each card says what the game is, how long, and how it is played',
      (tester) async {
        await pump(tester, Routes.play);
        repo.sessions.add(const []);
        await settle(tester);
        expect(
          find.text('Pick one of two, then see if you chose the same.'),
          findsOneWidget,
        );
        expect(find.text('~3 min'), findsNWidgets(2));
        expect(find.text('~8 min'), findsOneWidget);
        expect(
          find.text('Play together live'),
          findsOneWidget,
        ); // only Draw & Guess
        expect(find.text('Play anytime'), findsNWidgets(4));
        expect(find.text('Great on a call'), findsNWidgets(4));
      },
    );

    testWidgets('filters: a category, "on a call", and back to all', (
      tester,
    ) async {
      await pump(tester, Routes.play);
      repo.sessions.add(const []);
      await settle(tester);
      for (final c in [
        'All',
        'Get to know me',
        'Quick & funny',
        'Creative',
        'On a call',
      ]) {
        expect(find.widgetWithText(ChoiceChip, c), findsOneWidget, reason: c);
      }
      expect(
        find.widgetWithText(ChoiceChip, 'Brain games'),
        findsNothing,
      ); // no game yet

      await tester.ensureVisible(
        find.widgetWithText(ChoiceChip, 'Creative'),
      ); // the row scrolls sideways
      await tester.pump();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Creative'));
      await settle(tester);
      expect(find.text('Draw & Guess'), findsOneWidget);
      expect(find.text('Would You Rather'), findsNothing);

      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'On a call'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ChoiceChip, 'On a call'));
      await settle(tester);
      expect(find.text('Finish My Sentence'), findsNothing); // a writing game
      expect(find.text('Draw & Guess'), findsOneWidget);
      expect(find.text('Would You Rather'), findsOneWidget);

      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'All'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await settle(tester);
      expect(find.text('Finish My Sentence'), findsOneWidget);
    });

    testWidgets(
      '"Play again" appears once a game is finished, and starts the same game again',
      (tester) async {
        await pump(tester, Routes.play);
        repo.sessions.add([
          _g(
            'done',
            kind: GameKind.trivia,
            prompts: ['t01', 't02'],
            rounds: 2,
            progress: {'me': 2, 'you': 2},
          ),
        ]);
        await settle(tester);
        expect(find.text('Play again'), findsOneWidget);
        await tester.tap(find.widgetWithText(ActionChip, 'Couple Trivia'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(repo.events, ['create trivia 10']);
        expect(analytics, ['game_started']);
      },
    );

    testWidgets('no "Play again" row before anything is finished', (
      tester,
    ) async {
      await pump(tester, Routes.play);
      repo.sessions.add([_g('a')]);
      await settle(tester);
      expect(find.text('Play again'), findsNothing);
    });
  });
}
