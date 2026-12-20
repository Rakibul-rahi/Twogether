// The call screen, alone and with a game open, on every kind of phone and tablet; see app_layout_test.dart.
import 'package:couple/app/router.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/core/widgets/adaptive.dart';
import 'package:couple/features/calls/application/call_controller.dart';
import 'package:couple/features/calls/application/call_media.dart';
import 'package:couple/features/calls/domain/call.dart';
import 'package:couple/features/calls/presentation/call_actions.dart';
import 'package:couple/features/calls/presentation/call_screen.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/play/application/draw_providers.dart';
import 'package:couple/features/play/application/game_providers.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../calls/call_fakes.dart';
import '../contrast_helper.dart';
import '../layout_helper.dart';
import '../play/draw_fakes.dart';
import '../play/game_fakes.dart';
import 'shots.dart';

final _now = DateTime(2026, 12, 18, 12);

GameSession _game(GameKind kind) => GameSession(
  id: 'g1',
  kind: kind,
  packId: 'p',
  promptIds: kind == GameKind.sentence
      ? const ['s01', 's02', 's03']
      : const ['w01', 'w02', 'w03'],
  roundCount: 3,
  invitedBy: 'you',
  presence: {'me': _now, 'you': _now},
  createdAt: _now,
);

class _Call {
  late FakeCallRepository repo;
  final medias = <FakeCallMedia>[];
  late FakeGames games;
  late GoRouter router;
  final key = GlobalKey();

  Future<void> frames(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.pump();
    }
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
  }

  Future<void> pump(WidgetTester t) async {
    repo = FakeCallRepository();
    games = FakeGames()..sessions.add(const []);
    router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Consumer(
            builder: (context, ref, _) => Scaffold(
              body: Column(
                children: [
                  for (final type in CallType.values)
                    TextButton(
                      onPressed: () => startCallFromUi(context, ref, type),
                      child: Text(type.name),
                    ),
                ],
              ),
            ),
          ),
        ),
        GoRoute(path: Routes.call, builder: (_, _) => const CallScreen()),
      ],
    );
    await t.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          partnerIdProvider.overrideWithValue('you'),
          partnerProfileProvider.overrideWith(
            (ref) => Stream.value(
              const AppUser(id: 'you', displayName: 'Maximiliana'),
            ),
          ),
          routerProvider.overrideWithValue(router),
          callRepositoryProvider.overrideWithValue(repo),
          callMediaFactoryProvider.overrideWithValue(() {
            final m = FakeCallMedia();
            medias.add(m);
            return m;
          }),
          keepScreenOnProvider.overrideWithValue((_) async {}),
          callNowProvider.overrideWithValue(() => _now),
          clockProvider.overrideWith((ref) => Stream.value(_now)),
          gameRepositoryProvider.overrideWithValue(games),
          drawRepositoryProvider.overrideWithValue(FakeDraw(() => _now)),
          drawNowProvider.overrideWithValue(() => _now),
          analyticsProvider.overrideWithValue(AppAnalytics((_, _) async {})),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            ref.watch(incomingCallWatcherProvider);
            ref.watch(callNavigationProvider);
            return RepaintBoundary(
              key: key,
              child: MaterialApp.router(
                debugShowCheckedModeBanner: false,
                routerConfig: router,
                theme: AppTheme.light(MoodTheme.forMood(Mood.loved)),
                builder: (_, child) => GentleTextScale(child: child!),
              ),
            );
          },
        ),
      ),
    );
    await frames(t);
  }

  Future<void> start(WidgetTester t, String type) async {
    await t.tap(find.text(type), warnIfMissed: false);
    await frames(t);
  }

  Future<void> connect(WidgetTester t, String type) async {
    await start(t, type);
    repo.partnerAccepts('k1', answeredAt: _now);
    await frames(t);
    medias.last.emitLink(MediaLink.connected);
    await frames(t);
  }

  Future<void> play(WidgetTester t, String type, [GameKind? kind]) async {
    await connect(t, type);
    if (kind != null) games.sessions.add([_game(kind)]);
    await frames(t);
    await t.tap(find.text(kind == null ? 'Play' : 'Join').last);
    await frames(t);
    await frames(t);
  }
}

final _scenes = <String, Future<void> Function(_Call c, WidgetTester t)>{
  'ringing': (c, t) => c.start(t, 'video'),
  'ringing_voice': (c, t) => c.start(t, 'audio'),
  'incoming': (c, t) async {
    c.repo.incoming('in1');
    await c.frames(t);
  },
  'video': (c, t) => c.connect(t, 'video'),
  'voice': (c, t) => c.connect(t, 'audio'),
  'invite': (c, t) async {
    await c.connect(t, 'video');
    c.games.sessions.add([_game(GameKind.likely)]);
    await c.frames(t);
  },
  'failed': (c, t) async {
    c.repo.failIceServers = Exception('offline');
    await c.start(t, 'video');
  },
  'games': (c, t) => c.play(t, 'video'),
  'games_voice': (c, t) => c.play(t, 'audio'),
  'game': (c, t) => c.play(t, 'video', GameKind.wyr),
  'game_typing': (c, t) => c.play(t, 'video', GameKind.sentence),
};

void main() {
  setUpAll(() => loadFonts(icons: true));
  for (final MapEntry(key: name, value: scene) in _scenes.entries) {
    if (!name.contains(only)) continue;
    testWidgets('call $name fits every screen', (tester) async {
      final problems = <String>[];
      for (final d in devices) {
        d.apply(tester);
        var skipped = false;
        final found = <String>[];
        found.addAll(
          await collectOverflows(() async {
            final call = _Call();
            await call.pump(tester);
            await scene(call, tester);
            if (skipped = !applies(d)) return;
            found.addAll(
              await badLayoutAllTheWayDown(
                tester,
                () => call.frames(tester),
                shot: (p) =>
                    shoot(tester, call.key, 'call_${name}_${d.name}_$p'),
              ),
            );
          }),
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
        if (!skipped) {
          problems.addAll(found.toSet().map((p) => '${d.name}: $p'));
        }
      }
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}
