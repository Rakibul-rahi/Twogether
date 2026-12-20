import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/call_repository.dart';
import 'call_push_handler.dart';
import '../data/webrtc_call_media.dart';
import '../domain/call.dart';
import '../domain/call_diagnostics.dart';
import 'call_debug.dart';
import 'call_media.dart';

final callRepositoryProvider = Provider<CallRepository>(
  (ref) =>
      CallRepository(ref.watch(firestoreProvider), ref.watch(backendProvider)),
);

/// Makes the media layer for one call (tests swap in a fake).
final callMediaFactoryProvider = Provider<CallMedia Function()>(
  (ref) => WebRtcCallMedia.new,
);

/// The call's timers, in one place so tests can shorten them.
class CallTimings {
  const CallTimings({
    this.ringTimeout = callRingTimeout,
    this.connectTimeout = const Duration(seconds: 30),
    this.candidateBatch = const Duration(milliseconds: 300),
  });

  /// The caller gives up after this (the call becomes "missed").
  final Duration ringTimeout;

  /// After picking up, the media must connect within this, or the call ends with a network error.
  final Duration connectTimeout;

  /// ICE candidates are written in batches, a few writes per call instead of one per candidate.
  final Duration candidateBatch;
}

final callTimingsProvider = Provider<CallTimings>((ref) => const CallTimings());

/// This phone's clock, for the on-screen call timer (a seam so tests can move time).
final callNowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Calls ringing for me right now, live.
final ringingCallsProvider = StreamProvider<List<Call>>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final uid = ref.watch(currentUidProvider);
  if (coupleId == null || uid == null) return Stream.value(const []);
  return ref.watch(callRepositoryProvider).watchRingingFor(coupleId, uid);
});

enum CallPhase {
  idle,

  /// I'm calling; their phone is ringing.
  outgoing,

  /// They're calling me.
  incoming,

  /// Answered; the media is still finding a path.
  connecting,
  connected,

  /// Connected before, the network dropped; WebRTC is trying to recover.
  reconnecting,

  /// Over. [CallSession.endStatus] says how; the screen shows it until [CallController.dismiss].
  ended,
}

/// What the call screen shows.
@immutable
class CallSession {
  const CallSession({
    this.phase = CallPhase.idle,
    this.callId,
    this.type = CallType.audio,
    this.isCaller = false,
    this.partnerId,
    this.micOn = true,
    this.cameraOn = false,
    this.speakerOn = false,
    this.frontCamera = true,
    this.mediaOpen = false,
    this.connectedAt,
    this.answeredAt,
    this.endStatus,
    this.endReason,
    this.error,
    this.diagnostics,
  });

  final CallPhase phase;
  final String? callId;
  final CallType type;
  final bool isCaller;
  final String? partnerId;
  final bool micOn;
  final bool cameraOn;
  final bool speakerOn;
  final bool frontCamera;

  /// The camera/microphone are open: [CallController.media] has the local preview.
  final bool mediaOpen;

  /// When the media first connected (this phone's clock: only for the on-screen timer).
  final DateTime? connectedAt;

  /// When the call was answered, by the server's clock (the same on both phones). Null until it is known.
  final DateTime? answeredAt;
  final CallStatus? endStatus;
  final CallEndReason? endReason;

  /// Why the call failed on this phone, for `friendlyError`.
  final Object? error;

  /// Connection details, for finding out why a call doesn't connect (the call screen shows them in dev builds).
  final CallDiagnostics? diagnostics;

  /// A call is in progress (ringing or connected): another can't start.
  bool get isActive => phase != CallPhase.idle && phase != CallPhase.ended;

  bool get isVideo => type == CallType.video;

  CallSession copyWith({
    CallPhase? phase,
    bool? micOn,
    bool? cameraOn,
    bool? speakerOn,
    bool? frontCamera,
    bool? mediaOpen,
    DateTime? connectedAt,
    DateTime? answeredAt,
    CallStatus? endStatus,
    CallEndReason? endReason,
    Object? error,
    CallDiagnostics? diagnostics,
  }) => CallSession(
    phase: phase ?? this.phase,
    callId: callId,
    type: type,
    isCaller: isCaller,
    partnerId: partnerId,
    micOn: micOn ?? this.micOn,
    cameraOn: cameraOn ?? this.cameraOn,
    speakerOn: speakerOn ?? this.speakerOn,
    frontCamera: frontCamera ?? this.frontCamera,
    mediaOpen: mediaOpen ?? this.mediaOpen,
    connectedAt: connectedAt ?? this.connectedAt,
    answeredAt: answeredAt ?? this.answeredAt,
    endStatus: endStatus ?? this.endStatus,
    endReason: endReason ?? this.endReason,
    error: error ?? this.error,
    diagnostics: diagnostics ?? this.diagnostics,
  );
}

