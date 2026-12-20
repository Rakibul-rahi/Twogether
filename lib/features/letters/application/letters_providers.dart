import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/letters_repository.dart';
import '../domain/letter.dart';

final lettersRepositoryProvider = Provider<LettersRepository>(
  (ref) => LettersRepository(
    ref.watch(firestoreProvider),
    ref.watch(backendProvider),
  ),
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
      .where(
        (l) =>
            l.fromInvite &&
            l.recipientId == uid &&
            l.status != LetterStatus.opened,
      )
      .firstOrNull;
});

extension LetterX on Letter {
  /// Date letters can be opened once their date has passed, even before the Worker's
  /// 15-minute job marks them unlocked.
  bool get canOpen =>
      status != LetterStatus.sealed ||
      unlockType == UnlockType.mood ||
      (unlockAt != null && !unlockAt!.isAfter(DateTime.now()));

  /// Whether [uid] may read the body: the author always, the recipient once they opened it.
  bool canRead(String? uid) => authorId == uid || status == LetterStatus.opened;

  String hint() => switch ((status, unlockType)) {
    (LetterStatus.opened, _) => 'Opened',
    (LetterStatus.unlocked, _) => 'Ready to open',
    (_, UnlockType.mood) => 'Open whenever you need it',
    (_, UnlockType.date) => 'Unlocks on a special day',
  };
}

/// Never retries by itself: a refused read (the rules hide an unopened letter's body) must show as an error with
/// "Try again" at once, not as a spinner while Riverpod quietly retries for most of a minute.
Duration? _noRetry(int _, Object _) => null;

/// One letter's envelope, live; null once it is gone (deleted by its author, or not in our couple). Waits for the
/// profile first, so a letter opened from a notification at cold start doesn't look missing while it loads.
final letterProvider = StreamProvider.autoDispose.family<Letter?, String>((
  ref,
  id,
) async* {
  final profile = await ref.watch(currentUserProfileProvider.future);
  final coupleId = profile?.coupleId;
  if (coupleId == null) {
    yield null;
    return;
  }
  yield* ref.watch(lettersRepositoryProvider).watchLetter(coupleId, id);
}, retry: _noRetry);

/// A letter's body. Only read it once the letter may be shown to me ([LetterX.canRead]); the rules refuse it
/// before that.
final letterContentProvider = FutureProvider.autoDispose
    .family<LetterContent?, String>((ref, id) async {
      final profile = await ref.watch(currentUserProfileProvider.future);
      final coupleId = profile?.coupleId;
      if (coupleId == null) return null;
      return ref.watch(lettersRepositoryProvider).readContent(coupleId, id);
    }, retry: _noRetry);
