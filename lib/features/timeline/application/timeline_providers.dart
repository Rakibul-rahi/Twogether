import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/timeline_repository.dart';
import '../domain/milestone.dart';

final timelineRepositoryProvider = Provider<TimelineRepository>((ref) => TimelineRepository(ref.watch(firestoreProvider)));

final milestonesProvider = StreamProvider<List<Milestone>>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(const []);
  return ref.watch(timelineRepositoryProvider).watch(coupleId);
});