/// One call at a time, from start to finish: the call document (signalling), the media, and the timers.
///
/// Every async step checks that its call is still the current one, so a late reply from an old call can
/// never touch a newer one. A write the rules refuse because the other side already changed the call (they
/// hung up as I answered) is not an error: the call simply ends the way the document says.
class CallController extends Notifier<CallSession> {
  CallMedia? _media;
  StreamSubscription<Call?>? _callSub;
  StreamSubscription<CallCandidate>? _candidateSub;
  StreamSubscription<MediaLink>? _linkSub;
  StreamSubscription<CallDiagnostics>? _diagSub;
  Timer? _ringTimer;
  Timer? _connectTimer;
  Timer? _flushTimer;
  final _outbox = <CallCandidate>[];
  var _sentCandidates = 0;
  var _appliedRemote = 0;
  var _canSendCandidates = false;
  var _answerApplied = false;
  Call? _latest;

  /// Calls that already ended on this phone. A ringing list that hasn't caught up yet (the call I just
  /// declined is still in it) must not bring one back.
  final _finishedIds = <String>{};
  String? _coupleId;
  String? _uid;

  /// Bumped for every new call; async work for an older call sees a different value and stops.
  var _generation = 0;

  CallRepository get _repo => ref.read(callRepositoryProvider);
  CallTimings get _timings => ref.read(callTimingsProvider);

  @override
  CallSession build() {
    ref.watch(currentUidProvider); // a different account starts clean
    ref.onDispose(() {
      _generation++;
      unawaited(_release());
    });
    return const CallSession();
  }

  bool _isCurrent(int gen) =>
      gen == _generation && state.phase != CallPhase.ended;

  int _begin(String coupleId, String uid) {
    _coupleId = coupleId;
    _uid = uid;
    _sentCandidates = 0;
    _appliedRemote = 0;
    _canSendCandidates = false;
    _answerApplied = false;
    _outbox.clear();
    _latest = null;
    return ++_generation;
  }

  // ── Starting and answering ─────────────────────────────────────────────────────────────────────

  /// Calls my partner. Failures end the call with [CallSession.error] set (the screen shows it).
  Future<void> startCall(CallType type) async {
    if (state.isActive) return;
    final coupleId = ref.read(currentCoupleIdProvider);
    final uid = ref.read(currentUidProvider);
    final partnerId = ref.read(partnerIdProvider);
    if (coupleId == null || uid == null || partnerId == null) {
      state = CallSession(
        phase: CallPhase.ended,
        type: type,
        isCaller: true,
        error: const FriendlyException('Pair with your partner to call them.'),
      );
      return;
    }
    final gen = _begin(coupleId, uid);
    final callId = _repo.newCallId(coupleId);
    final video = type == CallType.video;
    state = CallSession(
      phase: CallPhase.outgoing,
      callId: callId,
      type: type,
      isCaller: true,
      partnerId: partnerId,
      cameraOn: video,
      speakerOn: video,
    );

    var created = false;
    try {
      final servers = await _repo.iceServers(coupleId);
      if (!_isCurrent(gen)) return;
      final media = await _openMedia(gen, servers, video);
      if (media == null) return;
      final offer = await media.createOffer();
      if (!_isCurrent(gen)) return;
      await _repo.create(
        coupleId: coupleId,
        callId: callId,
        callerId: uid,
        calleeId: partnerId,
        type: type,
        offer: offer,
      );
      created = true;
      if (!_isCurrent(gen)) {
        // Hung up while the call was being created: close the document too.
        await _endQuietly(callId, CallStatus.cancelled);
        return;
      }
      _canSendCandidates = true;
      _flush(gen);
      _watch(gen, callId);
      _ringTimer = Timer(_timings.ringTimeout, () => _giveUp(gen));
      await _ring(gen, coupleId, callId);
    } catch (e) {
      await _fail(gen, e, endDocument: created ? CallStatus.cancelled : null);
    }
  }

