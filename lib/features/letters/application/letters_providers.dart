import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/letters_repository.dart';
import '../domain/letter.dart';

final lettersRepositoryProvider = Provider<LettersRepository>(
  (ref) => LettersRepository(ref.watch(firestoreProvider), ref.watch(backendProvider)),
);

final lettersProvider = StreamProvider<List<Letter>>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(const []);
  return ref.watch(lettersRepositoryProvider).watchAll(coupleId);
});

/// The partner's invite message to me, while it is still unopened.
final inviteLetterProvider = Provider<Letter?>((ref) {
  final uid = ref.watch(currentUidProvider);
  final letters = ref.watch(lettersProvider).value ?? const [];
  return letters
      .where((l) => l.fromInvite && l.recipientId == uid && l.status != LetterStatus.opened)
      .firstOrNull;
});

/// Set right after joining with a code that carried a message, so Home offers to open it at once.
class JustJoinedLetter extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? id) => state = id;
}

final justJoinedLetterProvider = NotifierProvider<JustJoinedLetter, String?>(JustJoinedLetter.new);

extension LetterX on Letter {
  /// Date letters can be opened once their date has passed, even before the Worker's
  /// 15-minute job marks them unlocked.
  bool get canOpen =>
      status != LetterStatus.sealed ||
      unlockType == UnlockType.mood ||
      (unlockAt != null && !unlockAt!.isAfter(DateTime.now()));

  String hint() => switch ((status, unlockType)) {
        (LetterStatus.opened, _) => 'Opened',
        (LetterStatus.unlocked, _) => 'Ready to open',
        (_, UnlockType.mood) => 'Open whenever you need it',
        (_, UnlockType.date) => 'Unlocks on a special day',
      };
}
