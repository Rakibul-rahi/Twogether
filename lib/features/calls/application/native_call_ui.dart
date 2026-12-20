import '../domain/call.dart';

/// What the person did on the phone's own call UI (the full-screen ring, the lock screen, the ongoing-call
/// notification).
enum NativeCallEventKind { accepted, declined, ended }

class NativeCallEvent {
  const NativeCallEvent(this.kind, this.callId, {this.coupleId});

  final NativeCallEventKind kind;
  final String callId;

  /// Where the call document is, if the system UI carried it.
  final String? coupleId;

  @override
  String toString() => 'NativeCallEvent(${kind.name}, $callId)';
}

/// A call the system UI already knows about.
class NativeActiveCall {
  const NativeActiveCall({
    required this.callId,
    required this.accepted,
    this.coupleId,
  });

  final String callId;
  final bool accepted;
  final String? coupleId;
}

/// The phone's own call UI, behind one small interface (Android: the full-screen incoming-call screen and the
/// ongoing-call notification that keeps the microphone and camera alive in the background; iOS later: CallKit).
/// `CallController` never touches it; `callNativeBridgeProvider` connects the two, and the tests use a fake.
///
/// Every method is best effort: a failure is logged, never thrown, so a call never fails because of its UI.
abstract class NativeCallUi {
  /// Rings, over the lock screen if needed. [callId] is the call document's id.
  Future<void> showIncoming({
    required String callId,
    required String coupleId,
    required String callerName,
    required CallType type,
  });

  /// A call I'm in (started, or answered in the app): shows the ongoing-call notification, which also keeps
  /// the call alive while the app is in the background.
  Future<void> startOngoing({
    required String callId,
    required String partnerName,
    required CallType type,
  });

  /// The media connected.
  Future<void> markConnected(String callId);

  /// Plays the call on the loudspeaker, or else on the earpiece (or a Bluetooth headset). On Android the call
  /// UI registers the call with the system's Telecom, which then decides where call audio goes and keeps a
  /// voice call on the earpiece whatever WebRTC asks: the route has to be asked of that call.
  Future<void> routeAudio(String callId, {required bool speaker});

  /// "Missed call" notification.
  Future<void> showMissed({
    required String callId,
    required String callerName,
    required CallType type,
  });

  /// Takes the call off the phone's call UI (stops ringing, removes the notification, stops the service).
  Future<void> end(String callId);

  Future<List<NativeActiveCall>> activeCalls();

  Stream<NativeCallEvent> get events;
}
