import '../../../core/errors/friendly_error.dart';
import '../application/call_controller.dart';
import '../domain/call.dart';

/// "4:07", or "1:02:33" past an hour.
String callDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

/// The line under the partner's name on the call screen. [elapsed] is how long the call has been connected.
String callStatusText(CallSession s, {Duration elapsed = Duration.zero}) {
  final kind = s.isVideo ? 'video call' : 'voice call';
  switch (s.phase) {
    case CallPhase.idle:
      return '';
    case CallPhase.outgoing:
      return s.mediaOpen ? 'Ringing…' : 'Calling…';
    case CallPhase.incoming:
      return 'Incoming $kind';
    case CallPhase.connecting:
      return 'Connecting…';
    case CallPhase.connected:
      return callDuration(elapsed);
    case CallPhase.reconnecting:
      return 'Reconnecting…';
    case CallPhase.ended:
      if (s.error != null) {
        return friendlyError(s.error!, action: 'connect the call');
      }
      return switch (s.endStatus) {
        CallStatus.declined => s.isCaller ? 'Call declined' : 'You declined',
        CallStatus.busy => 'Busy',
        CallStatus.missed || CallStatus.cancelled =>
          s.isCaller
              ? (s.endStatus == CallStatus.missed
                    ? 'No answer'
                    : 'Call cancelled')
              : 'Missed call',
        CallStatus.ended when s.endReason == CallEndReason.network =>
          'Call dropped: the connection was lost',
        _ => 'Call ended',
      };
  }
}
