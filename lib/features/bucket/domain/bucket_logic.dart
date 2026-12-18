import 'bucket_item.dart';

/// What the list screen shows for one filter: what's still to do, and what's done.
class BucketView {
  const BucketView({required this.todo, required this.done});

  final List<BucketItem> todo;
  final List<BucketItem> done;

  bool get isEmpty => todo.isEmpty && done.isEmpty;
}

/// [items] under [category] (null = all, which also includes categories this app doesn't know). To do:
/// newest first (an item still being saved counts as newest). Done: most recently ticked off first.
BucketView bucketView(Iterable<BucketItem> items, {BucketCategory? category}) {
  final shown = [
    for (final i in items)
      if (category == null || i.category == category) i,
  ];
  DateTime newest(DateTime? t) =>
      t ?? DateTime.fromMillisecondsSinceEpoch(8640000000000000);
  final todo = [
    for (final i in shown)
      if (!i.done) i,
  ]..sort((a, b) => newest(b.createdAt).compareTo(newest(a.createdAt)));
  final done = [
    for (final i in shown)
      if (i.done) i,
  ]..sort((a, b) => newest(b.doneAt).compareTo(newest(a.doneAt)));
  return BucketView(todo: todo, done: done);
}

/// How far along we are: items ticked off out of all of them.
class BucketProgress {
  const BucketProgress({required this.done, required this.total});

  final int done;
  final int total;

  int get left => total - done;

  /// 0..1 (0 for an empty list).
  double get fraction => total == 0 ? 0 : done / total;
}

BucketProgress bucketProgress(
  Iterable<BucketItem> items, {
  BucketCategory? category,
}) {
  var done = 0, total = 0;
  for (final i in items) {
    if (category != null && i.category != category) continue;
    total++;
    if (i.done) done++;
  }
  return BucketProgress(done: done, total: total);
}

/// A few starting points shown when adding something, to fill in the title with one tap.
const bucketIdeas = <BucketCategory, List<String>>{
  BucketCategory.places: [
    'Watch the sunrise somewhere new',
    'See the northern lights',
    'Visit a place neither of us has been',
  ],
  BucketCategory.food: [
    'Cook a new recipe together',
    'Try a street food market',
    'Bake a cake for no reason',
  ],
  BucketCategory.experiences: [
    'Go on a road trip with no plan',
    'Take a dance class',
    'Camp under the stars',
  ],
  BucketCategory.dreams: [
    'Live in another country for a year',
    'Build our dream home',
    'Learn something big together',
  ],
};

/// The title as it is saved: trimmed and cut to the 80 characters the rules allow.
String cleanBucketTitle(String title) {
  final t = title.trim();
  return t.length > 80 ? t.substring(0, 80) : t;
}
