import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../data/pairing_repository.dart';

final pairingRepositoryProvider = Provider<PairingRepository>(
  (ref) => PairingRepository(ref.watch(firestoreProvider), ref.watch(firebaseAuthProvider), ref.watch(backendProvider)),
);

/// Invite code received through a deep link, used to pre-fill the pairing screen.
class PendingInviteCode extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? code) => state = code;
}

final pendingInviteCodeProvider = NotifierProvider<PendingInviteCode, String?>(PendingInviteCode.new);