  Future<void> _ring(int gen, String coupleId, String callId) async {
    try {
      final result = await _repo.ring(coupleId, callId);
      // Both of us called at the same moment and theirs came first: mine is closed as busy, theirs rings here.
      if (_isCurrent(gen) && result.status == CallStatus.busy) {
        await _finish(gen, CallStatus.busy);
      }
    } catch (e) {
      // Their phone won't ring if their app is closed, but an open app still sees the call: keep going.
      debugPrint('Ring request failed: $e');
    }
  }

  /// Shows a call that is ringing for me. Ignored while I'm already in a call, or if it stopped ringing.
  void showIncoming(Call call, {Duration maxAge = callRingTimeout}) {
    final uid = ref.read(currentUidProvider);
    final coupleId = ref.read(currentCoupleIdProvider);
    if (state.isActive || uid == null || coupleId == null) return;
    final now = DateTime.now();
    if (!call.isRingingFor(uid, now, maxAge: maxAge) ||
        _finishedIds.contains(call.id)) {
      return;
    }
    final gen = _begin(coupleId, uid);
    _latest = call;
    state = CallSession(
      phase: CallPhase.incoming,
      callId: call.id,
      type: call.type,
      isCaller: false,
      partnerId: call.callerId,
      cameraOn: call.type == CallType.video,
      speakerOn: call.type == CallType.video,
    );
    _watch(gen, call.id);
    // The caller marks it missed when they give up; this only stops the ringing here if that never arrives.
    final left = call.createdAt!.add(callRingTimeout).difference(now);
    _ringTimer = Timer(left.isNegative ? Duration.zero : left, () {
      if (_isCurrent(gen) && state.phase == CallPhase.incoming) {
        unawaited(_finish(gen, CallStatus.missed));
      }
    });
  }

  // ── Answering from the phone's own call UI ──────────────────────────────────────────────────────

  ({String callId, bool accept, String? coupleId, DateTime at})? _pending;

  /// How long a lock-screen answer waits for the app to start and sign in before it is dropped. Also how old a
  /// call may be when it is answered that way (the app may have taken a few seconds to start).
  static const _pendingLife = Duration(seconds: 90);

  /// The person tapped Accept or Decline on the phone's call UI (the full-screen ring, the lock screen).
  /// Works whether the app was running, in the background, or has just been started by that tap: if the app isn't
  /// ready yet (not signed in or the couple not loaded), it waits and [resolvePendingAnswer] finishes it later.
  Future<void> answerFromNativeUi(
    String callId, {
    required bool accept,
    String? coupleId,
  }) {
    _pending = (
      callId: callId,
      accept: accept,
      coupleId: coupleId,
      at: ref.read(callNowProvider)(),
    );
    return resolvePendingAnswer();
  }

  /// Whether an answer from the phone's call UI for [callId] is still waiting to be carried out.
  bool isAnswerPending(String callId) => _pending?.callId == callId;

  /// Carries out the waiting answer, if it can be done now.
  Future<void> resolvePendingAnswer() async {
    final p = _pending;
    if (p == null) return;
    if (ref.read(callNowProvider)().difference(p.at) > _pendingLife) {
      _pending = null;
      return;
    }
    // Already showing this call: answer it like a tap on the in-app buttons.
    if (state.phase == CallPhase.incoming && state.callId == p.callId) {
      _pending = null;
      return p.accept ? accept() : decline();
    }
    final uid = ref.read(currentUidProvider);
    final coupleId = ref.read(currentCoupleIdProvider);
    if (state.isActive) {
      // Busy with another call: a decline still has to reach the caller; an accept can't be honoured.
      _pending = null;
      final where = coupleId ?? p.coupleId;
      if (!p.accept && uid != null && where != null) {
        await declineRingingCall(
          _repo,
          coupleId: where,
          callId: p.callId,
          uid: uid,
        );
      }
      return;
    }
    if (uid == null || coupleId == null) return; // still starting up
    _pending = null;
    if (!p.accept) {
      await declineRingingCall(
        _repo,
        coupleId: coupleId,
        callId: p.callId,
        uid: uid,
      );
      return;
    }
    Call? call;
    try {
      call = await _repo.fetch(coupleId, p.callId);
    } catch (e) {
      debugPrint('Could not load the call to answer it: $e');
      return;
    }
    if (call == null || state.isActive) return;
    showIncoming(call, maxAge: _pendingLife + callRingTimeout);
    if (state.phase == CallPhase.incoming && state.callId == call.id) {
      await accept();
    }
  }

