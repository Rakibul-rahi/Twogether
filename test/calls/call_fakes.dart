import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:couple/features/calls/application/call_media.dart';
import 'package:couple/features/calls/application/native_call_ui.dart';
import 'package:couple/features/calls/data/call_repository.dart';
import 'package:couple/features/calls/domain/call.dart';
import 'package:couple/features/calls/domain/call_diagnostics.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

FirebaseException denied() =>
    FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied');

/// In-memory [CallRepository] that enforces the same status moves as the Firestore rules (a refused move
/// throws permission-denied) and lets a test play the partner.
class FakeCallRepository implements CallRepository {
  final docs = <String, Call>{};
  final _streams = <String, StreamController<Call?>>{};
  final _ringing = StreamController<List<Call>>.broadcast();
  final events = <String>[];
  final candidateWrites = <List<CallCandidate>>[];
  var _ids = 0;

  /// What the Worker answers to /calls/ring.
  RingResult ringResult = (rang: true, status: CallStatus.ringing);
  Object? failIceServers;

  /// How long the create write takes to reach the server.
  Duration createDelay = Duration.zero;

  /// Whether the Worker's "busy" write reaches the call's listeners (false: only the ring reply says so).
  bool publishBusy = true;
  Object? failRing;
  String me = 'me';

  // ── Playing the partner ──────────────────────────────────────────────────────────────────────
  void _publish(String id) {
    _streams[id]?.add(docs[id]);
    // Like a Firestore query: it only emits when its own result changes.
    final ringing = ringingFor(me);
    final key = [for (final c in ringing) c.id].join(',');
    if (key != _lastRinging) {
      _lastRinging = key;
      _ringing.add(ringing);
    }
  }

  String _lastRinging = '';

  List<Call> ringingFor(String uid) => docs.values
      .where((c) => c.calleeId == uid && c.status == CallStatus.ringing)
      .toList();

  /// A call from the partner, already on the server.
  Call incoming(
    String id, {
    CallType type = CallType.video,
    DateTime? createdAt,
    List<CallCandidate> candidates = const [],
  }) {
    final call = Call(
      id: id,
      callerId: 'you',
      calleeId: me,
      type: type,
      status: CallStatus.ringing,
      offer: 'offer-$id',
      callerCandidates: candidates,
      createdAt: createdAt ?? DateTime.now(),
    );
    docs[id] = call;
    _publish(id);
    return call;
  }

  void partnerAccepts(
    String id, {
    String answer = 'their-answer',
    DateTime? answeredAt,
  }) {
    docs[id] = docs[id]!.copyWith(
      status: CallStatus.accepted,
      answer: answer,
      answeredAt: answeredAt ?? DateTime.now(),
    );
    _publish(id);
  }

  void partnerCandidates(String id, List<CallCandidate> more) {
    final c = docs[id]!;
    docs[id] = c.isCaller(me)
        ? c.copyWith(calleeCandidates: [...c.calleeCandidates, ...more])
        : c.copyWith(callerCandidates: [...c.callerCandidates, ...more]);
    _publish(id);
  }

  void partnerEnds(
    String id,
    CallStatus status, {
    CallEndReason? reason,
    bool publish = true,
  }) {
    docs[id] = docs[id]!.copyWith(
      status: status,
      endReason: reason,
      endedAt: DateTime.now(),
      endedBy: 'you',
    );
    if (publish) _publish(id);
  }

  /// Changes the document without telling listeners yet (the write and the snapshot cross).
  void silently(String id, Call Function(Call) change) =>
      docs[id] = change(docs[id]!);

  // ── CallRepository ───────────────────────────────────────────────────────────────────────────
  @override
  String newCallId(String coupleId) => 'k${++_ids}';

  @override
  Future<List<Map<String, dynamic>>> iceServers(String coupleId) async {
    events.add('iceServers');
    if (failIceServers != null) throw failIceServers!;
    return [
      {
        'urls': ['stun:stun.example:3478'],
      },
    ];
  }

