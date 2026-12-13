import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/quiz/application/quiz_providers.dart';
import 'package:couple/features/quiz/domain/quiz.dart';
import 'package:couple/features/quiz/domain/quiz_scoring.dart';
import 'package:couple/features/quiz/domain/quiz_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quiz_fakes.dart';

void main() {
  late FakeQuizzes repo;
  late ProviderContainer c;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = FakeQuizzes();
    c = ProviderContainer(
      overrides: [
        currentUidProvider.overrideWithValue('me'),
        currentCoupleIdProvider.overrideWithValue('c1'),
        partnerIdProvider.overrideWithValue('you'),
        quizRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(c.dispose);
  });

  group('catalog', () {
    test('bundled quizzes are there at once; a published quiz joins them, a broken one is ignored', () async {
      c.listen(quizCatalogProvider, (_, _) {});
      expect(
        c.read(quizCatalogProvider).keys,
        containsAll(['little_things_v1', 'deep_talk_v1']),
      );
      c.listen(publishedQuizzesProvider, (_, _) {});
      repo.published.add([quiz, const QuizDefinition(id: 'bad', title: 'Bad')]);
      await settle();
      expect(c.read(quizCatalogProvider).containsKey('z'), isTrue);
      expect(c.read(quizCatalogProvider).containsKey('bad'), isFalse);
      expect(c.read(pickableQuizzesProvider).map((q) => q.id), contains('z'));
    });
  });

  group('hub and invites', () {
    final now = DateTime.now();
    test('sections: to answer, waiting on partner, revealed, expired', () {
      final hub = QuizHub.from('me', [
        session('invitedMe', by: 'you'),
        session('myOwnUnplayed', by: 'me'),
        session('iAnswered', by: 'me', answeredBy: ['me']),
        session('theyAnswered', by: 'you', answeredBy: ['you']),
        session('done', answeredBy: ['me', 'you'], revealed: true),
        session('old', by: 'you', at: now.subtract(const Duration(days: 4))),
      ], now);
      expect(hub.forMe.map((s) => s.id), [
        'invitedMe',
        'myOwnUnplayed',
        'theyAnswered',
      ]);
      expect(hub.waitingOnPartner.map((s) => s.id), ['iAnswered']);
      expect(hub.revealed.map((s) => s.id), ['done']);
      expect(hub.expired.map((s) => s.id), ['old']);
      expect(hub.isEmpty, isFalse);
      expect(QuizHub.from(null, [session('a')], now).isEmpty, isTrue);
    });

    test('incoming invites are the partner\'s unanswered, still-open ones', () {
      final list = openInvitesFor('me', [
        session('a', by: 'you'),
        session('b', by: 'me'),
        session('c', by: 'you', answeredBy: ['me']),
        session('d', by: 'you', at: now.subtract(const Duration(days: 5))),
        session('e', by: 'you', answeredBy: ['you']),
      ], now);
      expect(list.map((s) => s.id), ['a', 'e']);
    });

    test(
      'new invites: nothing on first load, then only the ones not seen before',
      () {
        expect(newInvites(null, [session('a')]), isEmpty);
        expect(
          newInvites(
            [session('a')],
            [session('b'), session('a')],
          ).map((s) => s.id),
          ['b'],
        );
        expect(newInvites([session('a')], [session('a')]), isEmpty);
      },
    );

    test('providers follow the live stream', () async {
      c.listen(quizSessionsProvider, (_, _) {});
      repo.sessions.add([session('a', by: 'you')]);
      await settle();
      expect(c.read(incomingQuizInvitesProvider).map((s) => s.id), ['a']);
      expect(c.read(quizHubSessionsProvider).forMe, hasLength(1));
      repo.sessions.add([
        session('a', by: 'you', answeredBy: ['me']),
      ]);
      await settle();
      expect(c.read(incomingQuizInvitesProvider), isEmpty);
    });
  });

  group('reveal', () {
    QuizAnswers answers(String uid, Map<String, dynamic> choices) =>
        QuizAnswers(id: uid, choices: choices);

    test('is not a result until both have answered, then appears live with the score', () async {
      c.listen(quizRevealProvider('s1'), (_, _) {});
      c.listen(publishedQuizzesProvider, (_, _) {});
      repo.published.add([quiz]);
      repo.sessions.add([
        session('s1', answeredBy: ['me']),
      ]);
      await settle();
      var reveal = c.read(quizRevealProvider('s1')).value!;
      expect(reveal.result, isNull); // I answered, my partner has not

      repo.sessions.add([
        session('s1', answeredBy: ['me', 'you'], revealed: true),
      ]);
      await settle();
      expect(
        c.read(quizRevealProvider('s1')).isLoading,
        isTrue,
      ); // answers still arriving

      repo.answersFor('s1/me').add(answers('me', {'q1': 1, 'q2': 'hi'}));
      repo.answersFor('s1/you').add(answers('you', {'q1': 1, 'q2': 'yo'}));
      await settle();
      reveal = c.read(quizRevealProvider('s1')).value!;
      expect(reveal.result!.score, 100);
      expect(reveal.result!.band, QuizBand.perfect);
      expect(reveal.result!.pairs[1].theirsLabel, 'yo');
    });

    test(
      'a quiz this phone does not know yields no result but does not fail',
      () async {
        c.listen(quizRevealProvider('s2'), (_, _) {});
        repo.sessions.add([
          session(
            's2',
            answeredBy: ['me', 'you'],
            revealed: true,
          ).copyWith(quizId: 'unknown_v9'),
        ]);
        repo.answersFor('s2/me').add(answers('me', {'q1': 0}));
        repo.answersFor('s2/you').add(answers('you', {'q1': 0}));
        await settle();
        final reveal = c.read(quizRevealProvider('s2')).value!;
        expect(reveal.quiz, isNull);
        expect(reveal.result, isNull);
      },
    );

    test('a withdrawn session reads as null', () async {
      c.listen(quizRevealProvider('gone'), (_, _) {});
      repo.sessions.add([]);
      await settle();
      expect(c.read(quizRevealProvider('gone')).value, isNull);
    });
  });

  group('answer controller', () {
    NotifierProvider<QuizAnswerController, QuizDraft> draft() =>
        quizAnswerControllerProvider('s1');
    QuizAnswerController ctl() =>
        c.read(quizAnswerControllerProvider('s1').notifier);

    test('records choices and written answers, moves between questions, knows when it is complete', () {
      c.listen(draft(), (_, _) {});
      expect(c.read(draft()).isComplete(quiz), isFalse);
      ctl().choose(quiz.questions[0], 1);
      expect(
        c.read(draft()).isComplete(quiz),
        isTrue,
      ); // the written one may stay blank
      ctl().write(quiz.questions[1], '  hello  ');
      expect(c.read(draft()).answers['q2'], 'hello');
      ctl().write(quiz.questions[1], '   ');
      expect(c.read(draft()).answers.containsKey('q2'), isFalse);
      ctl().next(quiz);
      ctl().next(quiz); // stays on the last question
      expect(c.read(draft()).index, 1);
      ctl().back();
      ctl().back();
      expect(c.read(draft()).index, 0);
    });

    test('ignores impossible answers', () {
      c.listen(draft(), (_, _) {});
      ctl().choose(quiz.questions[0], 5);
      ctl().choose(quiz.questions[0], -1);
      ctl().choose(quiz.questions[1], 0); // a written question takes no option
      ctl().write(quiz.questions[0], 'text'); // a choice question takes no text
      expect(c.read(draft()).answers, isEmpty);
    });

    test('limits very long text', () {
      c.listen(draft(), (_, _) {});
      ctl().write(quiz.questions[1], 'x' * 500);
      expect((c.read(draft()).answers['q2']! as String).length, 300);
    });

    test('the draft survives leaving and coming back, and is cleared after sending', () async {
      c.listen(draft(), (_, _) {});
      ctl().choose(quiz.questions[0], 1);
      ctl().next(quiz);
      await settle();
      await settle();

      final again = ProviderContainer(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          quizRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(again.dispose);
      again.listen(draft(), (_, _) {});
      await settle();
      await settle();
      expect(again.read(draft()).answers, {'q1': 1});
      expect(again.read(draft()).index, 1);

      await again
          .read(quizAnswerControllerProvider('s1').notifier)
          .submit(quiz);
      expect(repo.submitted.single, {
        'q1': 1,
        'q2': '',
      }); // blank written answers are sent as ''
      expect(again.read(draft()).answers, isEmpty);
      expect(
        (await SharedPreferences.getInstance()).getString('quiz_draft_s1'),
        isNull,
      );
    });

    test('refuses to send an incomplete quiz', () async {
      c.listen(draft(), (_, _) {});
      await expectLater(ctl().submit(quiz), throwsStateError);
      expect(repo.submitted, isEmpty);
    });

    test('a corrupt saved draft is ignored', () async {
      SharedPreferences.setMockInitialValues({'quiz_draft_s1': 'not json'});
      c.listen(draft(), (_, _) {});
      await settle();
      await settle();
      expect(c.read(draft()).answers, isEmpty);
    });
  });

  test('invite actions go through the repository', () async {
    final actions = c.read(quizInviteActionsProvider);
    expect(await actions.invite(quiz), 'new1');
    await actions.remind('s1');
    await actions.cancel('s1');
    expect(repo.events, ['invite z', 'remind s1', 'cancel s1']);
  });
}
