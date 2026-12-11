import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/profile/application/profile_providers.dart';
import '../firebase/firebase_providers.dart';

@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {
  // Notification payloads are displayed by the OS. Add data-only handling here if needed.
}

void registerBackgroundMessageHandler() =>
    FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);

/// Asks for permission, registers this device's FCM token under users/{uid}/devices, and buzzes on a
/// "thinking of you" tap received while the app is open.
final pushSetupProvider = Provider<void>((ref) {
  final messaging = ref.watch(messagingProvider);
  final repo = ref.watch(userRepositoryProvider);
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return;

  Future<void> setup() async {
    await messaging.requestPermission();
    // TODO: migrate to register()/onRegistered (FID direct-send) once the Admin SDK side is updated.
    // ignore: deprecated_member_use
    final token = await messaging.getToken();
    if (token != null) await repo.registerDevice(uid, token);
    await repo.removeLegacyTokens(uid);
  }

  setup().catchError((Object e) => debugPrint('Push setup failed: $e'));
  // ignore: deprecated_member_use
  final refreshSub = messaging.onTokenRefresh.listen((t) => repo.registerDevice(uid, t));
  final messageSub = FirebaseMessaging.onMessage.listen((m) {
    if (m.data['type'] == 'tap') HapticFeedback.heavyImpact();
  });
  ref.onDispose(() {
    refreshSub.cancel();
    messageSub.cancel();
  });
});
