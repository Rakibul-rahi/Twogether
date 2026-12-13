import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/utils/dates.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/moments_repository.dart';
import '../domain/moment.dart';

final momentsRepositoryProvider = Provider<MomentsRepository>(
  (ref) => MomentsRepository(ref.watch(firestoreProvider), ref.watch(backendProvider)),
);

class SelectedDay extends Notifier<String> {
  @override
  String build() => localDateKey();

  void shift(int days) {
    final current = DateTime.parse(state);
    state = localDateKey(current.add(Duration(days: days)));
  }

  void today() => state = localDateKey();
}

final selectedDayProvider = NotifierProvider<SelectedDay, String>(SelectedDay.new);

final dayMomentsProvider = StreamProvider<List<Moment>>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(const []);
  return ref.watch(momentsRepositoryProvider).watchDay(coupleId, ref.watch(selectedDayProvider));
});

final latestPartnerMomentProvider = StreamProvider<Moment?>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final partnerId = ref.watch(partnerIdProvider);
  if (coupleId == null || partnerId == null) return Stream.value(null);
  return ref.watch(momentsRepositoryProvider).watchLatestBy(coupleId, partnerId);
});
