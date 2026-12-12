import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/clock.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../domain/mood.dart';

/// The partner's current mood (null when unset, expired or unpaired).
final partnerMoodProvider = Provider<Mood?>((ref) {
  final now = ref.watch(clockProvider).value ?? DateTime.now();
  return currentMood(ref.watch(partnerProfileProvider).value, now);
});

/// My own current mood.
final myMoodProvider = Provider<Mood?>((ref) {
  final now = ref.watch(clockProvider).value ?? DateTime.now();
  return currentMood(ref.watch(currentUserProfileProvider).value, now);
});

/// The mood that colours the whole app, or null for the normal rose theme.
final appMoodProvider = Provider<Mood?>((ref) {
  final now = ref.watch(clockProvider).value ?? DateTime.now();
  final paired = ref.watch(currentCoupleIdProvider) != null;
  if (!paired) return null;
  return sharedMood(ref.watch(currentUserProfileProvider).value, ref.watch(partnerProfileProvider).value, now);
});
