import 'package:couple/features/bucket/domain/bucket_item.dart';
import 'package:couple/features/moments/domain/moment.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:couple/features/together/domain/daily_question.dart';
import 'package:couple/features/wrapped/domain/wrapped_logic.dart';
import 'package:flutter_test/flutter_test.dart';

// 2026-12-14 is a Monday, 2026-12-20 the Sunday after it.
final _monday = DateTime.utc(2026, 12, 14);

DailyQuestion q(String key, {bool both = true, List<String>? by}) =>
    DailyQuestion(
      id: key,
      text: 'Q $key',
      revealed: both,
      answeredBy: by ?? (both ? ['me', 'you'] : ['me']),
    );

Moment moment(
  String id, {
  String by = 'me',
  Map<String, String> reactions = const {},
  DateTime? at,
}) => Moment(
  id: id,
  authorId: by,
  type: MomentType.photo,
  storagePath: 'p',
  mediaUrl: 'u$id',
  localDateKey: '2026-12-15',
  localMinutes: 600,
  reactions: reactions,
  createdAt: at ?? _monday.add(const Duration(days: 1)),
);

GameSession game(
  String id,
  GameKind kind, {
  bool finished = true,
  DateTime? finishedAt,
}) => GameSession(
  id: id,
  kind: kind,
  packId: 'p',
  roundCount: 2,
  invitedBy: 'me',
  progress: finished && kind != GameKind.draw ? {'me': 2, 'you': 2} : {'me': 1},
  finishedAt: kind == GameKind.draw && finished
      ? (finishedAt ?? _monday)
      : null,
);

