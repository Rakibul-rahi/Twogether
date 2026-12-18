import 'package:couple/features/play/application/game_providers.dart';
import 'package:couple/features/play/data/likely_prompts.dart';
import 'package:couple/features/play/data/sentence_prompts.dart';
import 'package:couple/features/play/data/trivia_prompts.dart';
import 'package:couple/features/play/data/wyr_prompts.dart';
import 'package:couple/features/play/domain/date_theme.dart';
import 'package:couple/features/play/domain/game_logic.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'game_fakes.dart';

final _now = DateTime(2026, 12, 18, 20);

GameSession date({
  int step = 0,
  Map<String, String> children = const {},
  DateTime? finishedAt,
}) => GameSession(
  id: 'd1',
  kind: GameKind.date,
  packId: 'cozy_v1',
  roundCount: 6,
  invitedBy: 'you',
  step: step,
  children: children,
  finishedAt: finishedAt,
  createdAt: _now,
);

void main() {
  group('themes', () {
    final known = {
      GameKind.wyr: {for (final p in wyrPrompts) p.id},
      GameKind.likely: {for (final p in likelyPrompts) p.id},
      GameKind.trivia: {for (final p in triviaPrompts) p.id},
      GameKind.sentence: {
        for (final p in [...sentencePrompts, ...sentenceExtraPrompts]) p.id,
      },
      GameKind.draw: <String>{},
    };

    test('four themes, unique ids, all with a label for analytics', () {
      expect(dateThemes.map((t) => t.id), [
        'cozy_v1',
        'world_v1',
        'throwback_v1',
        'dreams_v1',
      ]);
      expect(dateThemes.map((t) => t.id).toSet(), dateThemeIds);
      for (final t in dateThemes) {
        expect(t.title, isNotEmpty);
        expect(t.blurb, isNotEmpty);
      }
    });

    test('every step is valid: real prompts, a size the rules accept, at most 12 steps', () {
      for (final t in dateThemes) {
        expect(t.steps.length, inInclusiveRange(2, 12), reason: t.id);
        expect(
          t.steps.first,
          isA<DateActivity>(),
          reason: '${t.id} starts by setting the scene',
        );
        final last = t.steps.last;
        expect(last, isA<DateGame>());
        expect((last as DateGame).promptIds, [
          'x01',
        ], reason: '${t.id} ends with the closing question');
        for (final s in t.steps) {
          if (s is DateActivity) {
            expect(s.text.trim(), isNotEmpty);
            continue;
          }
          final g = s as DateGame;
          expect(
            known.containsKey(g.kind),
            isTrue,
            reason: '${t.id}: ${g.kind}',
          );
          for (final id in g.promptIds) {
            expect(
              known[g.kind],
              contains(id),
              reason: '${t.id} ${g.title}: $id',
            );
          }
          expect(
            g.promptIds.toSet(),
            hasLength(g.promptIds.length),
            reason: '${t.id}: repeated prompt',
          );
          if (g.kind == GameKind.draw) {
            expect(g.promptIds, isEmpty);
            expect(g.roundCount.isEven, isTrue);
          } else {
            expect(g.roundCount, inInclusiveRange(1, 30));
          }
          if (g.kind == GameKind.trivia) {
            expect(
              g.roundCount.isEven,
              isTrue,
              reason: 'trivia: the same number of questions about each of us',
            );
          }
          expect(g.packId, isNot('unknown'));
        }
      }
    });

    test('found by id; an unknown id is null', () {
      expect(dateThemeById('world_v1')!.title, 'Around the world');
      expect(dateThemeById('nope'), isNull);
    });
  });

  group('where a date stands', () {
    final theme = dateThemeById('cozy_v1')!;
    DateStepState state(
      GameSession d, {
      bool hasChild = false,
      bool over = false,
    }) => dateStepState(d, theme, hasChild: hasChild, childOver: over);

    test('an activity step', () {
      expect(state(date()), DateStepState.activity);
    });

    test('a game step: not started, playing, over', () {
      expect(state(date(step: 1)), DateStepState.notStarted);
      expect(state(date(step: 1), hasChild: true), DateStepState.playing);
      expect(
        state(date(step: 1), hasChild: true, over: true),
        DateStepState.gameOver,
      );
    });

    test('finished once marked, or past the last step', () {
      expect(state(date(step: 6)), DateStepState.finished);
      expect(state(date(step: 2, finishedAt: _now)), DateStepState.finished);
    });

    test("each step's game is found by its number", () {
      final d = date(step: 2, children: {'1': 'a', '2': 'b'});
      expect(dateChildFor(d, 1), 'a');
      expect(dateChildFor(d, 2), 'b');
      expect(dateChildFor(d, 3), isNull);
    });
  });

  group('games inside a date', () {
    GameSession child(String id) => GameSession(
      id: id,
      kind: GameKind.wyr,
      packId: 'wyr_v1',
      promptIds: const ['w01'],
      roundCount: 1,
      invitedBy: 'you',
      partOf: 'd1',
      createdAt: _now,
    );

    test('do not pop up as invites', () {
      expect(openGameInvitesFor('me', [child('c1')], _now), isEmpty);
    });

    test('are not listed in the games hub; the date is', () {
      final hub = GameHub.from('me', [date(), child('c1')], _now);
      expect(hub.yourTurn.map((s) => s.id), ['d1']);
    });

    test('a date is not one of the games started from the list', () {
      expect(GameKind.playable, isNot(contains(GameKind.date)));
      expect(GameKind.date.isDate, isTrue);
      expect(GameKind.date.analyticsLabel, 'date');
      expect(GameKind.date.title, 'Virtual Date Night');
    });
  });

  test('the closing question is never picked for an ordinary Finish My Sentence game', () async {
    final games = FakeGames();
    final c = ProviderContainer(
      overrides: [
        currentUidProvider.overrideWithValue('me'),
        currentCoupleIdProvider.overrideWithValue('c1'),
        gameRepositoryProvider.overrideWithValue(games),
      ],
    );
    addTearDown(c.dispose);
    for (var i = 0; i < 20; i++) {
      await c.read(gameActionsProvider).start(GameKind.sentence);
      expect(games.lastPromptIds, isNot(contains('x01')));
    }
    expect(
      c.read(sentenceCatalogProvider)['x01']!.text,
      'One thing I loved tonight was…',
    );
  });
}
