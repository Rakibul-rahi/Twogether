import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../data/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(firebaseAuthProvider),
    ref.watch(firestoreProvider),
    ref.watch(messagingProvider),
    ref.watch(backendProvider),
  ),
);

final authStateProvider = StreamProvider<User?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

/// Whether the signed-in person has confirmed their email (needed to pair). Asks Firebase, so it can fail offline;
/// invalidate it to check again. No automatic retries: the screen offers "Try again".
final emailVerifiedProvider = FutureProvider.autoDispose<bool>((ref) {
  ref.watch(currentUidProvider); // another account: ask again
  return ref.watch(authRepositoryProvider).refreshEmailVerified();
}, retry: (_, _) => null);

final currentUidProvider = Provider<String?>((ref) => ref.watch(authStateProvider).value?.uid);