void main() {
  group('the week', () {
    test('on a Sunday it is that week; Monday to Saturday it is the week that just finished', () {
      expect(
        wrapWeekFor(DateTime.utc(2026, 12, 20, 9)).start,
        _monday,
      ); // Sunday: this week
      expect(wrapWeekFor(DateTime.utc(2026, 12, 20, 23, 59)).start, _monday);
      expect(
        wrapWeekFor(DateTime.utc(2026, 12, 21)).start,
        _monday,
      ); // Monday: the week just ended
      for (var d = 21; d <= 26; d++) {
        expect(
          wrapWeekFor(DateTime.utc(2026, 12, d, 12)).start,
          _monday,
          reason: 'Dec $d',
        );
      }
      expect(
        wrapWeekFor(DateTime.utc(2026, 12, 27)).start,
        DateTime.utc(2026, 12, 21),
      ); // next Sunday
    });

    test('works across a month and a year', () {
      final w = wrapWeekFor(DateTime.utc(2027, 1, 3, 10)); // Sunday 3 Jan 2027
      expect(w.start, DateTime.utc(2026, 12, 28));
      expect(w.firstKey, '2026-12-28');
      expect(w.lastKey, '2027-01-03');
      expect(w.label, '28 Dec – 3 Jan');
      expect(wrapWeekFor(DateTime.utc(2026, 12, 20)).label, '14–20 Dec');
    });

    test('the clock of the phone does not matter, only the UTC moment', () {
      // 21 Dec 02:00 in UTC+6 is still 20 Dec 20:00 UTC: Sunday, so still this week
      final local = DateTime.parse('2026-12-21T02:00:00+06:00');
      expect(wrapWeekFor(local).start, _monday);
      expect(isWrapDay(local), isTrue);
    });

    test('Sunday is the wrap day, and no other', () {
      expect(isWrapDay(DateTime.utc(2026, 12, 20)), isTrue);
      for (final d in [14, 15, 16, 17, 18, 19, 21]) {
        expect(isWrapDay(DateTime.utc(2026, 12, d)), isFalse, reason: 'Dec $d');
      }
    });

    test('the streak looks 60 days back from the end of the week', () {
      final w = wrapWeekFor(DateTime.utc(2026, 12, 20));
      expect(
        w.streakFromKey,
        '2026-10-22',
      ); // 20 Dec minus 59 days: 60 days in all, both ends included
      expect(wrapWeekFor(DateTime.utc(2027, 1, 3)).streakFromKey, '2026-11-05');
    });

    test('contains the whole week and nothing outside it', () {
      final w = wrapWeekFor(DateTime.utc(2026, 12, 20));
      expect(w.contains(_monday), isTrue);
      expect(w.contains(DateTime.utc(2026, 12, 20, 23, 59, 59)), isTrue);
      expect(w.contains(DateTime.utc(2026, 12, 13, 23, 59, 59)), isFalse);
      expect(w.contains(DateTime.utc(2026, 12, 21)), isFalse);
    });
  });

  group('connection streak', () {
    test('counts days in a row up to the end of the week', () {
      final qs = [
        for (final d in [20, 19, 18, 16]) q('2026-12-$d'),
      ]; // 17th missing
      expect(connectionStreak(qs, '2026-12-20'), 3);
    });

    test("a last day not answered yet doesn't break it", () {
      final qs = [
        for (final d in [19, 18, 17]) q('2026-12-$d'),
      ];
      expect(connectionStreak(qs, '2026-12-20'), 3);
    });

    test('but two missing days do', () {
      expect(
        connectionStreak([q('2026-12-18'), q('2026-12-17')], '2026-12-20'),
        0,
      );
    });

    test('a day only one of us answered does not count', () {
      final qs = [
        q('2026-12-20', both: false),
        q('2026-12-19'),
        q('2026-12-18'),
      ];
      expect(
        connectionStreak(qs, '2026-12-20'),
        2,
      ); // the 20th is waiting, the run before it counts
      expect(
        connectionStreak([
          q('2026-12-19', both: false),
          q('2026-12-18'),
        ], '2026-12-20'),
        0,
      );
    });

    test('works across month and year ends, in any order', () {
      final qs = [q('2026-12-31'), q('2027-01-02'), q('2027-01-01')];
      expect(connectionStreak(qs, '2027-01-02'), 3);
    });

    test('a day with two answers counts even if the flag was not set yet', () {
      expect(
        connectionStreak([
          q('2026-12-20', both: false, by: ['me', 'you']),
        ], '2026-12-20'),
        1,
      );
    });

    test('nothing, or a bad key, is 0', () {
      expect(connectionStreak(const [], '2026-12-20'), 0);
      expect(connectionStreak([q('2026-12-20')], 'nope'), 0);
    });
  });

  group('reactions and the favorite moment', () {
    test('the most used reaction across everyone, ties broken the same way on both phones', () {
      final ms = [
        moment('1', reactions: {'me': '❤️', 'you': '😂'}),
        moment('2', reactions: {'you': '❤️'}),
        moment('3', reactions: {'me': '😂'}),
      ];
      final t = topReaction(ms)!;
      expect(t.count, 2);
      expect(t.emoji, anyOf('❤️', '😂'));
      expect(
        topReaction(ms.reversed)!.emoji,
        t.emoji,
      ); // same answer whatever the order
    });

    test('none when nobody reacted, and empty reactions are ignored', () {
      expect(topReaction([moment('1')]), isNull);
      expect(
        topReaction([
          moment('1', reactions: {'me': ''}),
        ]),
        isNull,
      );
      expect(topReaction(const []), isNull);
    });

    test('the favorite is the one both of us reacted to, else the newest of the most reacted', () {
      final ms = [
        moment('old', reactions: {'me': '❤️'}, at: _monday),
        moment(
          'both',
          reactions: {'me': '❤️', 'you': '😍'},
          at: _monday.add(const Duration(days: 1)),
        ),
        moment(
          'new',
          reactions: {'you': '❤️'},
          at: _monday.add(const Duration(days: 3)),
        ),
        moment('plain', at: _monday.add(const Duration(days: 4))),
      ];
      expect(favoriteMoment(ms)!.moment.id, 'both');
      expect(favoriteMoment(ms)!.reactions, 2);
      expect(favoriteMoment(ms.where((m) => m.id != 'both'))!.moment.id, 'new');
    });

    test('none when nothing got a reaction', () {
      expect(favoriteMoment([moment('1'), moment('2')]), isNull);
    });
  });

  group('the week in numbers', () {
    final week = wrapWeekFor(DateTime.utc(2026, 12, 20));
    Wrapped build(WrapSource s) =>
        buildWrapped(week: week, myUid: 'me', source: s);

    test('a quiet week is quiet', () {
      final w = build(const WrapSource());
      expect(w.isQuiet, isTrue);
      expect(w.topReaction, isNull);
      expect(w.favorite, isNull);
      expect(w.topGame, isNull);
      expect(w.bestDrawScore, isNull);
    });

    test('counts only the questions that fall in the week, the streak uses the older ones too', () {
      final w = build(
        WrapSource(
          questions: [
            q('2026-12-20'),
            q('2026-12-19', both: false),
            q('2026-12-18'), // in the week
            q('2026-12-13'),
            q(
              '2026-12-12',
            ), // before the week: not counted, and the 19th broke the run
          ],
        ),
      );
      expect(w.questionDays, 3);
      expect(w.bothAnsweredDays, 2);
      expect(w.streak, 1);
      expect(w.isQuiet, isFalse);
    });

    test('a long streak reaches back before the week', () {
      final w = build(
        WrapSource(
          questions: [
            for (var d = 8; d <= 20; d++)
              q('2026-12-${d.toString().padLeft(2, '0')}'),
          ],
        ),
      );
      expect(w.streak, 13);
      expect(w.questionDays, 7);
      expect(w.bothAnsweredDays, 7);
    });

    test('games: only finished ones, by kind, and the most played', () {
      final w = build(
        WrapSource(
          games: [
            game('a', GameKind.wyr),
            game('b', GameKind.wyr),
            game('c', GameKind.trivia),
            game('d', GameKind.likely, finished: false),
            game('e', GameKind.draw),
            game('f', GameKind.unknown),
          ],
          drawScores: {'e': 17},
        ),
      );
      expect(w.gamesFinished, 4);
      expect(w.gamesByKind[GameKind.wyr], 2);
      expect(w.gamesByKind.containsKey(GameKind.likely), isFalse);
      expect(w.topGame, GameKind.wyr);
      expect(w.bestDrawScore, 17);
    });

    test('a tie between games goes to the one that comes first in the app', () {
      final w = build(
        WrapSource(
          games: [game('a', GameKind.trivia), game('b', GameKind.wyr)],
        ),
      );
      expect(w.topGame, GameKind.wyr);
    });

    test('best Draw & Guess score is the highest of the week', () {
      final w = build(const WrapSource(drawScores: {'a': 12, 'b': 31, 'c': 5}));
      expect(w.bestDrawScore, 31);
    });

    test('moments split by who posted, and the rest are plain counts', () {
      final w = build(
        WrapSource(
          moments: [
            moment('1'),
            moment('2'),
            moment('3', by: 'you', reactions: {'me': '❤️'}),
          ],
          quizzesRevealed: 2,
          milestonesAdded: 1,
          bucketDone: [const BucketItem(id: 'b', title: 'x', done: true)],
        ),
      );
      expect((w.momentsMine, w.momentsPartner, w.momentsTotal), (2, 1, 3));
      expect((w.quizzes, w.milestones, w.bucketDone), (2, 1, 1));
      expect(w.topReaction!.emoji, '❤️');
      expect(w.favorite!.moment.id, '3');
    });
  });
}
