import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kRelayOnly = 'calls_relay_only';

/// A testing switch for dev builds (Settings): make this phone's calls use the relay server only. If a call
/// over the relay connects, the relay path works; both phones need it on for a relay-to-relay test. Off by
/// default, and never offered in production builds.
class CallRelayOnly extends Notifier<bool> {
  @override
  bool build() {
    _load();
    return false;
  }

  Future<void> _load() async {
    try {
      final on =
          (await SharedPreferences.getInstance()).getBool(_kRelayOnly) ?? false;
      if (on != state) state = on;
    } catch (_) {}
  }

  Future<void> set(bool on) async {
    state = on;
    try {
      await (await SharedPreferences.getInstance()).setBool(_kRelayOnly, on);
    } catch (_) {}
  }
}

final callRelayOnlyProvider = NotifierProvider<CallRelayOnly, bool>(
  CallRelayOnly.new,
);
