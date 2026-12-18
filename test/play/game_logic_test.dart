import 'dart:math';

import 'package:couple/features/play/data/likely_prompts.dart';
import 'package:couple/features/play/data/sentence_prompts.dart';
import 'package:couple/features/play/data/trivia_prompts.dart';
import 'package:couple/features/play/data/wyr_prompts.dart';
import 'package:couple/features/play/domain/game_logic.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 12, 18, 12);

GameSession game({
  String id = 'g1',
  String by = 'you',
  Map<String, int> progress = const {},
  int rounds = 3,
  GameStatus status = GameStatus.open,
  DateTime? at,
  GameKind kind = GameKind.wyr,
}) => GameSession(
  id: id,
  kind: kind,
  packId: 'wyr_v1',
  promptIds: [for (var i = 0; i < rounds; i++) 'w0${i + 1}'],
  roundCount: rounds,
  invitedBy: by,
  progress: progress,
  status: status,
  createdAt: at ?? _now.subtract(const Duration(hours: 1)),
);

void main() {
  group('phaseFor', () {
    test('my turn until I have answered every round', () {
      expect(phaseFor(game(), 'me', _now), GamePhase.yourTurn);
      expect(
        phaseFor(game(progress: {'me': 2}), 'me', _now),
        GamePhase.yourTurn,
      );
    });

    test('waiting for the partner once I am done and they are not', () {
      expect(
        phaseFor(game(progress: {'me': 3}), 'me', _now),
        GamePhase.waitingForPartner,
      );
      expect(
        phaseFor(game(progress: {'me': 3, 'you': 1}), 'me', _now),
        GamePhase.waitingForPartner,
      );
    });

    test('finished only when both have answered every round', () {
      expect(
        phaseFor(game(progress: {'me': 3, 'you': 3}), 'me', _now),
        GamePhase.finished,
      );
      expect(
        phaseFor(game(progress: {'me': 3, 'you': 3}), 'you', _now),
        GamePhase.finished,
      );
      expect(
        phaseFor(game(progress: {'me': 3}), 'you', _now),
        GamePhase.yourTurn,
      );
    });

    test(
      'ended and expired games are over, but a finished game stays finished',
      () {
        expect(
          phaseFor(game(status: GameStatus.ended), 'me', _now),
          GamePhase.ended,
        );
        final old = _now.subtract(const Duration(days: 4));
        expect(phaseFor(game(at: old), 'me', _now), GamePhase.expired);
        expect(
          phaseFor(game(at: old, progress: {'me': 3, 'you': 3}), 'me', _now),
          GamePhase.finished,
        );
        expect(
          phaseFor(
            game(status: GameStatus.ended, progress: {'me': 3, 'you': 3}),
            'me',
            _now,
          ),
          GamePhase.finished,
        );
      },
    );

    test('the invite lifetime is 3 days, measured from the server stamp', () {
      final at = _now
          .subtract(const Duration(days: 3))
          .subtract(const Duration(minutes: 1));
      expect(phaseFor(game(at: at), 'me', _now), GamePhase.expired);
      expect(
        phaseFor(game(at: _now.subtract(const Duration(days: 2))), 'me', _now),
        GamePhase.yourTurn,
      );
      // not stamped yet (just created on this phone)
      expect(
        phaseFor(game().copyWith(createdAt: null), 'me', _now),
        GamePhase.yourTurn,
      );
    });
  });

  group('summarize', () {
    test('counts matches over the rounds both of us have answered', () {
      final s = summarize(const [
        RoundPicks(round: 0, mine: 0, theirs: 0),
        RoundPicks(round: 1, mine: 0, theirs: 1),
        RoundPicks(round: 2, mine: 1, theirs: null),
        RoundPicks(round: 3, mine: null, theirs: null),
      ]);
      expect(s.revealed, 2);
      expect(s.matches, 1);
      expect(s.percent, 50);
      expect(s.complete, isFalse);
    });

    test('no score until a round is revealed; complete when all are', () {
      expect(summarize(const [RoundPicks(round: 0, mine: 1)]).percent, isNull);
      final done = summarize(const [
        RoundPicks(round: 0, mine: 1, theirs: 1),
        RoundPicks(round: 1, mine: 0, theirs: 0),
      ]);
      expect(done.complete, isTrue);
      expect(done.percent, 100);
      expect(summarize(const []).complete, isFalse);
    });

    test('a pick that is not readable yet never counts as a match', () {
      expect(const RoundPicks(round: 0, mine: 0).matched, isFalse);
      expect(const RoundPicks(round: 0, theirs: 0).revealed, isFalse);
    });

    test('headlines follow the bands', () {
      expect(matchHeadline(100), 'Practically the same person');
      expect(matchHeadline(90), 'Practically the same person');
      expect(matchHeadline(70), 'So in sync');
      expect(matchHeadline(40), 'Different, in a good way');
      expect(matchHeadline(39), 'Opposites attract');
    });
  });

  group('pickPrompts', () {
    final all = [for (var i = 0; i < 12; i++) 'p$i'];

    test('picks the requested number, without repeats', () {
      final ids = pickPrompts(all, 10, random: Random(1));
      expect(ids, hasLength(10));
      expect(ids.toSet(), hasLength(10));
    });

    test('avoids recent prompts while fresh ones last', () {
      final recent = {for (var i = 0; i < 8; i++) 'p$i'};
      final ids = pickPrompts(all, 4, recent: recent, random: Random(2));
      expect(ids.toSet(), {'p8', 'p9', 'p10', 'p11'});
    });

    test('falls back to recent ones when the pool is small', () {
      final ids = pickPrompts(
        all,
        10,
        recent: {for (var i = 0; i < 8; i++) 'p$i'},
        random: Random(3),
      );
      expect(ids, hasLength(10));
      expect(ids.toSet(), hasLength(10));
      expect(ids.take(4).toSet(), {'p8', 'p9', 'p10', 'p11'});
    });

    test('never returns more than exist', () {
      expect(pickPrompts(['a', 'b'], 10), hasLength(2));
    });

    test('the bundled pack has unique ids and two real options each', () {
      expect(wyrPrompts.map((p) => p.id).toSet(), hasLength(wyrPrompts.length));
      expect(wyrPrompts.length, greaterThanOrEqualTo(10));
      for (final p in wyrPrompts) {
        expect(p.a.trim(), isNotEmpty);
        expect(p.b.trim(), isNotEmpty);
        expect(p.a, isNot(p.b));
      }
    });
  });

  group('invites', () {
    test('only my partner\'s open games that I have not started', () {
      final list = [
        game(id: 'a'),
        game(id: 'mine', by: 'me'),
        game(id: 'started', progress: {'me': 1}),
        game(id: 'done', progress: {'me': 3, 'you': 3}),
        game(id: 'old', at: _now.subtract(const Duration(days: 5))),
        game(id: 'ended', status: GameStatus.ended),
        game(id: 'future', kind: GameKind.unknown),
      ];
      expect(openGameInvitesFor('me', list, _now).map((g) => g.id), ['a']);
    });

    test('newGames reports only games that were not there before, and nothing on the first load', () {
      final a = game(id: 'a'), b = game(id: 'b');
      expect(newGames(null, [a, b]), isEmpty);
      expect(newGames([a], [a, b]).map((g) => g.id), ['b']);
      expect(newGames([a, b], [a, b]), isEmpty);
    });
  });

  group('GameSession json', () {
    test(
      'reads what the app writes, and survives a kind from a newer version',
      () {
        final s = GameSession.fromJson({
          'id': 'g1',
          'kind': 'wyr',
          'packId': 'wyr_v1',
          'promptIds': ['w01'],
          'roundCount': 1,
          'invitedBy': 'a',
          'progress': {'a': 1},
          'status': 'open',
        });
        expect(s.kind, GameKind.wyr);
        expect(s.doneBy('a'), 1);
        expect(s.doneBy('b'), 0);
        final future = GameSession.fromJson({
          'id': 'g2',
          'kind': 'draw_v2',
          'packId': 'x',
          'roundCount': 1,
          'invitedBy': 'a',
          'status': 'paused',
        });
        expect(future.kind, GameKind.unknown);
        expect(future.status, GameStatus.unknown);
      },
    );
  });

  test('the Who Is More Likely To pack has unique ids and real text', () {
    expect(
      likelyPrompts.map((p) => p.id).toSet(),
      hasLength(likelyPrompts.length),
    );
    expect(likelyPrompts.length, greaterThanOrEqualTo(10));
    expect(
      likelyPrompts.map((p) => p.text).toSet(),
      hasLength(likelyPrompts.length),
    );
    for (final p in likelyPrompts) {
      expect(p.text.trim(), isNotEmpty);
    }
  });

  test('every playable kind has a title, a blurb and an analytics label', () {
    expect(GameKind.playable, [
      GameKind.wyr,
      GameKind.likely,
      GameKind.sentence,
      GameKind.trivia,
      GameKind.draw,
    ]);
    for (final k in GameKind.playable) {
      expect(k.title, isNotEmpty);
      expect(k.blurb, isNotEmpty);
      expect(k.analyticsLabel, isNot('other'));
    }
  });

  test(
    'the Finish My Sentence pack has unique ids and open-ended starters',
    () {
      expect(
        sentencePrompts.map((p) => p.id).toSet(),
        hasLength(sentencePrompts.length),
      );
      expect(sentencePrompts.length, greaterThanOrEqualTo(10));
      expect(
        sentencePrompts.map((p) => p.text).toSet(),
        hasLength(sentencePrompts.length),
      );
      for (final p in sentencePrompts) {
        expect(p.text.trim(), isNotEmpty);
        expect(p.text.endsWith('…'), isTrue, reason: p.text);
      }
    },
  );

  group('written answers', () {
    test(
      'a round is revealed when both have written, and is never a "match"',
      () {
        expect(
          const RoundPicks(round: 0, mineText: 'a', theirsText: 'a').revealed,
          isTrue,
        );
        expect(
          const RoundPicks(round: 0, mineText: 'a', theirsText: 'a').matched,
          isFalse,
        );
        expect(const RoundPicks(round: 0, mineText: 'a').revealed, isFalse);
        expect(const RoundPicks(round: 0, theirsText: 'a').revealed, isFalse);
      },
    );

    test('free text is only for the sentence game', () {
      expect(GameKind.sentence.isFreeText, isTrue);
      expect(GameKind.wyr.isFreeText, isFalse);
      expect(GameKind.likely.isFreeText, isFalse);
    });

    test('a pick reads text or a choice from the document', () {
      expect(GamePick.fromJson({'id': '0_a', 'text': 'hello'}).text, 'hello');
      expect(GamePick.fromJson({'id': '0_a', 'value': 1}).value, 1);
    });
  });

  group('couple trivia', () {
    test('the pack has unique ids and four distinct options each', () {
      expect(
        triviaPrompts.map((p) => p.id).toSet(),
        hasLength(triviaPrompts.length),
      );
      expect(triviaPrompts.length, greaterThanOrEqualTo(10));
      expect(
        triviaPrompts.map((p) => p.topic).toSet(),
        hasLength(triviaPrompts.length),
      );
      for (final p in triviaPrompts) {
        expect(p.topic.trim(), isNotEmpty);
        expect(p.options, hasLength(4));
        expect(p.options.toSet(), hasLength(4), reason: p.topic);
      }
    });

    test('rounds alternate, starting with whoever started the game', () {
      final mine = game(by: 'me');
      expect(
        [for (var r = 0; r < 4; r++) roundIsAboutMe(mine, r, 'me')],
        [true, false, true, false],
      );
      final theirs = game(by: 'you');
      expect(
        [for (var r = 0; r < 4; r++) roundIsAboutMe(theirs, r, 'me')],
        [false, true, false, true],
      );
      // both phones agree: a round is about me exactly when it is not about my partner
      for (var r = 0; r < 4; r++) {
        expect(
          roundIsAboutMe(mine, r, 'me'),
          isNot(roundIsAboutMe(mine, r, 'you')),
        );
      }
    });

    test('scores each of us on the rounds about the other, over revealed rounds only', () {
      final g = game(by: 'me', rounds: 4);
      final s = triviaScore(g, const [
        RoundPicks(round: 0, mine: 1, theirs: 1), // about me, Sara knew
        RoundPicks(round: 1, mine: 2, theirs: 3), // about Sara, I missed
        RoundPicks(round: 2, mine: 0, theirs: 1), // about me, Sara missed
        RoundPicks(round: 3, mine: 2), // about Sara, not revealed yet
      ], 'me');
      expect((s.iKnew, s.iGuessed), (0, 1));
      expect((s.theyKnew, s.theyGuessed), (1, 2));
      expect(s.total, 1);
      expect(s.answered, 3);
    });
  });
}
