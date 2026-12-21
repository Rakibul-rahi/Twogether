import 'package:couple/features/doodle/domain/doodle_canvas.dart';

import 'dart:math';

import 'package:couple/features/play/data/draw_words.dart';
import 'package:couple/features/play/domain/draw_level.dart';
import 'package:couple/features/play/domain/draw_logic.dart';
import 'package:couple/features/play/domain/draw_models.dart';
import 'package:couple/features/play/domain/game_logic.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

final _t0 = DateTime(2026, 12, 18, 12);

GameSession live({
  String by = 'me',
  int rounds = 4,
  GameStatus status = GameStatus.open,
  DateTime? finishedAt,
  Map<String, DateTime> presence = const {},
}) => GameSession(
  id: 'g1',
  kind: GameKind.draw,
  packId: 'draw_v1',
  roundCount: rounds,
  invitedBy: by,
  status: status,
  finishedAt: finishedAt,
  presence: presence,
  createdAt: _t0,
);

DrawRound round(
  int n, {
  DrawRoundStatus status = DrawRoundStatus.drawing,
  DateTime? start,
  DateTime? solved,
}) => DrawRound(
  id: '$n',
  drawerId: n.isEven ? 'me' : 'you',
  status: status,
  startedAt: start ?? _t0,
  solvedAt: solved,
);

DrawGuess guess(String text, {String by = 'you'}) =>
    DrawGuess(id: text, authorId: by, text: text);

