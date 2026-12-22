// Games never take the mood's colours: their palette is fixed, and every game surface renders pixel for pixel
// the same under every mood, also while a mood change is animating.
import 'dart:io';

import 'package:couple/app/router.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/game_theme.dart';
import 'package:couple/core/theme/mood_palette.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/core/widgets/animated_gradient_background.dart';
import 'package:couple/core/widgets/soft_banner.dart';
import 'package:couple/features/calls/presentation/call_games_panel.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/mood/application/mood_providers.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/play/application/draw_providers.dart';
import 'package:couple/features/play/application/game_providers.dart';
import 'package:couple/features/play/domain/draw_models.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:couple/features/play/presentation/game_screen.dart';
import 'package:couple/features/play/presentation/play_hub_screen.dart';
import 'package:couple/features/play/presentation/widgets/date_night_card.dart';
import 'package:couple/features/play/presentation/widgets/play_section.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:couple/features/together/presentation/widgets/together_cards.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'draw_fakes.dart';
import 'game_fakes.dart';

final _now = DateTime(2026, 12, 18, 12);

GameSession _g(
  GameKind kind, {
  List<String> prompts = const ['w01', 'w02', 'w03'],
  int? rounds,
  String pack = 'x',
  Map<String, int> progress = const {},
  DateTime? finishedAt,
}) => GameSession(
  id: 'g1',
  kind: kind,
  packId: pack,
  promptIds: prompts,
  roundCount: rounds ?? prompts.length,
  invitedBy: 'me',
  progress: progress,
  status: GameStatus.open,
  finishedAt: finishedAt,
  presence: {'me': _now, 'you': _now},
  createdAt: _now.subtract(const Duration(hours: 2)),
);

/// The app's mood, changed by the test as a partner would.
class _MoodNow extends Notifier<Mood?> {
  @override
  Mood? build() => null;
  void set(Mood? m) => state = m;
}

final _moodNow = NotifierProvider<_MoodNow, Mood?>(_MoodNow.new);

typedef _Scene = ({
  Widget page,
  void Function(FakeGames, FakeDraw) setUp,
  Future<void> Function(WidgetTester)? act,
});

const _game = GameScreen(sessionId: 'g1');

final _scenes = <String, _Scene>{
  'the games home': (
    page: const PlayHubScreen(),
    setUp: (g, d) => g.sessions.add([_g(GameKind.wyr)]),
    act: null,
  ),
  'a question with an option picked': (
    page: _game,
    setUp: (g, d) => g.sessions.add([
      _g(GameKind.likely, prompts: const ['l01', 'l02', 'l03']),
    ]),
    act: (t) => t.tap(find.text('Sara')),
  ),
  'the scores': (
    page: _game,
    setUp: (g, d) {
      for (var r = 0; r < 3; r++) {
        g.setPick('g1', r, 'me', 0);
        g.setPick('g1', r, 'you', r == 0 ? 1 : 0);
      }
      g.sessions.add([
        _g(GameKind.wyr, progress: const {'me': 3, 'you': 3}),
      ]);
    },
    act: null,
  ),
  'the drawing board': (
    page: _game,
    setUp: (g, d) {
      d.wordFor(0).add('a cat');
      d.strokesFor(0).add(const [
        DrawStroke(id: '0', n: 0, pts: [100, 100, 500, 700, 800, 300]),
      ]);
      d.setRounds([
        DrawRound(
          id: '0',
          drawerId: 'me',
          status: DrawRoundStatus.drawing,
          startedAt: _now.subtract(const Duration(seconds: 20)),
        ),
      ]);
      g.sessions.add([_g(GameKind.draw, prompts: const [], rounds: 2)]);
    },
    act: null,
  ),
  'a date night': (
    page: _game,
    setUp: (g, d) => g.sessions.add([
      _g(GameKind.date, pack: 'cozy_v1', prompts: const [], rounds: 6),
    ]),
    act: null,
  ),
  'the games in a call': (
    page: const Scaffold(
      backgroundColor: Color(0xFF1B0A4B),
      body: CallGamesPanel(initialGameId: 'g1'),
    ),
    setUp: (g, d) => g.sessions.add([_g(GameKind.wyr)]),
    act: null,
  ),
};

