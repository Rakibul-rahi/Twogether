import 'package:flutter/services.dart';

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
