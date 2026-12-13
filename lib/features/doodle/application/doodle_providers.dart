import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/doodle_repository.dart';
import '../domain/doodle.dart';

final doodleRepositoryProvider = Provider<DoodleRepository>(
  (ref) => DoodleRepository(
    ref.watch(firestoreProvider),
    ref.watch(backendProvider),
  ),
);

/// The latest doodle I sent my partner.
final myDoodleProvider = StreamProvider<Doodle?>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final uid = ref.watch(currentUidProvider);
  if (coupleId == null || uid == null) return Stream.value(null);
  return ref.watch(doodleRepositoryProvider).watch(coupleId, uid);
});

/// The latest doodle the partner sent me.
final partnerDoodleProvider = StreamProvider<Doodle?>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final partnerId = ref.watch(partnerIdProvider);
  if (coupleId == null || partnerId == null) return Stream.value(null);
  return ref.watch(doodleRepositoryProvider).watch(coupleId, partnerId);
});