void main() {
  group('turns', () {
    test('the one who started draws the even rounds', () {
      expect(
        [for (var r = 0; r < 4; r++) iDrawRound(live(), r, 'me')],
        [true, false, true, false],
      );
      expect(
        [for (var r = 0; r < 4; r++) iDrawRound(live(by: 'you'), r, 'me')],
        [false, true, false, true],
      );
      for (var r = 0; r < 6; r++) {
        expect(
          iDrawRound(live(), r, 'me'),
          isNot(iDrawRound(live(), r, 'you')),
        );
      }
    });

    test('a game is 6 rounds, 3 each', () {
      expect(drawRounds, 6);
      expect(drawRounds.isEven, isTrue);
    });
  });

  group('timer', () {
    test('counts down from 75 seconds and stops at zero', () {
      expect(drawRemaining(_t0, _t0), const Duration(seconds: 75));
      expect(
        drawRemaining(_t0, _t0.add(const Duration(seconds: 30))),
        const Duration(seconds: 45),
      );
      expect(
        drawRemaining(_t0, _t0.add(const Duration(seconds: 75))),
        Duration.zero,
      );
      expect(
        drawRemaining(_t0, _t0.add(const Duration(minutes: 5))),
        Duration.zero,
      );
    });

    test(
      'a phone whose clock is behind never shows more than the round length',
      () {
        expect(
          drawRemaining(_t0, _t0.subtract(const Duration(seconds: 20))),
          const Duration(seconds: 75),
        );
      },
    );
  });

  group('points', () {
    int at(int seconds) => drawPoints(_t0, _t0.add(Duration(seconds: seconds)));

    test('10 for a quick one, one less every 8 seconds, never below 2', () {
      expect(at(0), 10);
      expect(at(7), 10);
      expect(at(8), 9);
      expect(at(31), 7);
      expect(at(40), 5);
      expect(at(63), 3);
      expect(at(64), 2);
      expect(at(75), 2);
      expect(at(200), 2);
    });

    test(
      'a solve stamped before the start (clock noise) still scores the maximum',
      () {
        expect(drawPoints(_t0, _t0.subtract(const Duration(seconds: 3))), 10);
      },
    );

    test('the team score adds up solved rounds only', () {
      final rounds = [
        round(
          0,
          status: DrawRoundStatus.solved,
          solved: _t0.add(const Duration(seconds: 5)),
        ),
        round(1, status: DrawRoundStatus.timeout),
        round(
          2,
          status: DrawRoundStatus.solved,
          solved: _t0.add(const Duration(seconds: 40)),
        ),
        round(3), // running
      ];
      expect(drawTeamScore(rounds), 10 + 5);
      expect(drawTeamScore(const []), 0);
    });

    test('shorter rounds lose points at the same pace for their length', () {
      int easy(int s) => drawPoints(
        _t0,
        _t0.add(Duration(seconds: s)),
        length: DrawLevel.easy.roundLength,
      );
      expect(easy(0), 10);
      expect(easy(4), 10); // 6.7 s of 75
      expect(easy(5), 9); // 8.3 s of 75
      expect(easy(24), 5); // 40 s of 75
      expect(easy(45), 2);
    });

    test(
      'a solved bonus word earns its bonus; an unsolved one earns nothing',
      () {
        final rounds = [
          round(
            0,
            status: DrawRoundStatus.solved,
            solved: _t0.add(const Duration(seconds: 5)),
          ),
          round(1, status: DrawRoundStatus.timeout),
          round(
            2,
            status: DrawRoundStatus.solved,
            solved: _t0.add(const Duration(seconds: 40)),
          ),
        ];
        expect(
          drawTeamScore(rounds, bonusRounds: {0, 1}, bonus: drawBonusPoints),
          10 + 3 + 5,
        );
        expect(drawRoundPoints(rounds[1], bonusPoints: 3), 0);
      },
    );

    test('a skip is judged against the level\'s length', () {
      final r = DrawRound(
        id: '0',
        drawerId: 'me',
        status: DrawRoundStatus.timeout,
        startedAt: _t0,
        endedAt: _t0.add(const Duration(seconds: 50)),
      );
      expect(drawSkipped(r), isTrue);
      expect(drawSkipped(r, length: DrawLevel.easy.roundLength), isFalse);
    });
  });

  group('levels', () {
    test('each level is stored as its own pack id and read back', () {
      for (final l in DrawLevel.values) {
        expect(DrawLevel.fromPackId(l.packId), l);
      }
      expect(DrawLevel.classic.packId, 'draw_v1'); // games already started
      expect(DrawLevel.fromPackId('draw_future'), DrawLevel.classic);
      expect(DrawLevel.startable, [
        DrawLevel.easy,
        DrawLevel.medium,
        DrawLevel.hard,
      ]);
    });

    test(
      'rounds last 45, 60 and 75 seconds, never more than the rules allow',
      () {
        expect(DrawLevel.easy.roundLength, const Duration(seconds: 45));
        expect(DrawLevel.medium.roundLength, const Duration(seconds: 60));
        expect(DrawLevel.hard.roundLength, const Duration(seconds: 75));
        for (final l in DrawLevel.values) {
          expect(l.roundLength <= drawRoundLength, isTrue);
        }
      },
    );

    test('pack ids fit the rules (1 to 60 characters)', () {
      for (final l in DrawLevel.values) {
        expect(l.packId.length, inInclusiveRange(1, 60));
      }
    });
  });

  group('word choices', () {
    test('two level words and one bonus word, none already played', () {
      final pool = ['a', 'b', 'c', 'd'];
      for (var seed = 0; seed < 20; seed++) {
        final c = pickDrawChoices(
          pool: pool,
          bonusPool: const ['x', 'y'],
          avoid: {'a', 'b', 'x'},
          rng: Random(seed),
        );
        expect(c.words.toSet(), {'c', 'd'});
        expect(c.bonus, 'y');
      }
    });

    test('played words come back once the fresh ones run out', () {
      final c = pickDrawChoices(
        pool: const ['a', 'b', 'c'],
        bonusPool: const ['x'],
        avoid: {'a', 'b', 'x'},
        rng: Random(1),
      );
      expect(c.words, hasLength(2));
      expect(c.words.first, 'c');
      expect(c.words.toSet(), hasLength(2));
      expect(c.bonus, 'x');
    });

    test('no bonus pool, no bonus word', () {
      final c = pickDrawChoices(
        pool: drawClassicWords,
        bonusPool: const [],
        avoid: const {},
        rng: Random(1),
      );
      expect(c.bonus, isNull);
      expect(c.words, hasLength(2));
    });
  });

  group('guessing', () {
    test('ignores case, punctuation and a/an/the', () {
      const word = 'a penguin on a bike';
      for (final g in [
        'penguin on bike',
        'A Penguin on a bike!',
        'the penguin on the bike',
        '  PENGUIN   on bike ',
      ]) {
        expect(guessMatches(g, word), isTrue, reason: g);
      }
    });

    test('ignores spaces, so a word written as one counts', () {
      expect(guessMatches('icecream', 'Ice cream'), isTrue);
      expect(guessMatches('ferris-wheel', 'Ferris wheel'), isTrue);
      expect(guessMatches('Roller Coaster!', 'Roller coaster'), isTrue);
      expect(guessMatches('rollercoster', 'Roller coaster'), isTrue);
    });

    test('forgives one typo on longer words, not on short ones', () {
      expect(
        guessMatches('pengiun on bike', 'a penguin on a bike'),
        isFalse,
      ); // swap = 2 edits
      expect(guessMatches('penguin on bik', 'a penguin on a bike'), isTrue);
      expect(guessMatches('penguinn on bike', 'a penguin on a bike'), isTrue);
      expect(guessMatches('cot', 'a cat'), isFalse); // too short to forgive
    });

    test('wrong, partial or empty guesses do not match', () {
      expect(guessMatches('penguin', 'a penguin on a bike'), isFalse);
      expect(guessMatches('a bike', 'a penguin on a bike'), isFalse);
      expect(guessMatches('', 'a penguin on a bike'), isFalse);
      expect(guessMatches('a the', 'a penguin on a bike'), isFalse);
      expect(guessMatches('dog', ''), isFalse);
    });

    test(
      'the bundled words are unique, readable and not too long for the rules',
      () {
        final lists = [
          drawEasyWords,
          drawMediumWords,
          drawHardWords,
          drawBonusWords,
          drawClassicWords,
        ];
        for (final list in lists) {
          expect(list.length, greaterThanOrEqualTo(20));
          for (final w in list) {
            expect(w.trim(), w);
            expect(w.length, inInclusiveRange(3, 60));
            expect(normalizeGuess(w), isNotEmpty);
            expect(guessMatches(w, w), isTrue);
          }
        }
        // no word appears twice, in one list or across levels and bonus words
        final all = [for (final l in lists.take(4)) ...l];
        expect(all.map((w) => w.toLowerCase()).toSet(), hasLength(all.length));
        expect(drawWordsFor(DrawLevel.easy), drawEasyWords);
        expect(drawWordsFor(DrawLevel.classic), drawClassicWords);
        expect(isDrawBonusWord('Heart'), isTrue);
        expect(isDrawBonusWord('Apple'), isFalse);
        expect(isDrawBonusWord(null), isFalse);
      },
    );
  });

  group('presence', () {
    test('away when never seen or silent for more than 45 seconds', () {
      expect(partnerAway(null, _t0), isTrue);
      expect(partnerAway(_t0, _t0.add(const Duration(seconds: 44))), isFalse);
      expect(partnerAway(_t0, _t0.add(const Duration(seconds: 46))), isTrue);
    });

    test('the stamps are compared with each other, so a wrong phone clock does not matter', () {
      final s = live(
        presence: {'me': _t0.add(const Duration(seconds: 10)), 'you': _t0},
      );
      // my own phone says it's an hour later, yet the partner stamped 10 s before me: still here
      expect(
        partnerAway(
          s.lastSeen('you'),
          s.lastSeen('me') ?? _t0.add(const Duration(hours: 1)),
        ),
        isFalse,
      );
    });
  });

  group('strokes', () {
    Stroke pen(List<Offset> pts, {Color? color, double? width}) => Stroke(
      color: color ?? doodleColors[2],
      width: width ?? doodleWidths[2],
      points: pts,
    );

    test(
      'are stored as palette positions and thousandths, and read back the same',
      () {
        final s = pen(const [Offset(0, 0), Offset(0.5, 0.25), Offset(1, 1)]);
        final e = encodeStroke(s);
        expect((e.c, e.w), (2, 2));
        expect(e.pts, [0, 0, 500, 250, 1000, 1000]);
        final back = decodeStroke(
          DrawStroke(id: '0', c: e.c, w: e.w, pts: e.pts),
        );
        expect(back.color, doodleColors[2]);
        expect(back.width, doodleWidths[2]);
        expect(back.points, const [
          Offset(0, 0),
          Offset(0.5, 0.25),
          Offset(1, 1),
        ]);
      },
    );

    test(
      'a long stroke is thinned to the limit, keeping its start and end',
      () {
        final long = [for (var i = 0; i < 2000; i++) Offset(i / 1999, 0.5)];
        final e = encodeStroke(pen(long));
        expect(e.pts.length, drawMaxPoints * 2);
        expect(e.pts.take(2), [0, 500]);
        expect(e.pts.skip(e.pts.length - 2), [1000, 500]);
      },
    );

    test('a tap becomes a dot the rules accept (at least one point)', () {
      final e = encodeStroke(pen(const [Offset(0.3, 0.4)]));
      expect(e.pts, [300, 400, 300, 400]);
    });

    test('outside values are clamped, odd colours and widths fall back to the nearest', () {
      final e = encodeStroke(
        pen(
          const [Offset(-1, 2), Offset(2, -1)],
          color: const Color(0xFF123456),
          width: 0.014,
        ),
      );
      expect(e.pts, [0, 1000, 1000, 0]);
      expect(e.c, 0);
      expect(e.w, 1);
    });

    test(
      'a stored stroke with positions this app does not know still draws',
      () {
        final s = decodeStroke(
          const DrawStroke(id: '0', c: 99, w: -3, pts: [100, 100, 200, 200, 7]),
        );
        expect(s.color, doodleColors.last);
        expect(s.width, doodleWidths.first);
        expect(s.points, hasLength(2)); // the stray last number is ignored
      },
    );
  });

  group('what to do next', () {
    DrawAction? next({
      GameSession? session,
      List<DrawRound> rounds = const [],
      List<DrawGuess> guesses = const [],
      String? word,
      String me = 'me',
      Duration after = Duration.zero,
      bool here = true,
      Duration length = drawRoundLength,
    }) => nextDrawAction(
      length: length,
      session: session ?? live(),
      rounds: rounds,
      guesses: guesses,
      word: word,
      myUid: me,
      now: _t0.add(after),
      partnerHere: here,
    );

    test('the first drawer starts round 0 once the partner is in the game', () {
      expect(next(), isA<StartRound>().having((a) => a.round, 'round', 0));
      expect(next(here: false), isNull);
      expect(next(me: 'you', session: live()), isNull); // not my round
      expect(
        next(
          me: 'you',
          session: live(by: 'you'),
        ),
        isA<StartRound>(),
      );
    });

    test(
      'the other one starts round 1 after round 0 is over, and not before',
      () {
        final done = round(0, status: DrawRoundStatus.solved, solved: _t0);
        expect(
          next(me: 'you', rounds: [done]),
          isA<StartRound>().having((a) => a.round, 'round', 1),
        );
        expect(next(me: 'me', rounds: [done]), isNull);
        expect(
          next(me: 'you', rounds: [round(0)]),
          isNull,
        ); // round 0 still running
      },
    );

    test('the drawer marks the round solved when a guess from the partner is right', () {
      final r = [round(0)];
      expect(
        next(
          rounds: r,
          word: 'a penguin on a bike',
          guesses: [guess('dog'), guess('penguin on bike')],
        ),
        isA<MarkSolved>().having((a) => a.round, 'round', 0),
      );
      expect(
        next(rounds: r, word: 'a penguin on a bike', guesses: [guess('dog')]),
        isNull,
      );
      expect(
        next(rounds: r, word: null, guesses: [guess('penguin on bike')]),
        isNull,
      ); // word unknown
    });

    test('only the drawer judges, and never their own words', () {
      final r = [round(0)];
      expect(
        next(me: 'you', rounds: r, word: 'a cat', guesses: [guess('cat')]),
        isNull,
      );
      expect(
        next(
          rounds: r,
          word: 'a cat',
          guesses: [guess('cat', by: 'me')],
        ),
        isNull,
      );
    });

    test(
      'either of us ends a round after 75 seconds (plus a second of margin)',
      () {
        final r = [round(0)];
        expect(next(rounds: r, after: const Duration(seconds: 75)), isNull);
        expect(
          next(rounds: r, after: const Duration(seconds: 77)),
          isA<EndRound>(),
        );
        expect(
          next(me: 'you', rounds: r, after: const Duration(seconds: 77)),
          isA<EndRound>(),
        );
      },
    );

    test(
      'a right guess near the end still counts before the time is called',
      () {
        expect(
          next(
            rounds: [round(0)],
            word: 'a cat',
            guesses: [guess('cat')],
            after: const Duration(seconds: 90),
          ),
          isA<MarkSolved>(),
        );
      },
    );

    test('a shorter level ends its rounds sooner', () {
      final r = [round(0)];
      expect(
        next(
          rounds: r,
          after: const Duration(seconds: 47),
          length: DrawLevel.easy.roundLength,
        ),
        isA<EndRound>(),
      );
      expect(next(rounds: r, after: const Duration(seconds: 47)), isNull);
    });

    test('a round whose start is not stamped yet is not timed out', () {
      final fresh = DrawRound(id: '0', drawerId: 'me');
      expect(next(rounds: [fresh], after: const Duration(hours: 1)), isNull);
    });

    test('after the last round the game is finished, once', () {
      final all = [
        for (var i = 0; i < 4; i++)
          round(
            i,
            status: i.isEven ? DrawRoundStatus.solved : DrawRoundStatus.timeout,
            solved: _t0,
          ),
      ];
      expect(next(rounds: all), isA<FinishGame>());
      expect(
        next(
          rounds: all,
          session: live(finishedAt: _t0),
        ),
        isNull,
      );
    });

    test('nothing happens in a game that was ended', () {
      expect(next(session: live(status: GameStatus.ended)), isNull);
      expect(
        next(
          session: live(status: GameStatus.ended),
          rounds: [round(0)],
          after: const Duration(minutes: 5),
        ),
        isNull,
      );
    });
  });

  group('models', () {
    test('a finished live game is finished for the hub, and a presence map is read from timestamps', () {
      expect(phaseFor(live(finishedAt: _t0), 'me', _t0), GamePhase.finished);
      expect(phaseFor(live(), 'me', _t0), GamePhase.yourTurn);
      expect(
        phaseFor(live(status: GameStatus.ended), 'me', _t0),
        GamePhase.ended,
      );
      final s = GameSession.fromJson({
        'id': 'g',
        'kind': 'draw',
        'packId': 'draw_v1',
        'roundCount': 6,
        'invitedBy': 'a',
        'presence': {'a': _t0, 'b': null},
      });
      expect(s.kind, GameKind.draw);
      expect(s.kind.isLive, isTrue);
      expect(s.lastSeen('a'), _t0);
      expect(s.lastSeen('b'), isNull); // still being written
    });

    test('rounds, strokes and guesses are read from documents, and unknown statuses survive', () {
      expect(
        DrawRound.fromJson({'id': '3', 'drawerId': 'a', 'status': 'solved'})
            .number,
        3,
      );
      expect(
        DrawRound.fromJson({'id': '0', 'drawerId': 'a', 'status': 'paused'})
            .status,
        DrawRoundStatus.unknown,
      );
      expect(
        DrawRound.fromJson({'id': '0', 'drawerId': 'a', 'status': 'timeout'})
            .isOver,
        isTrue,
      );
      expect(DrawRound.fromJson({'id': '0', 'drawerId': 'a'}).isOver, isFalse);
      expect(
        DrawStroke.fromJson({
          'id': '2',
          'n': 2,
          'c': 1,
          'w': 0,
          'pts': [1, 2],
        }).pts,
        [1, 2],
      );
      expect(
        DrawGuess.fromJson({'id': 'x', 'authorId': 'b', 'text': 'cat'}).text,
        'cat',
      );
    });

    test('Draw & Guess is a live game with its own label', () {
      expect(GameKind.draw.title, 'Draw & Guess');
      expect(GameKind.draw.analyticsLabel, 'draw');
      expect(GameKind.draw.isLive, isTrue);
      expect(GameKind.wyr.isLive, isFalse);
      expect(GameKind.playable, contains(GameKind.draw));
    });
  });
}
