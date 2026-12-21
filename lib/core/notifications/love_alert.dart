import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('couple/alert');

/// Vibration and sound for love that arrives while the app is open. On Android this is a
/// heartbeat vibration plus the phone's notification sound (native code in MainActivity); elsewhere
/// it falls back to haptics and the system alert sound. Never throws.
Future<void> playLoveAlert() async {
  try {
    await _channel.invokeMethod<void>('love');
  } on MissingPluginException {
    await _fallback();
  } on PlatformException {
    await _fallback();
  }
}

Future<void> _fallback() async {
  try {
    await HapticFeedback.heavyImpact();
    await Future<void>.delayed(const Duration(milliseconds: 160));
    await HapticFeedback.mediumImpact();
    await SystemSound.play(SystemSoundType.alert);
  } catch (_) {
    // Best effort only.
  }
}

const loveAlertPrefKey = 'love_alert_enabled';

/// The "Vibrate and play a sound for love" setting (on by default). Off: love that arrives while the app is open
/// only shows its banner.
class LoveAlertEnabled extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async =>
      (await SharedPreferences.getInstance()).getBool(loveAlertPrefKey) ?? true;

  Future<void> setEnabled(bool value) async {
    await (await SharedPreferences.getInstance()).setBool(
      loveAlertPrefKey,
      value,
    );
    state = AsyncData(value);
  }
}

final loveAlertEnabledProvider = AsyncNotifierProvider<LoveAlertEnabled, bool>(
  LoveAlertEnabled.new,
);
