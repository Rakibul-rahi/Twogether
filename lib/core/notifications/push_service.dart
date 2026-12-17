import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/calls/application/call_background.dart';
import '../../features/profile/application/profile_providers.dart';
import '../firebase/firebase_providers.dart';

@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {
  // Notification payloads are displayed by the OS. Data-only pushes are handled here: a call rings the phone
  // (or stops ringing and leaves a missed call). Doodles are handled natively (DoodleMessagingService.kt).
  final type = message.data['type'];
  if (type == 'call' || type == 'call_missed') {
    await handleCallPushInBackground(message.data);
  }
}

const _kPushAsked = 'push_permission_asked';

/// Whether this phone has already shown the notification permission prompt (onboarding does it with an
/// explanation; older installs ask on first launch).
Future<bool> pushPermissionAsked() async {
  try {
    return (await SharedPreferences.getInstance()).getBool(_kPushAsked) ?? false;
  } catch (_) {
    return false;
  }
}

Future<void> markPushPermissionAsked() async {
  try {
    await (await SharedPreferences.getInstance()).setBool(_kPushAsked, true);
  } catch (_) {}
}

void registerBackgroundMessageHandler() =>
    FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);

/// Asks for permission and registers this device's FCM token under users/{uid}/devices.
final pushSetupProvider = Provider<void>((ref) {
  final messaging = ref.watch(messagingProvider);
  final repo = ref.watch(userRepositoryProvider);
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return;

  Future<void> setup() async {
    // Asked once, with an explanation, during onboarding. Anyone who skipped it there isn't asked again here.
    if (!await pushPermissionAsked()) {
      await markPushPermissionAsked();
      await messaging.requestPermission();
    }
    // TODO: migrate to register()/onRegistered (FID direct-send) once the Admin SDK side is updated.
    // ignore: deprecated_member_use
    final token = await messaging.getToken();
    if (token != null) await repo.registerDevice(uid, token);
    await repo.removeLegacyTokens(uid);
  }

  setup().catchError((Object e) => debugPrint('Push setup failed: $e'));
  // ignore: deprecated_member_use
  final refreshSub = messaging.onTokenRefresh.listen((t) => repo.registerDevice(uid, t));
  // Love received while the app is open is handled by the in-app banner (features/love), which
  // listens to Firestore directly: it doesn't depend on a push arriving.
  ref.onDispose(() {
    refreshSub.cancel();
  });
});
