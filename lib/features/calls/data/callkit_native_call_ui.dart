import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';

import '../application/call_background.dart';
import '../application/native_call_ui.dart';
import '../domain/call.dart';

/// [NativeCallUi] on `flutter_callkit_incoming`: on Android its own full-screen incoming-call screen, lock-screen
/// ring, missed-call notification, and a foreground service (phoneCall | microphone | camera) for a call in
/// progress. Not covered by unit tests (it needs a real phone); see docs/VIDEO_CALLS_PLAN.md, section 6.
class CallkitNativeCallUi implements NativeCallUi {
  static const _appName = 'Twogether';
  static const _background = '#1B0A4B'; // brandNight
  static const _accept = '#2E9E5B';

  Future<void> _run(String what, Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      debugPrint('Call UI "$what" failed: $e');
    }
  }

  static String _label(CallType type) =>
      type == CallType.video ? 'video call' : 'voice call';

  CallKitParams _params({
    required String callId,
    required String name,
    required CallType type,
    String? coupleId,
    String? subtitle,
  }) => CallKitParams(
    id: callId,
    nameCaller: name,
    appName: _appName,
    handle: subtitle ?? 'Twogether ${_label(type)}',
    type: type == CallType.video ? 1 : 0,
    duration: callRingTimeout.inMilliseconds,
    extra: {'callId': callId, 'coupleId': ?coupleId},
    missedCallNotification: NotificationParams(
      showNotification: true,
      isShowCallback: false,
      subtitle: 'Missed ${_label(type)}',
    ),
    callingNotification: NotificationParams(
      showNotification: true,
      isShowCallback: true,
      subtitle: 'Call in progress',
      callbackText: 'Hang up',
    ),
    android: const AndroidParams(
      isCustomNotification: true,
      isShowLogo: false,
      isShowCallID: false,
      ringtonePath: 'system_ringtone_default',
      backgroundColor: _background,
      actionColor: _accept,
      textColor: '#FFFFFF',
      incomingCallNotificationChannelName: 'Incoming calls',
      missedCallNotificationChannelName: 'Missed calls',
      isShowFullLockedScreen: true,
      textAccept: 'Accept',
      textDecline: 'Decline',
    ),
  );

  @override
  Future<void> showIncoming({
    required String callId,
    required String coupleId,
    required String callerName,
    required CallType type,
  }) => _run('show incoming', () async {
    // With the app closed, a decline can't reach the app. This starts the plugin's background engine in this
    // process so it can be written to the call document (see callkitBackgroundHandler).
    await FlutterCallkitIncoming.onBackgroundMessage(callkitBackgroundHandler);
    await FlutterCallkitIncoming.showCallkitIncoming(
      _params(callId: callId, name: callerName, type: type, coupleId: coupleId),
    );
  });

  @override
  Future<void> startOngoing({
    required String callId,
    required String partnerName,
    required CallType type,
  }) => _run(
    'start ongoing',
    () => FlutterCallkitIncoming.startCall(
      _params(callId: callId, name: partnerName, type: type),
    ),
  );

  @override
  Future<void> markConnected(String callId) =>
      _run('connected', () => FlutterCallkitIncoming.setCallConnected(callId));

  /// The plugin's own `setAudioRoute` does nothing on Android, so MainActivity asks its Telecom call directly.
  static const _audio = MethodChannel('couple/call_audio');

  @override
  Future<void> routeAudio(String callId, {required bool speaker}) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await _run(
      'route audio',
      () => _audio.invokeMethod<bool>('route', {
        'callId': callId,
        'speaker': speaker,
      }),
    );
  }

  @override
  Future<void> showMissed({
    required String callId,
    required String callerName,
    required CallType type,
  }) => _run(
    'missed',
    () => FlutterCallkitIncoming.showMissCallNotification(
      _params(callId: callId, name: callerName, type: type),
    ),
  );

  @override
  Future<void> end(String callId) =>
      _run('end', () => FlutterCallkitIncoming.endCall(callId));

  @override
  Future<List<NativeActiveCall>> activeCalls() async {
    try {
      return [
        for (final c in await FlutterCallkitIncoming.activeCalls())
          NativeActiveCall(
            callId: c.id,
            accepted: c.isAccepted,
            coupleId: c.extra?['coupleId'] as String?,
          ),
      ];
    } catch (e) {
      debugPrint('Call UI "active calls" failed: $e');
      return const [];
    }
  }

  @override
  Stream<NativeCallEvent> get events =>
      FlutterCallkitIncoming.onEvent.expand((event) {
        final p = switch (event) {
          CallEventActionCallAccept(:final callKitParams) => (
            NativeCallEventKind.accepted,
            callKitParams,
          ),
          CallEventActionCallDecline(:final callKitParams) => (
            NativeCallEventKind.declined,
            callKitParams,
          ),
          CallEventActionCallEnded(:final callKitParams) => (
            NativeCallEventKind.ended,
            callKitParams,
          ),
          _ => null,
        };
        if (p == null) return const <NativeCallEvent>[];
        return [
          NativeCallEvent(
            p.$1,
            p.$2.id,
            coupleId: p.$2.extra?['coupleId'] as String?,
          ),
        ];
      });
}
