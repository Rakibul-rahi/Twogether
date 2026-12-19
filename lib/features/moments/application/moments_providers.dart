import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/moments_repository.dart';
import '../domain/moment.dart';

final momentsRepositoryProvider = Provider<MomentsRepository>(
  (ref) => MomentsRepository(
    ref.watch(firestoreProvider),
    ref.watch(backendProvider),
  ),
);

/// How many of the newest moments the feed loads. "Show earlier moments" adds a page.
const momentsPageSize = 20;

class MomentsLimit extends Notifier<int> {
  @override
  int build() => momentsPageSize;

  void more() => state += momentsPageSize;
}

final momentsLimitProvider = NotifierProvider<MomentsLimit, int>(
  MomentsLimit.new,
);

/// The shared feed: both your moments, newest first.
final momentsFeedProvider = StreamProvider<List<Moment>>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(const []);
  return ref
      .watch(momentsRepositoryProvider)
      .watchRecent(coupleId, ref.watch(momentsLimitProvider));
});

final latestPartnerMomentProvider = StreamProvider<Moment?>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final partnerId = ref.watch(partnerIdProvider);
  if (coupleId == null || partnerId == null) return Stream.value(null);
  return ref
      .watch(momentsRepositoryProvider)
      .watchLatestBy(coupleId, partnerId);
});
