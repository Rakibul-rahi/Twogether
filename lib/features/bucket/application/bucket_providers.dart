import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/bucket_repository.dart';
import '../domain/bucket_item.dart';

final bucketRepositoryProvider = Provider<BucketRepository>(
  (ref) => BucketRepository(ref.watch(firestoreProvider)),
);

/// The couple's bucket list, live (empty until paired).
final bucketItemsProvider = StreamProvider<List<BucketItem>>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(const []);
  return ref.watch(bucketRepositoryProvider).watch(coupleId);
});
