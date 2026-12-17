import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/firebase/timestamp_converter.dart';

part 'call.freezed.dart';
part 'call.g.dart';

enum CallType { audio, video }

/// Where a call is in its life. The rules allow only these moves:
/// ringing → accepted → ended, or ringing → declined | busy | cancelled | missed.
/// [unknown] is anything a newer version of the app may write: treated as finished, never a crash.
enum CallStatus {
  ringing,
  accepted,
  ended,
  declined,
  busy,
  cancelled,
  missed,
  unknown;

  bool get isLive => this == ringing || this == accepted;
}

/// Why an answered call ended (only stored with [CallStatus.ended]).
enum CallEndReason { hangup, network, error }

/// How long a phone rings before the caller gives up. Matches the Worker's push expiry.
const callRingTimeout = Duration(seconds: 45);

/// The most ICE candidates each side may store (the rules refuse more).
const callMaxCandidates = 60;

/// One ICE candidate, as stored in the call document and handed to WebRTC.
@freezed
abstract class CallCandidate with _$CallCandidate {
  const factory CallCandidate({
    required String candidate,
    String? sdpMid,
    int? sdpMLineIndex,
  }) = _CallCandidate;

  factory CallCandidate.fromJson(Map<String, dynamic> json) =>
      _$CallCandidateFromJson(json);
}

/// `couples/{cid}/calls/{id}`: the signalling of one call while it is live, and its log entry afterwards.
@freezed
abstract class Call with _$Call {
  const Call._();

  const factory Call({
    required String id,
    required String callerId,
    required String calleeId,
    @JsonKey(unknownEnumValue: CallType.audio)
    @Default(CallType.audio)
    CallType type,
    @JsonKey(unknownEnumValue: CallStatus.unknown)
    @Default(CallStatus.unknown)
    CallStatus status,

    /// The caller's SDP offer, and the callee's SDP answer once they picked up.
    String? offer,
    String? answer,
    @Default([]) List<CallCandidate> callerCandidates,
    @Default([]) List<CallCandidate> calleeCandidates,

    /// Null only for a call I just started that the server hasn't stamped yet.
    @TimestampConverter() DateTime? createdAt,
    @TimestampConverter() DateTime? answeredAt,
    @TimestampConverter() DateTime? endedAt,

    /// Who ended it. Missing when the Worker closed it (busy, or abandoned while ringing).
    String? endedBy,
    @JsonKey(unknownEnumValue: CallEndReason.error) CallEndReason? endReason,
  }) = _Call;

  factory Call.fromJson(Map<String, dynamic> json) => _$CallFromJson(json);

  bool isCaller(String uid) => callerId == uid;

  /// The other side's candidates, as seen by [uid].
  List<CallCandidate> remoteCandidates(String uid) =>
      isCaller(uid) ? calleeCandidates : callerCandidates;

  /// A call [uid] is being rung for right now: ringing, to them, and young enough that the caller is still
  /// waiting (a caller whose app died leaves a "ringing" call behind until the Worker closes it).
  ///
  /// [maxAge] is how old it may be: someone who just pressed Accept on the lock screen may have waited for the
  /// app to start, so that path allows a little longer than the ring itself.
  bool isRingingFor(
    String uid,
    DateTime now, {
    Duration maxAge = callRingTimeout,
  }) =>
      status == CallStatus.ringing &&
      calleeId == uid &&
      createdAt != null &&
      now.difference(createdAt!) < maxAge;

  /// How long the call lasted once answered (null if it never connected or hasn't ended).
  Duration? get duration => answeredAt != null && endedAt != null
      ? endedAt!.difference(answeredAt!)
      : null;
}
