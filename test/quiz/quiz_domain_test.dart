import 'package:couple/features/quiz/data/quiz_bank.dart';
import 'package:couple/features/quiz/domain/quiz.dart';
import 'package:couple/features/quiz/domain/quiz_catalog.dart';
import 'package:couple/features/quiz/domain/quiz_scoring.dart';
import 'package:couple/features/quiz/domain/quiz_session.dart';
import 'package:flutter_test/flutter_test.dart';

QuizDefinition quiz({
  String id = 'z',
  List<QuizQuestion>? questions,
  String? supersedes,
  bool active = true,
  int order = 0,
}) => QuizDefinition(
  id: id,
  title: 'Z $id',
  supersedes: supersedes,
  active: active,
  order: order,
  questions:
      questions ??
      const [
        QuizQuestion(id: 'q1', text: 'A?', options: ['a', 'b', 'c']),
        QuizQuestion(id: 'q2', text: 'B?', options: ['x', 'y']),
        QuizQuestion(id: 'q3', text: 'Words?', type: QuizQuestionType.text),
      ],
);

QuizSession session({
  List<String> answeredBy = const [],
  bool revealed = false,
  DateTime? createdAt,
  DateTime? remindedAt,
}) => QuizSession(
  id: 's1',
  quizId: 'z',
  quizTitle: 'Z',
  questionCount: 3,
  invitedBy: 'alice',
  answeredBy: answeredBy,
  revealed: revealed,
  createdAt: createdAt,
  remindedAt: remindedAt,
);