  /// Picks up the incoming call.
  Future<void> accept() async {
    final call = _latest;
    final coupleId = _coupleId;
    if (state.phase != CallPhase.incoming || call == null || coupleId == null) {
      return;
    }
    final gen = _generation;
    _ringTimer?.cancel();
    state = state.copyWith(phase: CallPhase.connecting);
    try {
      final servers = await _repo.iceServers(coupleId);
      if (!_isCurrent(gen)) return;
      final media = await _openMedia(gen, servers, call.type == CallType.video);
      if (media == null) return;
      final answer = await media.createAnswer(call.offer ?? '');
      if (!_isCurrent(gen)) return;
      final accepted = await _write(
        gen,
        () => _repo.accept(coupleId: coupleId, callId: call.id, answer: answer),
      );
      if (!accepted) return;
      _canSendCandidates = true;
      _flush(gen);
      _applyRemote(gen, _latest ?? call);
      _startConnectTimer(gen);
    } catch (e) {
      await _fail(gen, e, endDocument: CallStatus.ended);
    }
  }

  Future<CallMedia?> _openMedia(
    int gen,
    List<Map<String, dynamic>> servers,
    bool video,
  ) async {
    final media = ref.read(callMediaFactoryProvider)();
    _media = media;
    await media.open(
      iceServers: servers,
      video: video,
      relayOnly: ref.read(callRelayOnlyProvider),
    );
    if (!_isCurrent(gen)) return null; // _release() closes it
    _candidateSub = media.localCandidates.listen((c) {
      if (!_isCurrent(gen)) return;
      _outbox.add(c);
      _flushTimer ??= Timer(_timings.candidateBatch, () => _flush(gen));
    });
    _linkSub = media.link.listen((link) => _onLink(gen, link));
    _diagSub = media.diagnostics.listen((d) {
      if (_isCurrent(gen)) state = state.copyWith(diagnostics: d);
    });
    state = state.copyWith(mediaOpen: true);
    return media;
  }

  // ── Following the call document ────────────────────────────────────────────────────────────────

  void _watch(int gen, String callId) {
    _callSub = _repo.watch(_coupleId!, callId).listen((call) {
      if (call != null) unawaited(_onCall(gen, call));
    }, onError: (Object e) => debugPrint('Call document stream failed: $e'));
  }

  Future<void> _onCall(int gen, Call call) async {
    if (!_isCurrent(gen)) return;
    _latest = call;
    if (!call.status.isLive) {
      await _finish(gen, call.status, reason: call.endReason);
      return;
    }
    if (call.status != CallStatus.accepted) return;
    if (state.answeredAt == null && call.answeredAt != null) {
      state = state.copyWith(answeredAt: call.answeredAt);
    }
    if (state.isCaller && !_answerApplied && call.answer != null) {
      _answerApplied = true;
      _ringTimer?.cancel();
      state = state.copyWith(phase: CallPhase.connecting);
      _startConnectTimer(gen);
      try {
        await _media?.acceptAnswer(call.answer!);
      } catch (e) {
        await _fail(gen, e, endDocument: CallStatus.ended);
        return;
      }
    }
    _applyRemote(gen, call);
  }

  /// Hands the other side's new candidates to WebRTC (it buffers them until it has their description).
  void _applyRemote(int gen, Call call) {
    final media = _media;
    final uid = _uid;
    if (!_isCurrent(gen) || media == null || uid == null) return;
    final remote = call.remoteCandidates(uid);
    for (var i = _appliedRemote; i < remote.length; i++) {
      unawaited(media.addRemoteCandidate(remote[i]));
    }
    if (remote.length > _appliedRemote) _appliedRemote = remote.length;
  }

  /// Sends my waiting candidates in one write (never more than the rules allow).
  void _flush(int gen) {
    _flushTimer = null;
    final coupleId = _coupleId;
    final callId = state.callId;
    if (!_isCurrent(gen) ||
        !_canSendCandidates ||
        _outbox.isEmpty ||
        coupleId == null ||
        callId == null) {
      return;
    }
    final room = callMaxCandidates - _sentCandidates;
    final batch = _outbox.take(room < 0 ? 0 : room).toList();
    _outbox.clear();
    if (batch.isEmpty) return;
    _sentCandidates += batch.length;
    _repo
        .addCandidates(
          coupleId: coupleId,
          callId: callId,
          asCaller: state.isCaller,
          candidates: batch,
        )
        .catchError(
          (Object e) => debugPrint('Sending ICE candidates failed: $e'),
        );
  }

