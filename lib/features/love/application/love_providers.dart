import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../domain/love_messages.dart';

/// Picks the line shown for incoming love (random, never the same twice in a row).
final loveMessagesProvider = Provider<LoveMessages>((ref) => LoveMessages());

/// Emits the id of each new "thinking of you" tap from the partner while the app is open.
final incomingTapProvider = StreamProvider<String>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final partnerId = ref.watch(partnerIdProvider);
  if (coupleId == null || partnerId == null) return const Stream.empty();
  return ref.watch(coupleRepositoryProvider).watchIncomingTaps(coupleId, partnerId);
});
