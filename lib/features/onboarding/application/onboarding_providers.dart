import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../profile/application/profile_providers.dart';

const _kPending = 'onboarding_pending', _kUid = 'onboarding_uid';

/// Call right before creating an account: the account that appears next goes through onboarding.
/// (Plain functions, not controller methods, so sign-up never depends on the provider being built.)
Future<void> expectNewAccount() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPending, true);
    await prefs.remove(_kUid);
  } catch (_) {}
}

/// Call if the sign-up failed.
Future<void> cancelExpectedAccount() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kPending);
    await prefs.remove(_kUid);
  } catch (_) {}
}

/// Whether the signed-in person still has to go through onboarding. Only accounts created on this phone do:
/// [expectNewAccount] is called just before sign-up, and the account that appears next is the one it applies
/// to. People who already had an account never see it. Kept on the phone, so no server data is involved.
class OnboardingController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final uid = ref.watch(currentUidProvider);
    if (uid == null) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_kPending) != true) return false;
      final bound = prefs.getString(_kUid);
      if (bound == null) {
        await prefs.setString(_kUid, uid);
        return true;
      }
      return bound == uid;
    } catch (_) {
      return false; // never trap someone in onboarding because storage failed
    }
  }

  /// Onboarding is finished (or skipped): never show it again for this account.
  Future<void> complete() async {
    try {
      await future; // let the first load finish, or it would overwrite what we set next
    } catch (_) {}
    state = const AsyncData(false);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kPending);
      await prefs.remove(_kUid);
    } catch (_) {}
  }
}

final onboardingProvider = AsyncNotifierProvider<OnboardingController, bool>(
  OnboardingController.new,
);