  void _onLink(int gen, MediaLink link) {
    if (!_isCurrent(gen)) return;
    switch (link) {
      case MediaLink.connecting:
        break;
      case MediaLink.connected:
        _connectTimer?.cancel();
        state = state.copyWith(
          phase: CallPhase.connected,
          connectedAt: state.connectedAt ?? ref.read(callNowProvider)(),
        );
      case MediaLink.interrupted:
        if (state.phase == CallPhase.connected) {
          state = state.copyWith(phase: CallPhase.reconnecting);
        }
      case MediaLink.failed:
        unawaited(_hangUp(gen, CallEndReason.network));
    }
  }

  void _startConnectTimer(int gen) {
    _connectTimer?.cancel();
    _connectTimer = Timer(_timings.connectTimeout, () {
      if (_isCurrent(gen) && state.phase == CallPhase.connecting) {
        unawaited(_hangUp(gen, CallEndReason.network));
      }
    });
  }

  // ── Ending ─────────────────────────────────────────────────────────────────────────────────────

  /// Ends the call from this side, whatever stage it is in.
  Future<void> hangUp() => _hangUp(_generation, CallEndReason.hangup);

  /// Declines the incoming call.
  Future<void> decline() async {
    final gen = _generation;
    if (!_isCurrent(gen) || state.phase != CallPhase.incoming) return;
    if (await _endDocument(gen, CallStatus.declined)) {
      await _finish(gen, CallStatus.declined);
    }
  }

  Future<void> _hangUp(int gen, CallEndReason reason) async {
    if (!_isCurrent(gen)) return;
    switch (state.phase) {
      case CallPhase.idle || CallPhase.ended:
        return;
      case CallPhase.incoming:
        return decline();
      case CallPhase.outgoing:
        // Not answered yet: if the document isn't there yet, startCall closes it once it is.
        final callId = state.callId;
        if (await _endDocument(gen, CallStatus.cancelled)) {
          await _finish(gen, CallStatus.cancelled);
          if (callId != null) await _repo.announceMissed(_coupleId!, callId);
        }
      case CallPhase.connecting ||
          CallPhase.connected ||
          CallPhase.reconnecting:
        if (await _endDocument(gen, CallStatus.ended, reason: reason)) {
          await _finish(gen, CallStatus.ended, reason: reason);
        }
    }
  }

  /// The ring timed out: the call is missed.
  Future<void> _giveUp(int gen) async {
    if (!_isCurrent(gen) || state.phase != CallPhase.outgoing) return;
    final callId = state.callId!;
    if (await _endDocument(gen, CallStatus.missed)) {
      await _finish(gen, CallStatus.missed);
      await _repo.announceMissed(_coupleId!, callId);
    }
  }

  /// Writes the end of the call. Returns false when the call turned out to be in another state (the other
  /// side acted first): then the document decides what happens.
  Future<bool> _endDocument(
    int gen,
    CallStatus status, {
    CallEndReason? reason,
  }) {
    final callId = state.callId;
    final coupleId = _coupleId;
    final uid = _uid;
    if (callId == null || coupleId == null || uid == null) {
      return Future.value(true);
    }
    return _write(
      gen,
      () => _repo.end(
        coupleId: coupleId,
        callId: callId,
        uid: uid,
        status: status,
        reason: reason,
      ),
    );
  }

  /// Runs a write to the call document. If the rules refuse it because the call changed meanwhile, reads the
  /// call and follows it (ends here too if it's over). Returns whether the write went through.
  Future<bool> _write(int gen, Future<void> Function() write) async {
    try {
      await write();
      return true;
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') rethrow;
      final now = await _repo.fetch(_coupleId!, state.callId!);
      if (now == null) rethrow;
      await _onCall(gen, now);
      return false;
    }
  }

  Future<void> _endQuietly(String callId, CallStatus status) async {
    try {
      await _repo.end(
        coupleId: _coupleId!,
        callId: callId,
        uid: _uid!,
        status: status,
        reason: CallEndReason.error,
      );
    } catch (e) {
      debugPrint('Could not close call $callId: $e');
    }
  }

