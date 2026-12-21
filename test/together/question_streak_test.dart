import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/together/application/together_providers.dart';
import 'package:couple/features/together/data/questions_repository.dart';
import 'package:couple/features/together/domain/daily_question.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Only the query the streak uses; it records the range asked for.
class _Questions implements QuestionsRepository {
  _Questions(this.days);

  final List<DailyQuestion> days;
  (String, String, int)? asked;

  @override
  Future<List<DailyQuestion>> between(
    String coupleId,
    String fromKey,
    String toKey, {
    required int limit,
  }) async {
    asked = (fromKey, toKey, limit);
    return days;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

DailyQuestion _both(String id) =>
    DailyQuestion(id: id, text: 'q', answeredBy: const ['me', 'you']);

void main() {
  test(
    "Home's day streak counts days you both answered, up to today",
    () async {
      final repo = _Questions([
        _both('2026-12-17'),
        _both('2026-12-18'),
        _both('2026-12-19'),
        DailyQuestion(id: '2026-12-20', text: 'q', answeredBy: const ['me']),
        _both('2026-12-15'), // 16 is missing: the run stops there
      ]);
      final c = ProviderContainer(
        overrides: [
          currentCoupleIdProvider.overrideWithValue('c1'),
          todayKeyProvider.overrideWithValue('2026-12-20'),
          todayQuestionProvider.overrideWith((ref) => Stream.value(null)),
          questionsRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(c.dispose);
      final sub = c.listen(questionStreakProvider, (_, _) {});
      addTearDown(sub.close);

      // Today isn't answered by both yet, which doesn't break the run.
      expect(await c.read(questionStreakProvider.future), 3);
      expect(repo.asked, ('2026-10-22', '2026-12-20', 60));
    },
  );

  test('no couple, no streak (and no query)', () async {
    final repo = _Questions(const []);
    final c = ProviderContainer(
      overrides: [
        currentCoupleIdProvider.overrideWithValue(null),
        questionsRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(c.dispose);
    final sub = c.listen(questionStreakProvider, (_, _) {});
    addTearDown(sub.close);
    expect(await c.read(questionStreakProvider.future), 0);
    expect(repo.asked, isNull);
  });
}