void main() {
  group('bundled quizzes', () {
    test('are all valid, unique, and mix scored and written questions', () {
      expect(
        bundledQuizzes.map((q) => q.id).toSet().length,
        bundledQuizzes.length,
      );
      for (final q in bundledQuizzes) {
        expect(q.isValid, isTrue, reason: q.id);
        expect(q.scorableCount, greaterThanOrEqualTo(4), reason: q.id);
        expect(q.questions.length, lessThanOrEqualTo(30));
      }
    });
    test('a published quiz document parses', () {
      final q = QuizDefinition.fromJson({
        'id': 'deep_talk_v2',
        'title': 'Deep talk',
        'supersedes': 'deep_talk_v1',
        'order': 4,
        'questions': [
          {
            'id': 'q1',
            'text': 'A?',
            'type': 'mcq',
            'options': ['a', 'b'],
          },
          {'id': 'q2', 'text': 'Words?', 'type': 'text'},
        ],
      });
      expect(q.isValid, isTrue);
      expect(q.version, 1);
      expect(q.active, isTrue);
      expect(q.questions[1].type, QuizQuestionType.text);
      expect(q.scorableCount, 1);
    });
  });

  group('scoring', () {
    final z = quiz();
    test('counts matching choices, ignores written answers', () {
      final r = computeResult(
        z,
        {'q1': 1, 'q2': 0, 'q3': 'hi'},
        {'q1': 1, 'q2': 1, 'q3': 'hi'},
      );
      expect(r.matched, 1);
      expect(r.scorable, 2);
      expect(r.score, 50);
      expect(r.band, QuizBand.growing);
      expect(r.pairs[2].matched, isNull);
      expect(r.pairs[0].mineLabel, 'b');
      expect(r.pairs[1].theirsLabel, 'y');
      expect(r.pairs[2].mineLabel, 'hi');
    });
    test('is the same from either side', () {
      final a = {'q1': 2, 'q2': 1, 'q3': 'x'}, b = {'q1': 2, 'q2': 0, 'q3': ''};
      expect(computeResult(z, a, b).score, computeResult(z, b, a).score);
    });
    test('bands: 90 perfect, 70 close, 40 growing, below different', () {
      expect(QuizBand.forScore(100), QuizBand.perfect);
      expect(QuizBand.forScore(90), QuizBand.perfect);
      expect(QuizBand.forScore(89), QuizBand.close);
      expect(QuizBand.forScore(70), QuizBand.close);
      expect(QuizBand.forScore(69), QuizBand.growing);
      expect(QuizBand.forScore(40), QuizBand.growing);
      expect(QuizBand.forScore(39), QuizBand.different);
      expect(QuizBand.forScore(0), QuizBand.different);
    });
    test('everything matching is a perfect match; nothing matching is not', () {
      expect(
        computeResult(z, {'q1': 0, 'q2': 0}, {'q1': 0, 'q2': 0}).isPerfect,
        isTrue,
      );
      expect(computeResult(z, {'q1': 0, 'q2': 0}, {'q1': 1, 'q2': 1}).score, 0);
    });
    test('missing, wrong-typed or out-of-range answers never match and never crash', () {
      final r = computeResult(z, {'q1': 'oops', 'q2': 7}, {'q2': 7});
      expect(r.matched, 0); // 7 == 7, but 7 is not an option position
      expect(r.pairs[0].mineLabel, 'oops');
      expect(r.pairs[0].theirsLabel, '—');
      expect(r.pairs[1].mineLabel, '—'); // 7 is not an option position
    });
    test('a quiz with only written questions has no score', () {
      final w = quiz(
        questions: const [
          QuizQuestion(id: 'q1', text: 'W', type: QuizQuestionType.text),
        ],
      );
      final r = computeResult(w, {'q1': 'a'}, {'q1': 'a'});
      expect(r.score, isNull);
      expect(r.band, isNull);
      expect(r.isPerfect, isFalse);
    });
  });

  group('session status', () {
    final t0 = DateTime(2026, 12, 10, 12);
    test('open, halfway, revealed', () {
      expect(session(createdAt: t0).statusAt(t0), QuizStatus.open);
      expect(
        session(createdAt: t0, answeredBy: ['alice']).statusAt(t0),
        QuizStatus.halfway,
      );
      expect(
        session(
          createdAt: t0,
          answeredBy: ['alice', 'bob'],
          revealed: true,
        ).statusAt(t0),
        QuizStatus.revealed,
      );
    });
    test(
      'expires after 3 days unless revealed; a pending timestamp never expires',
      () {
        expect(
          session(createdAt: t0).statusAt(t0.add(const Duration(days: 3))),
          QuizStatus.open,
        );
        expect(
          session(createdAt: t0)
              .statusAt(t0.add(const Duration(days: 3, minutes: 1))),
          QuizStatus.expired,
        );
        expect(
          session(
            createdAt: t0,
            answeredBy: ['alice'],
          ).statusAt(t0.add(const Duration(days: 9))),
          QuizStatus.expired,
        );
        expect(
          session(
            createdAt: t0,
            answeredBy: ['a', 'b'],
            revealed: true,
          ).statusAt(t0.add(const Duration(days: 9))),
          QuizStatus.revealed,
        );
        expect(
          session().statusAt(t0.add(const Duration(days: 9))),
          QuizStatus.open,
        );
      },
    );
    test('only the inviter can remind, once a day, while still open', () {
      final s = session(createdAt: t0);
      final now = t0.add(const Duration(hours: 5));
      expect(s.canRemind('alice', now), isTrue);
      expect(s.canRemind('bob', now), isFalse);
      expect(
        session(
          createdAt: t0,
          remindedAt: now,
        ).canRemind('alice', now.add(const Duration(hours: 23))),
        isFalse,
      );
      expect(
        session(
          createdAt: t0,
          remindedAt: now,
        ).canRemind('alice', now.add(const Duration(hours: 25))),
        isTrue,
      );
      expect(s.canRemind('alice', t0.add(const Duration(days: 4))), isFalse);
      expect(
        session(
          createdAt: t0,
          answeredBy: ['alice', 'bob'],
          revealed: true,
        ).canRemind('alice', now),
        isFalse,
      );
    });
    test('answeredByUser', () {
      expect(session(answeredBy: ['bob']).answeredByUser('bob'), isTrue);
      expect(session(answeredBy: ['bob']).answeredByUser('alice'), isFalse);
    });
  });

  group('catalog', () {
    test('a published quiz overrides a bundled one with the same id; invalid ones are ignored', () {
      final bundled = [quiz(id: 'a')];
      final fixed = quiz(id: 'a').copyWith(title: 'Fixed');
      const broken = QuizDefinition(id: 'b', title: 'Broken');
      final merged = mergeCatalog(bundled, [fixed, broken]);
      expect(merged['a']!.title, 'Fixed');
      expect(merged.containsKey('b'), isFalse);
    });
    test(
      'the picker hides superseded and inactive quizzes and sorts by order',
      () {
        final catalog = mergeCatalog([
          quiz(id: 'old', order: 1),
          quiz(id: 'new', order: 5, supersedes: 'old'),
          quiz(id: 'hidden', active: false),
          quiz(id: 'first', order: 0),
        ], const []);
        expect(pickableQuizzes(catalog).map((q) => q.id), ['first', 'new']);
        expect(catalog.containsKey('old'), isTrue); // old results still open
      },
    );
    test('validity: duplicate ids, choice questions with one option, too many questions', () {
      expect(
        quiz(
          questions: const [
            QuizQuestion(id: 'q1', text: 'a', options: ['x']),
          ],
        ).isValid,
        isFalse,
      );
      expect(
        quiz(
          questions: const [
            QuizQuestion(id: 'q1', text: 'a', options: ['x', 'y']),
            QuizQuestion(id: 'q1', text: 'b', options: ['x', 'y']),
          ],
        ).isValid,
        isFalse,
      );
      expect(
        quiz(
          questions: [
            for (var i = 0; i < 31; i++)
              QuizQuestion(id: 'q$i', text: 't', options: const ['x', 'y']),
          ],
        ).isValid,
        isFalse,
      );
    });
  });
}
