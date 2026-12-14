import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../data/call_repository.dart';
import '../domain/call.dart';
import '../domain/call_push.dart';
import 'native_call_ui.dart';

/// What to do with a call push that reaches the phone while the app is in the background or closed (the
/// background message handler runs this; with the app open the call shows by itself from Firestore).
Future<void> handleCallPush(
  Map<String, dynamic> data,
  NativeCallUi ui, {
  DateTime? now,
}) async {
  final push = parseCallPush(data);
  if (push == null) return;
  final known = await ui.activeCalls();
  switch (push.kind) {
    case CallPushKind.ring:
      if (isRingStale(push, now ?? DateTime.now())) return;
      // FCM can deliver the same message twice: one ring per call.
      if (known.any((c) => c.callId == push.callId)) return;
      await ui.showIncoming(
        callId: push.callId,
        coupleId: push.coupleId!,
        callerName: push.callerName,
        type: push.type,
      );
    case CallPushKind.missed:
      // Only a call that is still ringing here becomes a missed call. One I declined was my choice, and one that
      // rang out was already announced by the phone's own timeout.
      final ringing = known.any((c) => c.callId == push.callId && !c.accepted);
      if (!ringing) return;
      await ui.end(push.callId);
      await ui.showMissed(
        callId: push.callId,
        callerName: push.callerName,
        type: push.type,
      );
  }
}

/// Declines a ringing call by writing to its document. A refused write means the call already changed (the
/// caller hung up, or I answered somewhere else): nothing to do. Returns whether the decline was written.
Future<bool> declineRingingCall(
  CallRepository repo, {
  required String coupleId,
  required String callId,
  required String uid,
}) async {
  try {
    await repo.end(
      coupleId: coupleId,
      callId: callId,
      uid: uid,
      status: CallStatus.declined,
    );
    return true;
  } on FirebaseException catch (e) {
    if (e.code != 'permission-denied') {
      debugPrint('Declining call $callId failed: $e');
    }
    return false;
  } catch (e) {
    debugPrint('Declining call $callId failed: $e');
    return false;
  }
}
