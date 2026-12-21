import 'package:couple/features/play/application/draw_providers.dart';
import 'package:couple/features/play/application/game_providers.dart';
import 'package:couple/features/play/data/draw_words.dart';
import 'package:couple/features/play/data/likely_prompts.dart';
import 'package:couple/features/play/data/wyr_prompts.dart';
import 'package:couple/features/play/domain/draw_level.dart';
import 'package:couple/features/play/domain/game_packs.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'game_fakes.dart';

void main() {
  group('parseGamePacks', () {
    test('reads every pack, sorted by id, and skips what is malformed', () {
      final packs = parseGamePacks({
        'wyr': {
          'prompts': {
            'wr002': {'a': ' Stargaze ', 'b': 'Cloud-watch'},
            'wr001': {'a': 'Tea', 'b': 'Coffee'},
            'wr003': {'a': 'Same', 'b': 'Same'}, // not a choice
            'wr004': {'a': 'Only one side'},
            'Bad Id': {'a': 'x', 'b': 'y'},
            'wr005': 'not a map',
          },
          'retired': ['w03', 7],
        },
        'likely': {
          'prompts': {
            'lr001': {'text': 'hum while cooking'},
            'lr002': {'text': '   '},
            'lr003': {'text': 'x' * 121},
          },
        },
        'trivia': {
          'prompts': {
            'tr001': {
              'topic': 'favorite tree',
              'options': ['Oak', 'Pine', 'Palm', 'Willow'],
            },
            'tr002': {
              'topic': 'three options',
              'options': ['a', 'b', 'c'],
            },
            'tr003': {
              'topic': 'repeats',
              'options': ['a', 'a', 'b', 'c'],
            },
          },
          'retired': ['t01'],
        },
        'sentence': {
          'prompts': {
            'sr001': {'text': 'The best part of today was…'},
            'sr002': {'text': 'No ellipsis'},
          },
        },
        'draw_easy': {
          'words': ['Kite', 'Kite', '', 'Teapot', 3],
          'retired': ['Sneeze'],
        },
        'draw_bonus': {
          'words': ['Ring'], // bonus words are never published
        },
      });
      expect(packs.wyr.map((p) => p.id), ['wr001', 'wr002']);
      expect(packs.wyr[1].a, 'Stargaze');
      expect(packs.likely.map((p) => p.id), ['lr001']);
      expect(packs.trivia.map((p) => p.id), ['tr001']);
      expect(packs.sentence.map((p) => p.id), ['sr001']);
      expect(packs.drawWords, {
        DrawLevel.easy: ['Kite', 'Teapot'],
      });
      expect(packs.retired, {'w03', 't01'});
      expect(packs.retiredWords, {'Sneeze'});
    });

    test('nothing published is the same as empty', () {
      final packs = parseGamePacks(const {});
      expect(packs.wyr, isEmpty);
      expect(packs.drawWords, isEmpty);
      expect(packs.retired, isEmpty);
    });
  });

  group('merging', () {
    test('a published prompt never replaces or repeats a bundled one', () {
      final merged = mergePrompts(
        likelyPrompts,
        parseGamePacks({
          'likely': {
            'prompts': {
              'l01': {'text': 'a new text for an old id'},
              'lr001': {'text': 'Cry at a movie'}, // same as l02, other case
              'lr002': {'text': 'hum while cooking'},
            },
          },
        }).likely,
        id: (p) => p.id,
        key: (p) => p.text,
      );
      expect(merged['l01']!.text, likelyPrompts.first.text);
      expect(merged.containsKey('lr001'), isFalse);
      expect(merged['lr002']!.text, 'hum while cooking');
      expect(merged.length, likelyPrompts.length + 1);
    });

    test('retired ids are left out, unless too few would remain', () {
      expect(pickableIds(['a', 'b', 'c'], {'b'}, atLeast: 2), ['a', 'c']);
      expect(pickableIds(['a', 'b', 'c'], {'a', 'b'}, atLeast: 2), [
        'a',
        'b',
        'c',
      ]);
    });

    test(
      'draw words: published extras join, retired ones go, repeats are ignored',
      () {
        final words = mergeDrawWords(
          drawEasyWords,
          ['Kite', 'apple'],
          {'Apple'},
        );
        expect(words, contains('Kite'));
        expect(words, isNot(contains('Apple')));
        expect(words, isNot(contains('apple')));
        expect(mergeDrawWords(['a', 'b', 'c'], const [], {'a', 'b'}), [
          'a',
          'b',
          'c',
        ]);
      },
    );
  });

  group('providers', () {
    late FakeGames games;
    late ProviderContainer c;

    setUp(() {
      games = FakeGames();
      c = ProviderContainer(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          gameRepositoryProvider.overrideWithValue(games),
        ],
      );
      addTearDown(c.dispose);
      c.listen(gamePacksStreamProvider, (_, _) {});
    });

    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    test('published prompts join the catalog and new games, retired ones are never picked', () async {
      await settle();
      expect(c.read(gamePacksSettledProvider), isTrue);
      expect(c.read(likelyCatalogProvider).length, likelyPrompts.length);
      final retired = [for (final p in likelyPrompts.skip(2)) p.id];
      games.packs.add({
        'likely': {
          'prompts': {
            for (var i = 1; i <= 8; i++)
              'lr00$i': {'text': 'published prompt $i'},
          },
          'retired': retired,
        },
      });
      await settle();
      expect(
        c.read(likelyCatalogProvider)['lr001']!.text,
        'published prompt 1',
      );
      // retired prompts stay readable for old games
      expect(c.read(likelyCatalogProvider).containsKey(retired.first), isTrue);
      for (var i = 0; i < 10; i++) {
        await c.read(gameActionsProvider).start(GameKind.likely);
        expect(games.lastPromptIds, hasLength(gameRounds));
        expect(
          games.lastPromptIds.toSet().intersection(retired.toSet()),
          isEmpty,
        );
      }
    });

    test('a published Would You Rather prompt shows in a game', () async {
      games.packs.add({
        'wyr': {
          'prompts': {
            'wr001': {'a': 'Stargaze', 'b': 'Cloud-watch'},
          },
        },
      });
      await settle();
      expect(c.read(wyrCatalogProvider)['wr001']!.b, 'Cloud-watch');
      expect(c.read(wyrCatalogProvider).length, wyrPrompts.length + 1);
    });

    test('an error leaves the bundled prompts and counts as settled', () async {
      final failing = ProviderContainer(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          gamePacksStreamProvider.overrideWith(
            (ref) => Stream<GamePacks>.error(Exception('permission-denied')),
          ),
        ],
      );
      addTearDown(failing.dispose);
      failing.listen(gamePacksStreamProvider, (_, _) {});
      await settle();
      expect(failing.read(gamePacksSettledProvider), isTrue);
      expect(failing.read(wyrCatalogProvider).length, wyrPrompts.length);
    });

    test('Draw & Guess offers published words for the level', () async {
      games.packs.add({
        'draw_easy': {
          'words': ['Kite'],
          'retired': [for (final w in drawEasyWords.skip(6)) w],
        },
      });
      await settle();
      expect(c.read(drawWordsProvider(DrawLevel.easy)), [
        ...drawEasyWords.take(6),
        'Kite',
      ]);
      final pick = c.read(drawWordPickerProvider);
      final offered = {
        for (var i = 0; i < 40; i++) ...pick(DrawLevel.easy, const {}).words,
      };
      expect(offered, contains('Kite'));
      expect(offered.intersection(drawEasyWords.skip(6).toSet()), isEmpty);
      // other levels are untouched
      expect(c.read(drawWordsProvider(DrawLevel.medium)), drawMediumWords);
    });
  });
}
