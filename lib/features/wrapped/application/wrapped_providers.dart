import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../../core/utils/clock.dart';
import '../../profile/application/profile_providers.dart';
import '../data/wrapped_repository.dart';
import '../domain/wrapped_logic.dart';

final wrappedRepositoryProvider = Provider<WrappedRepository>(
  (ref) => WrappedRepository(ref.watch(firestoreProvider)),
);

/// The week Wrapped recaps right now. Follows the clock, and only notifies when the week itself changes.
final wrapWeekProvider = Provider<WrapWeek>(
  (ref) => wrapWeekFor(ref.watch(clockProvider).value ?? DateTime.now()),
);

/// The week in numbers. Read once when the screen opens (leave and come back to refresh).
final wrappedProvider = FutureProvider.autoDispose<Wrapped>((ref) async {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final uid = ref.watch(currentUidProvider);
  final week = ref.watch(wrapWeekProvider);
  if (coupleId == null || uid == null) {
    return buildWrapped(
      week: week,
      myUid: uid ?? '',
      source: const WrapSource(),
    );
  }
  final source = await ref
      .watch(wrappedRepositoryProvider)
      .load(coupleId, week);
  return buildWrapped(week: week, myUid: uid, source: source);
});

const _seenKey = 'wrapped_seen_week';

/// The week (its first day) whose Wrapped was last opened on this phone, so Home announces each one once.
class WrappedSeen extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async =>
      (await SharedPreferences.getInstance()).getString(_seenKey);

  Future<void> markSeen(WrapWeek week) async {
    await (await SharedPreferences.getInstance()).setString(
      _seenKey,
      week.firstKey,
    );
    state = AsyncData(week.firstKey);
  }
}

final wrappedSeenProvider = AsyncNotifierProvider<WrappedSeen, String?>(
  WrappedSeen.new,
);

/// Whether Home should announce a new Wrapped: it is Sunday (UTC) and this week's hasn't been opened.
/// False while that is still being read, and if it can't be.
final wrappedAnnouncedProvider = Provider<bool>((ref) {
  final now = ref.watch(clockProvider).value ?? DateTime.now();
  if (!isWrapDay(now)) return false;
  final seen = ref.watch(wrappedSeenProvider);
  if (!seen.hasValue) return false;
  return seen.value != ref.watch(wrapWeekProvider).firstKey;
});
