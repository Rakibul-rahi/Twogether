import 'call.dart';

/// A push about a call, as the Worker sends it (data only on Android, so the app decides what to show).
enum CallPushKind {
  /// Someone is calling: ring.
  ring,

  /// The caller hung up or gave up before anyone answered: stop ringing, tell me I missed it.
  missed,
}

class CallPush {
  const CallPush({
    required this.kind,
    required this.callId,
    required this.callerName,
    required this.type,
    this.coupleId,
    this.createdAt,
  });

  final CallPushKind kind;
  final String callId;
  final String callerName;
  final CallType type;

  /// Only on ring pushes: where the call document is (a decline from the lock screen writes to it).
  final String? coupleId;

  /// Only on ring pushes: when the call started, by the server's clock.
  final DateTime? createdAt;
}

final _safeId = RegExp(r'^[A-Za-z0-9]{1,40}$');

/// A ring older than this is ignored. FCM already drops a ring after 45 seconds (the Worker sets a TTL), so this
/// is a second line of defence; it is generous because it compares the server's time with this phone's clock,
/// and a phone whose clock is a little fast must still ring.
const callPushMaxAge = Duration(seconds: 75);

/// Reads a push's `data`. Returns null for anything that isn't a call push, or is malformed (ids are checked, so
/// odd data can't build an odd path).
CallPush? parseCallPush(Map<String, dynamic> data) {
  final kind = switch (data['type']) {
    'call' => CallPushKind.ring,
    'call_missed' => CallPushKind.missed,
    _ => null,
  };
  if (kind == null) return null;
  String? id(String key) {
    final v = data[key];
    return v is String && _safeId.hasMatch(v) ? v : null;
  }

  final callId = id('callId');
  if (callId == null) return null;
  final coupleId = id('coupleId');
  final ms = int.tryParse('${data['createdAt'] ?? ''}');
  if (kind == CallPushKind.ring && (coupleId == null || ms == null)) {
    return null;
  }
  final name = data['callerName'] ?? data['title'];
  return CallPush(
    kind: kind,
    callId: callId,
    callerName: name is String && name.trim().isNotEmpty
        ? name.trim()
        : 'Your partner',
    type: data['callType'] == 'video' ? CallType.video : CallType.audio,
    coupleId: coupleId,
    createdAt: ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms),
  );
}

/// Whether a ring should still be shown. A phone clock behind the server's gives a negative age: fine.
bool isRingStale(CallPush push, DateTime now) {
  final at = push.createdAt;
  return at == null || now.difference(at) > callPushMaxAge;
}
