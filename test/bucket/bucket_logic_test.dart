import 'package:couple/features/bucket/domain/bucket_item.dart';
import 'package:couple/features/bucket/domain/bucket_logic.dart';
import 'package:flutter_test/flutter_test.dart';

final _t = DateTime(2026, 12, 18, 12);

BucketItem item(
  String id, {
  BucketCategory category = BucketCategory.places,
  bool done = false,
  int createdDaysAgo = 0,
  int? doneDaysAgo,
  bool pending = false,
}) => BucketItem(
  id: id,
  title: 'Item $id',
  category: category,
  done: done,
  createdAt: pending ? null : _t.subtract(Duration(days: createdDaysAgo)),
  doneAt: done ? _t.subtract(Duration(days: doneDaysAgo ?? 0)) : null,
);

void main() {
  group('view', () {
    test('to do: newest first; done: most recently ticked off first', () {
      final v = bucketView([
        item('old', createdDaysAgo: 5),
        item('new', createdDaysAgo: 1),
        item('mid', createdDaysAgo: 3),
        item('d1', done: true, doneDaysAgo: 9, createdDaysAgo: 30),
        item('d2', done: true, doneDaysAgo: 2, createdDaysAgo: 40),
      ]);
      expect(v.todo.map((i) => i.id), ['new', 'mid', 'old']);
      expect(v.done.map((i) => i.id), ['d2', 'd1']);
    });

    test('an item that is still being saved counts as the newest', () {
      final v = bucketView([
        item('a', createdDaysAgo: 0),
        item('saving', pending: true),
      ]);
      expect(v.todo.first.id, 'saving');
    });

    test(
      'a category shows only its own items; All also shows unknown ones',
      () {
        final all = [
          item('p', category: BucketCategory.places),
          item('f', category: BucketCategory.food),
          item('d', category: BucketCategory.dreams, done: true),
          item('x', category: BucketCategory.unknown),
        ];
        expect(
          bucketView(all, category: BucketCategory.food).todo.map((i) => i.id),
          ['f'],
        );
        expect(
          bucketView(
            all,
            category: BucketCategory.dreams,
          ).done.map((i) => i.id),
          ['d'],
        );
        expect(
          bucketView(all, category: BucketCategory.experiences).isEmpty,
          isTrue,
        );
        expect(bucketView(all).todo.map((i) => i.id).toSet(), {'p', 'f', 'x'});
      },
    );

    test('an empty list is empty', () {
      expect(bucketView(const []).isEmpty, isTrue);
    });
  });

  group('progress', () {
    final all = [
      item('a', done: true),
      item('b'),
      item('c', category: BucketCategory.food, done: true),
      item('d', category: BucketCategory.food, done: true),
      item('e', category: BucketCategory.food),
    ];

    test('counts ticked-off items over all of them', () {
      final p = bucketProgress(all);
      expect((p.done, p.total, p.left), (3, 5, 2));
      expect(p.fraction, closeTo(0.6, 1e-9));
    });

    test('per category', () {
      final p = bucketProgress(all, category: BucketCategory.food);
      expect((p.done, p.total), (2, 3));
      expect(bucketProgress(all, category: BucketCategory.dreams).total, 0);
    });

    test('an empty list has no progress and no division by zero', () {
      final p = bucketProgress(const []);
      expect((p.done, p.total, p.fraction), (0, 0, 0.0));
    });
  });

  group('content', () {
    test(
      'every pickable category has a label and a few ideas, none repeated',
      () {
        final seen = <String>{};
        for (final c in BucketCategory.pickable) {
          expect(c.label, isNotEmpty);
          expect(c.analyticsLabel, c.name);
          final ideas = bucketIdeas[c]!;
          expect(ideas.length, greaterThanOrEqualTo(3));
          for (final i in ideas) {
            expect(i.length, lessThanOrEqualTo(80));
            expect(seen.add(i), isTrue, reason: i);
          }
        }
        expect(
          BucketCategory.pickable,
          isNot(contains(BucketCategory.unknown)),
        );
      },
    );

    test(
      'titles are trimmed and kept within the 80 characters the rules allow',
      () {
        expect(cleanBucketTitle('  Go to Lisbon  '), 'Go to Lisbon');
        expect(cleanBucketTitle('x' * 100), hasLength(80));
      },
    );
  });

  group('documents', () {
    test(
      'read with defaults, and a category from a newer app version survives',
      () {
        final i = BucketItem.fromJson({'id': 'a', 'title': 'Lisbon'});
        expect(i.category, BucketCategory.places);
        expect(i.done, isFalse);
        expect(i.photoUrls, isEmpty);
        final future = BucketItem.fromJson({
          'id': 'b',
          'title': 'x',
          'category': 'pets',
          'done': true,
        });
        expect(future.category, BucketCategory.unknown);
        expect(future.done, isTrue);
        expect(
          BucketItem.fromJson({
            'id': 'c',
            'title': 'x',
            'photoUrls': ['u1', 'u2'],
          }).photoUrls,
          ['u1', 'u2'],
        );
      },
    );

    test('at most 4 photos', () {
      expect(bucketMaxPhotos, 4);
    });
  });
}