  Future<void> _fail(int gen, Object error, {CallStatus? endDocument}) async {
    if (!_isCurrent(gen)) return;
    debugPrint('Call failed: $error');
    final callId = state.callId;
    if (endDocument != null && callId != null) {
      // An answered call ends as "ended"; one that never got answered is cancelled. Neither may succeed
      // (e.g. the other side ended it first), and that's fine.
      final status =
          (endDocument == CallStatus.ended &&
              _latest?.status != CallStatus.accepted &&
              state.isCaller)
          ? CallStatus.cancelled
          : endDocument;
      await _endQuietly(callId, status);
    }
    await _finish(
      gen,
      endDocument ?? CallStatus.cancelled,
      reason: CallEndReason.error,
      error: error,
    );
  }

  Future<void> _finish(
    int gen,
    CallStatus status, {
    CallEndReason? reason,
    Object? error,
  }) async {
    if (!_isCurrent(gen)) return;
    // The last look at the connection, for the screen that says why the call ended.
    CallDiagnostics? last;
    try {
      last = await _media?.snapshot();
    } catch (_) {}
    if (!_isCurrent(gen)) return;
    final callId = state.callId;
    if (callId != null) _finishedIds.add(callId);
    state = state.copyWith(
      phase: CallPhase.ended,
      endStatus: status,
      endReason: reason,
      error: error,
      diagnostics: last,
    );
    await _release();
  }

  /// Stops timers, listeners and the media. The state is left alone.
  Future<void> _release() async {
    _ringTimer?.cancel();
    _connectTimer?.cancel();
    _flushTimer?.cancel();
    _flushTimer = null;
    _outbox.clear();
    final subs = [_callSub, _candidateSub, _linkSub, _diagSub];
    _callSub = null;
    _candidateSub = null;
    _linkSub = null;
    _diagSub = null;
    final media = _media;
    _media = null;
    for (final s in subs) {
      await s?.cancel();
    }
    try {
      await media?.close();
    } catch (e) {
      debugPrint('Closing call media failed: $e');
    }
  }

  /// Back to idle after the "call ended" screen.
  void dismiss() {
    if (state.phase == CallPhase.ended) state = const CallSession();
  }

  // ── In-call controls ───────────────────────────────────────────────────────────────────────────

  Future<void> toggleMic() async {
    if (!state.isActive) return;
    final on = !state.micOn;
    state = state.copyWith(micOn: on);
    await _media?.setMicEnabled(on);
  }

  Future<void> toggleCamera() async {
    if (!state.isActive || !state.isVideo) return;
    final on = !state.cameraOn;
    state = state.copyWith(cameraOn: on);
    await _media?.setCameraEnabled(on);
  }

  Future<void> switchCamera() async {
    if (!state.isActive || !state.isVideo) return;
    state = state.copyWith(frontCamera: !state.frontCamera);
    await _media?.switchCamera();
  }

  Future<void> toggleSpeaker() async {
    if (!state.isActive) return;
    final on = !state.speakerOn;
    state = state.copyWith(speakerOn: on);
    await _media?.setSpeakerOn(on);
  }

  /// The media of the current call, for the call screen's video views.
  CallMedia? get media => _media;
}

final callControllerProvider = NotifierProvider<CallController, CallSession>(
  CallController.new,
);

/// Shows a call ringing for me while the app is open (mounted once by the app shell). Also re-checks when my
/// own call ends, so that when we both called at once, the partner's call shows as soon as mine closes as busy.
final incomingCallWatcherProvider = Provider<void>((ref) {
  void check() {
    final uid = ref.read(currentUidProvider);
    final calls = ref.read(ringingCallsProvider).value ?? const <Call>[];
    if (uid == null || ref.read(callControllerProvider).isActive) return;
    final now = DateTime.now();
    final fresh = calls.where((c) => c.isRingingFor(uid, now)).toList()
      ..sort((a, b) => b.createdAt!.compareTo(a.createdAt!));
    if (fresh.isNotEmpty) {
      ref.read(callControllerProvider.notifier).showIncoming(fresh.first);
    }
  }

  ref.listen(ringingCallsProvider, (_, _) => check());
  ref.listen(callControllerProvider.select((s) => s.isActive), (was, now) {
    if (was == true && !now) check();
  });
  check();
});
