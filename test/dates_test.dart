import 'package:couple/core/utils/dates.dart';
import 'package:couple/features/together/data/question_bank.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isWithinWindow', () {
    test('handles a sleep window that wraps past midnight', () {
      const start = 23 * 60, end = 7 * 60;
      expect(isWithinWindow(0, start, end), isTrue);
      expect(isWithinWindow(23 * 60 + 30, start, end), isTrue);
      expect(isWithinWindow(12 * 60, start, end), isFalse);
    });

    test('handles a same-day window', () {
      expect(isWithinWindow(14 * 60, 13 * 60, 15 * 60), isTrue);
      expect(isWithinWindow(16 * 60, 13 * 60, 15 * 60), isFalse);
    });
  });

  test('partnerLocalTime applies the UTC offset', () {
    final now = DateTime.utc(2026, 12, 8, 12);
    expect(partnerLocalTime(330, now).hour, 17); // UTC+5:30
    expect(partnerLocalTime(330, now).minute, 30);
  });

  test('questionFor is stable per day and rotates', () {
    expect(questionFor('2026-12-08'), questionFor('2026-12-08'));
    expect(questionFor('2026-12-08'), isNot(questionFor('2026-12-09')));
  });
}
