// Every state of the games with made-up data, for the tests that look at every one of them (contrast, layout).

import 'package:couple/core/widgets/adaptive.dart';
import 'package:couple/app/router.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/core/widgets/animated_gradient_background.dart';
import 'package:couple/features/calls/presentation/call_games_panel.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/play/application/draw_providers.dart';
import 'package:couple/features/play/application/game_providers.dart';
import 'package:couple/features/play/domain/draw_models.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:couple/features/play/presentation/date_screen.dart';
import 'package:couple/features/play/presentation/game_screen.dart';
import 'package:couple/features/play/presentation/play_hub_screen.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../layout_helper.dart' show reach;
import '../play/draw_fakes.dart';
import '../play/game_fakes.dart';

final _now = DateTime(2026, 12, 18, 12);

GameSession _g({
  GameKind kind = GameKind.wyr,
  List<String> prompts = const ['w01', 'w02', 'w03'],
  Map<String, int> progress = const {},
  String id = 'g1',
  GameStatus status = GameStatus.open,
  DateTime? finishedAt,
  DateTime? partnerSeen,
  int step = 0,
  String pack = 'x',
  int? rounds,
}) => GameSession(
  id: id,
  kind: kind,
  packId: pack,
  promptIds: prompts,
  roundCount: rounds ?? prompts.length,
  invitedBy: 'me',
  progress: progress,
  status: status,
  finishedAt: finishedAt,
  step: step,
  presence: {'me': _now, 'you': partnerSeen ?? _now},
  createdAt: _now.subtract(const Duration(hours: 2)),
);

DrawRound _round({
  String drawer = 'me',
  DrawRoundStatus status = DrawRoundStatus.drawing,
}) => DrawRound(
  id: '0',
  drawerId: drawer,
  status: status,
  startedAt: _now.subtract(const Duration(seconds: 20)),
  solvedAt: status == DrawRoundStatus.solved ? _now : null,
);

class GameScene {
  const GameScene(
    this.setUp, {
    this.act,
    this.hub = false,
    this.inCall = false,
  });
  final void Function(FakeGames g, FakeDraw d) setUp;
  final Future<void> Function(WidgetTester t)? act;
  final bool hub;
  final bool inCall;
}

GameSession _draw({DateTime? finishedAt, DateTime? partnerSeen}) => _g(
  kind: GameKind.draw,
  prompts: const [],
  rounds: 2,
  finishedAt: finishedAt,
  partnerSeen: partnerSeen,
);

