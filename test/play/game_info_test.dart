import 'package:couple/features/play/domain/game_info.dart';
import 'package:couple/features/play/domain/game_logic.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:flutter_test/flutter_test.dart';

GameSession finished(String id, GameKind kind, int daysAgo, {String? partOf}) =>
    GameSession(
      id: id,
      kind: kind,
      packId: 'p',
      roundCount: 2,
      invitedBy: 'me',
      progress: const {'me': 2, 'you': 2},
      partOf: partOf,
      createdAt: DateTime.now().subtract(Duration(days: daysAgo)),
    );

void main() {
  group('the games', () {
    test(
      'every game you can start has a card, once, with something to say',
      () {
        expect(
          gameInfos.map((g) => g.kind).toSet(),
          hasLength(gameInfos.length),
        );
        for (final k in GameKind.playable.where((k) => k != GameKind.date)) {
          final info = gameInfoFor(k);
          expect(info, isNotNull, reason: '$k');
          expect(info!.description.trim(), isNotEmpty);
          expect(info.minutes, inInclusiveRange(1, 30));
        }
        expect(
          gameInfoFor(GameKind.date),
          isNull,
        ); // a date night has its own card
        expect(gameInfoFor(GameKind.unknown), isNull);
      },
    );

    test('only Draw & Guess has to be played live; the rest are played at your own pace', () {
      expect(gameInfos.where((g) => g.live).map((g) => g.kind), [
        GameKind.draw,
      ]);
    });

    test(
      'categories that have a game are listed in order, empty ones are hidden',
      () {
        expect(usedCategories().map((c) => c.label), [
          'Get to know me',
          'Quick & funny',
          'Creative',
        ]);
        expect(usedCategories(), isNot(contains(GameCategory.brain)));
      },
    );

    test('filtering by category, and by "fun on a call"', () {
      expect(gamesWhere().length, gameInfos.length);
      expect(gamesWhere(category: GameCategory.knowMe).map((g) => g.kind), [
        GameKind.sentence,
        GameKind.trivia,
      ]);
      expect(gamesWhere(category: GameCategory.creative).map((g) => g.kind), [
        GameKind.draw,
      ]);
      expect(gamesWhere(category: GameCategory.brain), isEmpty);
      final onCall = gamesWhere(onCall: true).map((g) => g.kind);
      expect(onCall, contains(GameKind.draw));
      expect(onCall, isNot(contains(GameKind.sentence)));
      expect(
        gamesWhere(
          category: GameCategory.knowMe,
          onCall: true,
        ).map((g) => g.kind),
        [GameKind.trivia],
      );
    });
  });

  group('three to feature', () {
    test('three different games', () {
      final f = featuredGames(DateTime(2026, 12, 19));
      expect(f, hasLength(3));
      expect(f.map((g) => g.kind).toSet(), hasLength(3));
    });

    test(
      'the same day shows the same three, at any hour and on either phone',
      () {
        final a = featuredGames(DateTime(2026, 12, 19, 0, 5))
            .map((g) => g.kind);
        final b = featuredGames(DateTime(2026, 12, 19, 23, 50))
            .map((g) => g.kind);
        expect(a, b);
      },
    );

    test('they change from day to day and cycle through every game', () {
      final seen = <GameKind>{};
      for (var d = 0; d < gameInfos.length; d++) {
        seen.addAll(
          featuredGames(DateTime(2026, 12, 1 + d)).map((g) => g.kind),
        );
      }
      expect(seen, gameInfos.map((g) => g.kind).toSet());
      expect(
        featuredGames(DateTime(2026, 12, 19)).first.kind,
        isNot(featuredGames(DateTime(2026, 12, 20)).first.kind),
      );
    });

    test('never more than there are', () {
      expect(
        featuredGames(DateTime(2026, 12, 19), count: 20),
        hasLength(gameInfos.length),
      );
    });
  });

  group('play again', () {
    test(
      'the newest finished game of each kind, newest first, at most three',
      () {
        final kinds = playAgainKinds([
          finished('a', GameKind.wyr, 5),
          finished('b', GameKind.trivia, 1),
          finished('c', GameKind.wyr, 2),
          finished('d', GameKind.draw, 3),
          finished('e', GameKind.sentence, 4),
        ], 'me');
        expect(kinds, [GameKind.trivia, GameKind.wyr, GameKind.draw]);
      },
    );

    test('left out: unfinished games, date nights, the games inside them, newer-version games', () {
      final kinds = playAgainKinds([
        GameSession(
          id: 'open',
          kind: GameKind.likely,
          packId: 'p',
          roundCount: 2,
          invitedBy: 'me',
          progress: const {'me': 2},
          createdAt: DateTime.now(),
        ),
        finished('date', GameKind.date, 1),
        finished('inside', GameKind.wyr, 1, partOf: 'date'),
        finished('future', GameKind.unknown, 1),
      ], 'me');
      expect(kinds, isEmpty);
    });

    test('nothing finished yet is an empty row', () {
      expect(playAgainKinds(const [], 'me'), isEmpty);
    });
  });
}
