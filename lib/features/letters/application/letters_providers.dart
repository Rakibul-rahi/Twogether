import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/letters_repository.dart';
import '../domain/letter.dart';

final lettersRepositoryProvider = Provider<LettersRepository>(
  (ref) => LettersRepository(ref.watch(firestoreProvider)),
);

final lettersProvider = StreamProvider<List<Letter>>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(const []);
  return ref.watch(lettersRepositoryProvider).watchAll(coupleId);
});

extension LetterX on Letter {
  bool get canOpen =>
      status != LetterStatus.sealed || unlockType == UnlockType.mood;

  String hint() => switch ((status, unlockType)) {
        (LetterStatus.opened, _) => 'Opened',
        (LetterStatus.unlocked, _) => 'Ready to open',
        (_, UnlockType.mood) => 'Open whenever you need it',
        (_, UnlockType.date) => 'Unlocks on a special day',
      };
}