void main() {
  Future<ProviderContainer> pump(
    WidgetTester tester,
    Widget page, {
    Brightness brightness = Brightness.light,
    void Function(FakeGames, FakeDraw)? setUp,
    GlobalKey? boundary,
  }) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final games = FakeGames();
    final draw = FakeDraw(() => _now);
    (setUp ?? (g, d) => g.sessions.add(const []))(games, draw);
    final container = ProviderContainer(
      overrides: [
        currentUidProvider.overrideWithValue('me'),
        currentCoupleIdProvider.overrideWithValue('c1'),
        partnerIdProvider.overrideWithValue('you'),
        appMoodProvider.overrideWith((ref) => ref.watch(_moodNow)),
        currentUserProfileProvider.overrideWith(
          (ref) => Stream.value(const AppUser(id: 'me', displayName: 'Rakib')),
        ),
        partnerProfileProvider.overrideWith(
          (ref) => Stream.value(const AppUser(id: 'you', displayName: 'Sara')),
        ),
        gameRepositoryProvider.overrideWithValue(games),
        drawRepositoryProvider.overrideWithValue(draw),
        drawNowProvider.overrideWithValue(() => _now),
        clockProvider.overrideWith((ref) => Stream.value(_now)),
        analyticsProvider.overrideWithValue(AppAnalytics((n, p) async {})),
      ],
    );
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: Routes.play,
      routes: [GoRoute(path: Routes.play, builder: (_, _) => page)],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(
          key: boundary,
          // as in app.dart
          child: Consumer(
            builder: (context, ref, _) {
              final mood = MoodTheme.forMood(ref.watch(appMoodProvider));
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.build(brightness, mood),
                themeAnimationDuration: AppMotion.mood,
                themeAnimationCurve: Curves.easeInOut,
                routerConfig: router,
                builder: (_, child) =>
                    AnimatedGradientBackground(child: child!),
              );
            },
          ),
        ),
      ),
    );
    return container;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 350));
    }
  }

  Future<Uint8List> pixels(WidgetTester tester, GlobalKey key) async =>
      (await tester.runAsync(() async {
        final box =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await box.toImage();
        final data = (await image.toByteData())!;
        image.dispose();
        return data.buffer.asUint8List();
      }))!;

  for (final brightness in Brightness.values) {
    for (final MapEntry(key: name, value: scene) in _scenes.entries) {
      testWidgets('$name looks the same in every mood (${brightness.name})', (
        tester,
      ) async {
        final key = GlobalKey();
        final container = await pump(
          tester,
          scene.page,
          brightness: brightness,
          setUp: scene.setUp,
          boundary: key,
        );
        await settle(tester);
        if (scene.act != null) {
          await scene.act!(tester);
          await settle(tester);
        }
        final before = await pixels(tester, key);
        for (final mood in Mood.values) {
          container.read(_moodNow.notifier).set(mood);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 170));
          expect(
            listEquals(await pixels(tester, key), before),
            isTrue,
            reason: 'changed while the app turns ${mood.label}',
          );
          await settle(tester);
          // The app around the game really has changed.
          final app = tester.element(
            find.byType(AnimatedGradientBackground).first,
          );
          expect(MoodTheme.of(app).mood, mood);
          expect(
            listEquals(await pixels(tester, key), before),
            isTrue,
            reason: 'changed in ${mood.label}',
          );
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets(
    'game cards on other tabs and the sheet they open keep the games\' look',
    (tester) async {
      final container = await pump(
        tester,
        Scaffold(
          body: ListView(
            children: const [
              PlaySection(),
              DateNightCard(partner: 'Sara'),
              CallPlayCard(),
            ],
          ),
        ),
      );
      container.read(_moodNow.notifier).set(Mood.sad);
      await settle(tester);
      final rose = GameTheme.data(Brightness.light).colorScheme.primary;
      for (final icon in [
        Icons.play_circle_fill_rounded,
        Icons.nightlife_rounded,
        Icons.videocam_rounded,
      ]) {
        for (final e in find.byIcon(icon).evaluate()) {
          expect((e.widget as Icon).color, rose, reason: '$icon');
        }
      }
      // The tab's own text does follow the mood.
      expect(
        Theme.of(tester.element(find.text('All games'))).colorScheme.primary,
        MoodTheme.forMood(Mood.sad).light.ink,
      );
      await tester.tap(find.byIcon(Icons.nightlife_rounded).last);
      await settle(tester);
      final sheet = tester.element(find.text('Pick your date night'));
      expect(MoodTheme.of(sheet).mood, isNull);
      expect(Theme.of(sheet).colorScheme.primary, rose);
    },
  );

  testWidgets(
    'a game invite banner keeps the games\' look, others the mood\'s',
    (tester) async {
      final container = await pump(tester, const Scaffold());
      container.read(_moodNow.notifier).set(Mood.angry);
      await settle(tester);
      for (final game in [true, false]) {
        showSoftBanner(
          tester.element(find.byType(Scaffold)),
          icon: Icons.quiz_rounded,
          title: 'Sara wants to play',
          subtitle: 'Draw & Guess',
          onTap: () {},
          game: game,
        );
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          MoodTheme.of(tester.element(find.text('Sara wants to play'))).mood,
          game ? isNull : Mood.angry,
        );
      }
      await settle(tester);
      await settle(tester);
    },
  );

  // The games' own fixed look (violet, amber fills, mint accents), whatever the mood. A change here changes
  // every game.
  test('the games\' colours are fixed', () {
    const pinned = {
      Brightness.light: [
        0xFF1E655B,
        0xFFFFFFFF,
        0xFFF4F0FF,
        0xFF1A1226,
        0xFF5E5470,
        0xFFFFFFFF,
        0xFFFFFFFF,
        0xFFA23545,
        0xFFFDF1E0,
      ],
      Brightness.dark: [
        0xFF7FD6C2,
        0xFF1A1226,
        0xFF150A30,
        0xFFF7F3FF,
        0xFFB7ABC9,
        0xFF221248,
        0xFF2C1A5C,
        0xFFFD94A2,
        0xFF4E355E,
      ],
    };
    const fills = {
      Brightness.light: [0xFFF2A93B, 0xFF1A1226, 0xFFFFC46B],
      Brightness.dark: [0xFFFFC46B, 0xFF1A1226, 0xFFFFD89A],
    };
    for (final b in Brightness.values) {
      final theme = GameTheme.data(b);
      final s = theme.colorScheme;
      expect(
        [
          s.primary,
          s.onPrimary,
          s.surface,
          s.onSurface,
          s.onSurfaceVariant,
          s.surfaceContainerLow,
          s.surfaceContainerHigh,
          s.error,
          s.secondaryContainer,
        ].map((c) => c.toARGB32()),
        pinned[b],
        reason: b.name,
      );
      final p = theme.extension<MoodPalette>()!;
      expect(
        [p.accent, p.onAccent, p.accentLight].map((c) => c.toARGB32()),
        fills[b],
      );
      // The card hairline.
      expect(
        p.border.toARGB32(),
        b == Brightness.dark ? 0x24FFFFFF : 0x26493396,
      );
      // The violet glow in the corner of the game canvas.
      expect(p.halo.toARGB32(), b == Brightness.dark ? 0x4D7A5CFF : 0x40B9A6FF);
    }
  });

  // Catches a new game that reads a mood, or a new game route nobody wrapped.
  test('nothing in the games feature reads anyone\'s mood', () {
    for (final f in Directory('lib/features/play').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final code = f.readAsStringSync();
      for (final banned in [
        'mood_providers.dart',
        'domain/mood.dart',
        'MoodTheme.forMood',
        'MoodPalette.forMood',
      ]) {
        expect(
          code.contains(banned),
          isFalse,
          reason: '${f.path} uses $banned',
        );
      }
    }
    for (final (file, screen) in [
      ('play_hub_screen', 'PlayHubScreen'),
      ('game_screen', 'GameScreen'),
    ]) {
      expect(
        File('lib/features/play/presentation/$file.dart').readAsStringSync(),
        contains('GameArea('),
        reason: screen,
      );
    }
  });
}