  @override
  Future<void> create({
    required String coupleId,
    required String callId,
    required String callerId,
    required String calleeId,
    required CallType type,
    required String offer,
  }) async {
    if (createDelay > Duration.zero) await Future<void>.delayed(createDelay);
    events.add('create $callId ${type.name}');
    docs[callId] = Call(
      id: callId,
      callerId: callerId,
      calleeId: calleeId,
      type: type,
      status: CallStatus.ringing,
      offer: offer,
      createdAt: DateTime.now(),
    );
    _publish(callId);
  }

  @override
  Future<RingResult> ring(String coupleId, String callId) async {
    events.add('ring $callId');
    if (failRing != null) throw failRing!;
    if (ringResult.status == CallStatus.busy) {
      docs[callId] = docs[callId]!.copyWith(status: CallStatus.busy);
      if (publishBusy) _publish(callId);
    }
    return ringResult;
  }

  @override
  Future<void> announceMissed(String coupleId, String callId) async =>
      events.add('announceMissed $callId');

  @override
  Stream<Call?> watch(String coupleId, String callId) {
    final c = _streams.putIfAbsent(callId, StreamController<Call?>.broadcast);
    return Stream<Call?>.multi((out) {
      out.add(docs[callId]);
      final sub = c.stream.listen(out.add);
      out.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<Call>> watchRingingFor(String coupleId, String uid) =>
      Stream<List<Call>>.multi((out) {
        out.add(ringingFor(uid));
        final sub = _ringing.stream.listen(out.add);
        out.onCancel = sub.cancel;
      });

  @override
  Future<void> accept({
    required String coupleId,
    required String callId,
    required String answer,
  }) async {
    final c = docs[callId];
    if (c == null || c.status != CallStatus.ringing || c.calleeId != me) {
      throw denied();
    }
    events.add('accept $callId $answer');
    docs[callId] = c.copyWith(
      status: CallStatus.accepted,
      answer: answer,
      answeredAt: DateTime.now(),
    );
    _publish(callId);
  }

  @override
  Future<void> addCandidates({
    required String coupleId,
    required String callId,
    required bool asCaller,
    required List<CallCandidate> candidates,
  }) async {
    final c = docs[callId];
    if (c == null ||
        !c.status.isLive ||
        (!asCaller && c.status != CallStatus.accepted)) {
      throw denied();
    }
    candidateWrites.add(candidates);
    docs[callId] = asCaller
        ? c.copyWith(callerCandidates: [...c.callerCandidates, ...candidates])
        : c.copyWith(calleeCandidates: [...c.calleeCandidates, ...candidates]);
    _publish(callId);
  }

  @override
  Future<void> end({
    required String coupleId,
    required String callId,
    required String uid,
    required CallStatus status,
    CallEndReason? reason,
  }) async {
    final c = docs[callId];
    if (c == null) throw denied();
    final caller = c.callerId == uid;
    final ok = switch (c.status) {
      CallStatus.ringing =>
        caller
            ? (status == CallStatus.cancelled || status == CallStatus.missed)
            : (status == CallStatus.declined || status == CallStatus.busy),
      CallStatus.accepted => status == CallStatus.ended,
      _ => false,
    };
    if (!ok) throw denied();
    events.add(
      'end $callId ${status.name}${status == CallStatus.ended ? ' ${(reason ?? CallEndReason.hangup).name}' : ''}',
    );
    docs[callId] = c.copyWith(
      status: status,
      endedAt: DateTime.now(),
      endedBy: uid,
      endReason: status == CallStatus.ended
          ? (reason ?? CallEndReason.hangup)
          : null,
    );
    _publish(callId);
  }

  @override
  Future<Call?> fetch(String coupleId, String callId) async => docs[callId];
}

/// [CallMedia] that records what the controller asked of it; the test drives its candidates and link.
class FakeCallMedia implements CallMedia {
  final log = <String>[];
  final _candidates = StreamController<CallCandidate>.broadcast();
  final _link = StreamController<MediaLink>.broadcast();
  final remote = <CallCandidate>[];
  Object? failOpen;
  var closed = false;

  /// Found as soon as the offer exists, like real WebRTC (before the call document is written).
  List<String> candidatesOnOffer = const [];

  void emitCandidate(String c) => _candidates.add(
    CallCandidate(candidate: c, sdpMid: '0', sdpMLineIndex: 0),
  );
  void emitLink(MediaLink l) => _link.add(l);

  @override
  Future<void> open({
    required List<Map<String, dynamic>> iceServers,
    required bool video,
    bool relayOnly = false,
  }) async {
    log.add(
      'open video=$video servers=${iceServers.length}${relayOnly ? ' relayOnly' : ''}',
    );
    if (failOpen != null) throw failOpen!;
  }

  @override
  Future<String> createOffer() async {
    log.add('createOffer');
    candidatesOnOffer.forEach(emitCandidate);
    return 'my-offer';
  }

  @override
  Future<String> createAnswer(String offer) async {
    log.add('createAnswer $offer');
    return 'my-answer';
  }

  @override
  Future<void> acceptAnswer(String answer) async =>
      log.add('acceptAnswer $answer');

  @override
  Future<void> addRemoteCandidate(CallCandidate candidate) async =>
      remote.add(candidate);

  @override
  Stream<CallCandidate> get localCandidates => _candidates.stream;

  @override
  Stream<MediaLink> get link => _link.stream;

  final _diagnostics = StreamController<CallDiagnostics>.broadcast();

  /// What [snapshot] answers (the last look at the connection when the call ends).
  CallDiagnostics? finalDiagnostics;

  void emitDiagnostics(CallDiagnostics d) => _diagnostics.add(d);

  @override
  Stream<CallDiagnostics> get diagnostics => _diagnostics.stream;

  @override
  Future<CallDiagnostics?> snapshot() async => finalDiagnostics;

  @override
  MediaStream? get localStream => null;

  @override
  Stream<MediaStream?> get remoteStream => const Stream.empty();

  @override
  Future<void> setMicEnabled(bool enabled) async => log.add('mic $enabled');

  @override
  Future<void> setCameraEnabled(bool enabled) async =>
      log.add('camera $enabled');

  @override
  Future<void> switchCamera() async => log.add('switchCamera');

  @override
  Future<void> setSpeakerOn(bool on) async => log.add('speaker $on');

  @override
  Future<void> close() async {
    closed = true;
    log.add('close');
  }
}

/// The phone's own call UI, recording what the app asked of it; a test plays the person's taps on it.
class FakeNativeCallUi implements NativeCallUi {
  final log = <String>[];
  final calls = <String, NativeActiveCall>{};
  final _events = StreamController<NativeCallEvent>.broadcast();

  /// Calls the phone's call UI reports as already there when the app starts.
  List<NativeActiveCall> startupCalls = const [];

  void tap(NativeCallEventKind kind, String callId, {String? coupleId}) =>
      _events.add(NativeCallEvent(kind, callId, coupleId: coupleId));

  @override
  Future<void> showIncoming({
    required String callId,
    required String coupleId,
    required String callerName,
    required CallType type,
  }) async {
    log.add('showIncoming $callId $coupleId $callerName ${type.name}');
    calls[callId] = NativeActiveCall(
      callId: callId,
      accepted: false,
      coupleId: coupleId,
    );
  }

  @override
  Future<void> startOngoing({
    required String callId,
    required String partnerName,
    required CallType type,
  }) async {
    log.add('startOngoing $callId $partnerName ${type.name}');
    calls[callId] = NativeActiveCall(callId: callId, accepted: true);
  }

  @override
  Future<void> markConnected(String callId) async =>
      log.add('connected $callId');

  @override
  Future<void> routeAudio(String callId, {required bool speaker}) async =>
      log.add('route $callId ${speaker ? 'speaker' : 'phone'}');

  @override
  Future<void> showMissed({
    required String callId,
    required String callerName,
    required CallType type,
  }) async => log.add('showMissed $callId $callerName ${type.name}');

  @override
  Future<void> end(String callId) async {
    log.add('end $callId');
    calls.remove(callId);
  }

  @override
  Future<List<NativeActiveCall>> activeCalls() async => [
    ...startupCalls,
    ...calls.values,
  ];

  @override
  Stream<NativeCallEvent> get events => _events.stream;
}