final gameScenes = <String, GameScene>{
  'hub': GameScene(
    (g, d) => g.sessions.add([
      _g(id: 'a'),
      _g(id: 'b', progress: {'me': 3}),
      _g(id: 'c', progress: {'me': 3, 'you': 3}),
      _g(id: 'd', status: GameStatus.ended),
    ]),
    hub: true,
  ),
  'call_hub': GameScene(
    (g, d) => g.sessions.add([_g(id: 'a')]),
    hub: true,
    inCall: true,
  ),
  'question': GameScene((g, d) => g.sessions.add([_g()])),
  'call_question': GameScene((g, d) => g.sessions.add([_g()]), inCall: true),
  'question_selected': GameScene(
    (g, d) => g.sessions.add([
      _g(kind: GameKind.likely, prompts: ['l01', 'l02', 'l03']),
    ]),
    act: (t) async => t.tap(await reach(t, find.text('Sara'))),
  ),
  'sentence_offline': GameScene(
    (g, d) {
      g.fromCache.add(true);
      g.sessions.add([
        _g(kind: GameKind.sentence, prompts: ['s01', 's02', 's03']),
      ]);
    },
    act: (t) async =>
        t.enterText(await reach(t, find.byType(TextField)), 'my own words'),
  ),
  'reveal_waiting': GameScene(
    (g, d) {
      g.sessions.add([_g()]);
      g.onPick = (id, r, v) => g.setPick(id, r, 'me', v);
    },
    act: (t) async {
      await t.tap(await reach(t, find.text('A')));
      await t.pump();
      await t.tap(await reach(t, find.text('Lock in')));
    },
  ),
  'results': GameScene((g, d) {
    for (var r = 0; r < 3; r++) {
      g.setPick('g1', r, 'me', 0);
      g.setPick('g1', r, 'you', r == 0 ? 1 : 0);
    }
    g.sessions.add([
      _g(progress: {'me': 3, 'you': 3}),
    ]);
  }),
  'ended': GameScene((g, d) => g.sessions.add([_g(status: GameStatus.ended)])),
  'draw_lobby': GameScene(
    (g, d) => g.sessions.add([_draw(partnerSeen: DateTime(2026))]),
  ),
  'draw_drawing': GameScene((g, d) {
    d.wordFor(0).add('a cat');
    d.strokesFor(0).add(const [
      DrawStroke(id: '0', n: 0, pts: [100, 100, 500, 700, 800, 300]),
    ]);
    d.guessesFor(0).add(const [
      DrawGuess(id: 'a', authorId: 'you', text: 'a dog'),
    ]);
    d.setRounds([_round()]);
    g.sessions.add([_draw()]);
  }),
  'draw_guessing': GameScene((g, d) {
    d.guessesFor(0).add(const [
      DrawGuess(id: 'a', authorId: 'me', text: 'a dog'),
    ]);
    d.setRounds([_round(drawer: 'you')]);
    g.sessions.add([_draw(partnerSeen: DateTime(2026))]);
  }),
  'call_draw_drawing': GameScene((g, d) {
    d.wordFor(0).add('a cat');
    d.strokesFor(0).add(const [
      DrawStroke(id: '0', n: 0, pts: [100, 100, 500, 700, 800, 300]),
    ]);
    d.guessesFor(0).add(const [
      DrawGuess(id: 'a', authorId: 'you', text: 'a dog'),
    ]);
    d.setRounds([_round()]);
    g.sessions.add([_draw()]);
  }, inCall: true),
  'call_draw_guessing': GameScene((g, d) {
    d.guessesFor(0).add(const [
      DrawGuess(id: 'a', authorId: 'me', text: 'a dog'),
    ]);
    d.setRounds([_round(drawer: 'you')]);
    g.sessions.add([_draw(partnerSeen: DateTime(2026))]);
  }, inCall: true),
  'draw_round_over': GameScene((g, d) {
    d.wordFor(0).add('a cat');
    d.setRounds([_round(status: DrawRoundStatus.solved)]);
    g.sessions.add([_draw()]);
  }),
  'draw_final': GameScene((g, d) {
    d.wordFor(0).add('a cat');
    d.setRounds([_round(status: DrawRoundStatus.solved)]);
    g.sessions.add([_draw(finishedAt: _now)]);
  }),
  'date': GameScene(
    (g, d) => g.sessions.add([
      _g(
        kind: GameKind.date,
        pack: 'cozy_v1',
        prompts: const [],
        rounds: 6,
        step: 1,
      ),
    ]),
  ),
  'date_finished': GameScene(
    (g, d) => g.sessions.add([
      _g(
        kind: GameKind.date,
        pack: 'cozy_v1',
        prompts: const [],
        rounds: 6,
        step: 6,
        finishedAt: _now,
      ),
    ]),
  ),
  'date_picker': GameScene(
    (g, d) => g.sessions.add(const []),
    hub: true,
    act: (t) async {
      final context = t.element(find.byIcon(Icons.nightlife_rounded).first);
      showDateThemePicker(context);
    },
  ),
};

/// Puts [scene] on screen: a game under the app's [mood] (which it must not take).
Future<GlobalKey> pumpGameScene(
  WidgetTester tester,
  GameScene scene, {
  Brightness brightness = Brightness.light,
  Mood? mood,
  String partner = 'Sara',
}) async {
  final games = FakeGames();
  final draw = FakeDraw(() => _now);
  scene.setUp(games, draw);
  final look = MoodTheme.forMood(mood);
  final page = scene.hub
      ? const PlayHubScreen()
      : const GameScreen(sessionId: 'g1');
  final key = GlobalKey();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        currentUidProvider.overrideWithValue('me'),
        currentCoupleIdProvider.overrideWithValue('c1'),
        partnerIdProvider.overrideWithValue('you'),
        currentUserProfileProvider.overrideWith(
          (ref) => Stream.value(const AppUser(id: 'me', displayName: 'Rakib')),
        ),
        partnerProfileProvider.overrideWith(
          (ref) => Stream.value(AppUser(id: 'you', displayName: partner)),
        ),
        gameRepositoryProvider.overrideWithValue(games),
        drawRepositoryProvider.overrideWithValue(draw),
        drawNowProvider.overrideWithValue(() => _now),
        clockProvider.overrideWith((ref) => Stream.value(_now)),
        analyticsProvider.overrideWithValue(AppAnalytics((n, p) async {})),
      ],
      child: RepaintBoundary(
        key: key,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(brightness, look),
          builder: (_, child) =>
              GentleTextScale(child: AnimatedGradientBackground(child: child!)),
          routerConfig: GoRouter(
            initialLocation: Routes.play,
            routes: [
              GoRoute(
                path: Routes.play,
                builder: (_, _) => scene.inCall
                    // as on the call screen, whose own background is always dark
                    ? Scaffold(
                        backgroundColor: const Color(0xFF1B0A4B),
                        body: CallGamesPanel(
                          initialGameId: scene.hub ? null : 'g1',
                        ),
                      )
                    : page,
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return key;
}
