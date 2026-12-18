import 'package:couple/features/bucket/data/bucket_repository.dart';
import 'package:couple/features/bucket/domain/bucket_item.dart';

import '../quiz/quiz_fakes.dart' show Live;

class FakeBucket implements BucketRepository {
  final items = Live<List<BucketItem>>();
  final events = <String>[];
  final added =
      <
        ({
          String title,
          BucketCategory category,
          String? note,
          List<String> photos,
        })
      >[];
  final updated =
      <
        ({
          String id,
          String title,
          BucketCategory category,
          String? note,
          List<String> photos,
        })
      >[];

  /// Makes every write fail (a test of the error message).
  Object? failWith;

  void _maybeFail() {
    if (failWith != null) throw failWith!;
  }

  @override
  Stream<List<BucketItem>> watch(String coupleId) => items.stream;

  @override
  Future<void> add(
    String coupleId,
    String uid, {
    required String title,
    required BucketCategory category,
    String? note,
    List<String> photoUrls = const [],
  }) async {
    _maybeFail();
    added.add((
      title: title,
      category: category,
      note: note,
      photos: photoUrls,
    ));
    events.add('add');
  }

  @override
  Future<void> update(
    String coupleId,
    String id, {
    required String title,
    required BucketCategory category,
    String? note,
    List<String> photoUrls = const [],
  }) async {
    _maybeFail();
    updated.add((
      id: id,
      title: title,
      category: category,
      note: note,
      photos: photoUrls,
    ));
    events.add('update $id');
  }

  @override
  Future<void> setDone(
    String coupleId,
    String id,
    String uid, {
    required bool done,
  }) async {
    _maybeFail();
    events.add('${done ? 'done' : 'undone'} $id');
  }

  @override
  Future<void> delete(String coupleId, String id) async {
    _maybeFail();
    events.add('delete $id');
  }
}
