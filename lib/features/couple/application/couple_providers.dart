import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../../profile/domain/app_user.dart';
import '../data/couple_repository.dart';
import '../domain/couple.dart';

final coupleRepositoryProvider = Provider<CoupleRepository>(
  (ref) => CoupleRepository(ref.watch(firestoreProvider), ref.watch(backendProvider)),
);

final currentCoupleProvider = StreamProvider<Couple?>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(null);
  return ref.watch(coupleRepositoryProvider).watchCouple(coupleId);
});

final partnerIdProvider = Provider<String?>((ref) {
  final uid = ref.watch(currentUidProvider);
  final couple = ref.watch(currentCoupleProvider).value;
  if (uid == null || couple == null) return null;
  return couple.partnerOf(uid);
});

final partnerProfileProvider = StreamProvider<AppUser?>((ref) {
  final partnerId = ref.watch(partnerIdProvider);
  if (partnerId == null) return Stream.value(null);
  return ref.watch(userRepositoryProvider).watchUser(partnerId);
});
