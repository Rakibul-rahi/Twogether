// Every game screen, in light and dark mode and under every mood: is the text readable on what is behind it?
// To look at them: flutter test test/play/game_contrast_test.dart --dart-define=OUT=<dir>
import 'dart:io';
import 'dart:ui' as ui;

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
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../contrast_helper.dart';
import 'draw_fakes.dart';
import 'game_fakes.dart';

const _out = String.fromEnvironment('OUT');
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

class _Scene {
  const _Scene(this.setUp, {this.act, this.hub = false, this.inCall = false});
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

final _scenes = <String, _Scene>{
  'hub': _Scene(
    (g, d) => g.sessions.add([
      _g(id: 'a'),
      _g(id: 'b', progress: {'me': 3}),
      _g(id: 'c', progress: {'me': 3, 'you': 3}),
      _g(id: 'd', status: GameStatus.ended),
    ]),
    hub: true,
  ),
  'call_hub': _Scene(
    (g, d) => g.sessions.add([_g(id: 'a')]),
    hub: true,
    inCall: true,
  ),
  'question': _Scene((g, d) => g.sessions.add([_g()])),
  'call_question': _Scene((g, d) => g.sessions.add([_g()]), inCall: true),
  'question_selected': _Scene(
    (g, d) => g.sessions.add([
      _g(kind: GameKind.likely, prompts: ['l01', 'l02', 'l03']),
    ]),
    act: (t) async => t.tap(find.text('Sara')),
  ),
  'sentence_offline': _Scene((g, d) {
    g.fromCache.add(true);
    g.sessions.add([
      _g(kind: GameKind.sentence, prompts: ['s01', 's02', 's03']),
    ]);
  }, act: (t) async => t.enterText(find.byType(TextField), 'my own words')),
  'reveal_waiting': _Scene(
    (g, d) {
      g.sessions.add([_g()]);
      g.onPick = (id, r, v) => g.setPick(id, r, 'me', v);
    },
    act: (t) async {
      await t.tap(find.text('A'));
      await t.pump();
      await t.tap(find.text('Lock in'));
    },
  ),
  'results': _Scene((g, d) {
    for (var r = 0; r < 3; r++) {
      g.setPick('g1', r, 'me', 0);
      g.setPick('g1', r, 'you', r == 0 ? 1 : 0);
    }
    g.sessions.add([
      _g(progress: {'me': 3, 'you': 3}),
    ]);
  }),
  'ended': _Scene((g, d) => g.sessions.add([_g(status: GameStatus.ended)])),
  'draw_lobby': _Scene(
    (g, d) => g.sessions.add([_draw(partnerSeen: DateTime(2026))]),
  ),
  'draw_drawing': _Scene((g, d) {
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
  'draw_guessing': _Scene((g, d) {
    d.guessesFor(0).add(const [
      DrawGuess(id: 'a', authorId: 'me', text: 'a dog'),
    ]);
    d.setRounds([_round(drawer: 'you')]);
    g.sessions.add([_draw(partnerSeen: DateTime(2026))]);
  }),
  'draw_round_over': _Scene((g, d) {
    d.wordFor(0).add('a cat');
    d.setRounds([_round(status: DrawRoundStatus.solved)]);
    g.sessions.add([_draw()]);
  }),
  'draw_final': _Scene((g, d) {
    d.wordFor(0).add('a cat');
    d.setRounds([_round(status: DrawRoundStatus.solved)]);
    g.sessions.add([_draw(finishedAt: _now)]);
  }),
  'date': _Scene(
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
  'date_finished': _Scene(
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
  'date_picker': _Scene(
    (g, d) => g.sessions.add(const []),
    hub: true,
    act: (t) async {
      final context = t.element(find.byIcon(Icons.nightlife_rounded).first);
      showDateThemePicker(context);
    },
  ),
};

void main() {
  setUpAll(() => loadFonts(icons: _out.isNotEmpty));

  for (final brightness in Brightness.values) {
    for (final MapEntry(key: name, value: scene) in _scenes.entries) {
      testWidgets('$name is readable in ${brightness.name} mode', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(780, 1688);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final problems = <String>[];
        for (final mood in <Mood?>[null, ...Mood.values]) {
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
                  (ref) => Stream.value(
                    const AppUser(id: 'me', displayName: 'Rakib'),
                  ),
                ),
                partnerProfileProvider.overrideWith(
                  (ref) => Stream.value(
                    const AppUser(id: 'you', displayName: 'Sara'),
                  ),
                ),
                gameRepositoryProvider.overrideWithValue(games),
                drawRepositoryProvider.overrideWithValue(draw),
                drawNowProvider.overrideWithValue(() => _now),
                clockProvider.overrideWith((ref) => Stream.value(_now)),
                analyticsProvider.overrideWithValue(
                  AppAnalytics((n, p) async {}),
                ),
              ],
              child: RepaintBoundary(
                key: key,
                child: MaterialApp.router(
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.build(brightness, look),
                  builder: (_, child) =>
                      AnimatedGradientBackground(child: child!),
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
          Future<void> settle() async {
            for (var i = 0; i < 12; i++) {
              await tester.pump(const Duration(milliseconds: 350));
            }
          }

          await settle();
          if (scene.act != null) {
            await scene.act!(tester);
            await settle();
          }
          await tester.runAsync(() async {
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final px = (await image.toByteData())!;
            for (final p in hardToRead(tester, px, image.width, image.height)) {
              problems.add('${look.label}: $p');
            }
            image.dispose();
            if (_out.isNotEmpty && (mood == null || mood == Mood.calm)) {
              final big = await boundary.toImage(pixelRatio: 1.2);
              final png = await big.toByteData(format: ui.ImageByteFormat.png);
              File('$_out/${name}_${brightness.name}_${look.label}.png')
                  .writeAsBytesSync(png!.buffer.asUint8List());
              big.dispose();
            }
          });
        }
        await tester.pumpWidget(const SizedBox());
        expect(problems, isEmpty, reason: problems.join('\n'));
      });
    }
  }
}
