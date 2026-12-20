import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/callkit_native_call_ui.dart';
import 'call_controller.dart';
import 'native_call_ui.dart';

/// The phone's own call UI (tests replace it with a fake).
final nativeCallUiProvider = Provider<NativeCallUi>(
  (ref) => CallkitNativeCallUi(),
);

/// How long after the call connects its audio route is asked for once more (the system may reset it then).
const nativeRouteRetry = Duration(seconds: 1);

/// How long after I take a call off the phone's call UI an "ended" event for it is just the echo of that.
const nativeEndEchoWindow = Duration(seconds: 3);

/// Connects `CallController` and the phone's own call UI, in both directions (mounted once by the app shell):
///  - what the person does there (Accept, Decline, Hang up on the ongoing-call notification) reaches the controller;
///  - what happens to the call here (ringing, in progress, over) is mirrored there: the ongoing-call notification
///    is the foreground service that keeps the microphone and camera alive when the app is in the background,
///    and a finished call is taken off the screen.
final callNativeBridgeProvider = Provider<void>((ref) {
  final ui = ref.watch(nativeCallUiProvider);
  final controller = ref.read(callControllerProvider.notifier);

  /// Calls accepted on the phone's own UI: it already started the ongoing-call service for them.
  final answeredThere = <String>{};

  /// Calls whose ongoing-call notification is up.
  final ongoing = <String>{};

  /// When I last took a call off the phone's UI myself (its "ended" event then comes straight back at me).
  final endedByMe = <String, DateTime>{};

  Future<void> answer(
    String callId, {
    required bool accept,
    String? coupleId,
  }) async {
    await controller.answerFromNativeUi(
      callId,
      accept: accept,
      coupleId: coupleId,
    );
    // An accepted call that never started here (the caller already hung up, or it is gone) must not stay on the
    // phone's call UI, ringing or "in progress", forever.
    if (accept &&
        ref.read(callControllerProvider).callId != callId &&
        !controller.isAnswerPending(callId)) {
      endedByMe[callId] = DateTime.now();
      await ui.end(callId);
    }
  }

  final sub = ui.events.listen((e) {
    switch (e.kind) {
      case NativeCallEventKind.accepted:
        answeredThere.add(e.callId);
        unawaited(answer(e.callId, accept: true, coupleId: e.coupleId));
      case NativeCallEventKind.declined:
        unawaited(answer(e.callId, accept: false, coupleId: e.coupleId));
      case NativeCallEventKind.ended:
        final echoOf = endedByMe[e.callId];
        if (echoOf != null &&
            DateTime.now().difference(echoOf) < nativeEndEchoWindow) {
          return;
        }
        // "Hang up" on the ongoing-call notification.
        final s = ref.read(callControllerProvider);
        if (s.callId == e.callId &&
            s.isActive &&
            s.phase != CallPhase.incoming) {
          unawaited(controller.hangUp());
        }
    }
  }, onError: (Object e) => debugPrint('Call UI events failed: $e'));
  ref.onDispose(sub.cancel);

  // Started by tapping Accept on the lock screen while the app was closed: the tap's event had nobody to go to, but
  // the phone's call UI remembers the call.
  unawaited(
    ui.activeCalls().then((calls) {
      for (final c in calls.where((c) => c.accepted)) {
        answeredThere.add(c.callId);
        unawaited(answer(c.callId, accept: true, coupleId: c.coupleId));
      }
    }),
  );

  // An answer that was waiting for the app to sign in or load the couple.
  ref.listen(
    currentUidProvider,
    (_, _) => unawaited(controller.resolvePendingAnswer()),
  );
  ref.listen(
    currentCoupleIdProvider,
    (_, _) => unawaited(controller.resolvePendingAnswer()),
  );

  ref.listen(callControllerProvider.select((s) => (s.callId, s.phase)), (
    prev,
    next,
  ) {
    final (callId, phase) = next;
    if (callId == null) return;
    final s = ref.read(callControllerProvider);
    switch (phase) {
      case CallPhase.outgoing || CallPhase.connecting:
        if (answeredThere.contains(callId) || !ongoing.add(callId)) return;
        unawaited(() async {
          // I answered in the app while the phone's ring screen was still up: take it down first.
          if (prev?.$2 == CallPhase.incoming &&
              (await ui.activeCalls()).any((c) => c.callId == callId)) {
            endedByMe[callId] = DateTime.now();
            await ui.end(callId);
          }
          await ui.startOngoing(
            callId: callId,
            partnerName: _partnerName(ref),
            type: s.type,
          );
        }());
      case CallPhase.connected:
        unawaited(ui.markConnected(callId));
      case CallPhase.ended:
        endedByMe[callId] = DateTime.now();
        unawaited(ui.end(callId));
        answeredThere.remove(callId);
        ongoing.remove(callId);
      case CallPhase.idle || CallPhase.incoming || CallPhase.reconnecting:
        break;
    }
  });

  // Where the call is heard: asked of the phone's call once the media is up, again a moment later (the system
  // may reset the route when the call turns active), and whenever the speaker button is tapped.
  Timer? routeAgain;
  ref.onDispose(() => routeAgain?.cancel());
  ref.listen(
    callControllerProvider.select(
      (s) => (
        s.callId,
        s.speakerOn,
        s.phase == CallPhase.connected || s.phase == CallPhase.reconnecting,
      ),
    ),
    (prev, next) {
      final (callId, speaker, live) = next;
      if (callId == null || !live) return;
      unawaited(ui.routeAudio(callId, speaker: speaker));
      if (prev?.$1 == callId && prev?.$3 == true) return;
      routeAgain?.cancel();
      routeAgain = Timer(nativeRouteRetry, () {
        final s = ref.read(callControllerProvider);
        if (s.callId == callId && s.isActive) {
          unawaited(ui.routeAudio(callId, speaker: s.speakerOn));
        }
      });
    },
  );
});

String _partnerName(Ref ref) =>
    ref.read(partnerProfileProvider).value?.firstName ?? 'Your partner';
