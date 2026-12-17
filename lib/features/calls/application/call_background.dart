import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/config/firebase_env.dart';
import '../data/call_repository.dart';
import '../data/callkit_native_call_ui.dart';
import 'call_push_handler.dart';

/// Runs when a call push arrives while the app is in the background or closed (registered in push_service.dart).
@pragma('vm:entry-point')
Future<void> handleCallPushInBackground(Map<String, dynamic> data) =>
    handleCallPush(data, CallkitNativeCallUi());

/// Runs in the plugin's own background engine when the person taps Decline on the ring screen and the app isn't
/// open. It writes the decline to the call document, so the caller sees "declined" at once instead of
/// waiting out the ring. Accepting needs the app itself, so it isn't handled here.
@pragma('vm:entry-point')
Future<void> callkitBackgroundHandler(CallEvent event) async {
  if (event is! CallEventActionCallDecline) return;
  final params = event.callKitParams;
  final coupleId = params.extra?['coupleId'];
  if (coupleId is! String) return;
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: firebaseOptionsForEnv);
    }
    // Firebase restores the signed-in user from disk; the first value is that user (or null: signed out).
    final user = await FirebaseAuth.instance.authStateChanges().first.timeout(
      const Duration(seconds: 10),
    );
    if (user == null) return;
    final repo = CallRepository(
      FirebaseFirestore.instance,
      BackendClient(FirebaseAuth.instance),
    );
    await declineRingingCall(
      repo,
      coupleId: coupleId,
      callId: params.id,
      uid: user.uid,
    );
  } catch (e) {
    debugPrint('Background decline failed: $e');
  }
}
