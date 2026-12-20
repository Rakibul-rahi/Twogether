import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../data/user_repository.dart';
import '../domain/app_user.dart';

export '../../auth/application/auth_providers.dart' show currentUidProvider;

final userRepositoryProvider = Provider<UserRepository>(
  (ref) => UserRepository(ref.watch(firestoreProvider), ref.watch(backendProvider)),
);

final currentUserProfileProvider = StreamProvider<AppUser?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(null);
  return ref.watch(userRepositoryProvider).watchUser(uid);
});

final currentCoupleIdProvider = Provider<String?>(
  (ref) => ref.watch(currentUserProfileProvider).value?.coupleId,
);

/// Refreshes the user's timezone offset and last-active timestamp while the shell is open.
final presenceHeartbeatProvider = Provider<void>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return;
  ref.read(userRepositoryProvider).updatePresence(uid);
});
