import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../../core/errors/friendly_error.dart';
import '../application/call_media.dart';
import '../application/latest_value.dart';
import '../domain/call.dart';
import '../domain/call_diagnostics.dart';

/// [CallMedia] on `flutter_webrtc`: one peer connection, phone to phone, relayed by TURN only when a direct
/// path fails. Not covered by unit tests (it needs real devices); see docs/VIDEO_CALLS_PLAN.md, section 6.
class WebRtcCallMedia implements CallMedia {
  RTCPeerConnection? _pc;
  MediaStream? _local;
  final _candidates = StreamController<CallCandidate>.broadcast();
  final _link = StreamController<MediaLink>.broadcast();
  final _remote = LatestValue<MediaStream?>();
  final _pendingRemote = <RTCIceCandidate>[];
  var _haveRemoteDescription = false;
  var _closed = false;

  // For the diagnostics (dev builds show them on the call screen).
  final _diagnostics = StreamController<CallDiagnostics>.broadcast();
  var _diag = const CallDiagnostics();
  final _localKinds = <String, int>{};
  final _remoteKinds = <String, int>{};
  Timer? _statsTimer;

  @override
  MediaStream? get localStream => _local;

  @override
  Stream<MediaStream?> get remoteStream => _remote.stream;

  @override
  Stream<CallCandidate> get localCandidates => _candidates.stream;

  @override
  Stream<MediaLink> get link => _link.stream;

  @override
  Stream<CallDiagnostics> get diagnostics => _diagnostics.stream;

  static String _name(Object state) => state
      .toString()
      .split('.')
      .last
      .replaceFirst(RegExp(r'^RTC[A-Za-z]*?State'), '');

  void _emit() {
    if (_closed) return;
    _diag = _diag.copyWith(
      local: Map.of(_localKinds),
      remote: Map.of(_remoteKinds),
    );
    _diagnostics.add(_diag);
  }

  @override
  Future<CallDiagnostics?> snapshot() async {
    if (_closed) return _diag;
    await _readStats();
    return _diag;
  }

  Future<void> _readStats() async {
    final pc = _pc;
    if (pc == null || _closed) return;
    try {
      final stats = await pc.getStats().timeout(const Duration(seconds: 2));
      final summary = summarizeStats([
        for (final s in stats) StatEntry(s.id, s.type, s.values),
      ]);
      _diag = _diag.copyWith(
        pairs: summary.pairs,
        selectedPath: summary.selected,
      );
      _emit();
    } catch (e) {
      debugPrint('Reading call stats failed: $e');
    }
  }

  @override
  Future<void> open({
    required List<Map<String, dynamic>> iceServers,
    required bool video,
    bool relayOnly = false,
  }) async {
    try {
      _local = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': video
            ? {
                'facingMode': 'user',
                // 720p at most: plenty for a phone screen, and keeps relayed calls cheap.
                'width': {'ideal': 1280},
                'height': {'ideal': 720},
                'frameRate': {'ideal': 30},
              }
            : false,
      });
    } catch (e) {
      debugPrint('getUserMedia failed: $e');
      throw FriendlyException(
        video
            ? 'Allow microphone and camera access in Settings to make video calls.'
            : 'Allow microphone access in Settings to make calls.',
      );
    }

    final pc = await createPeerConnection({
      'iceServers': iceServers,
      'sdpSemantics': 'unified-plan',
      if (relayOnly) 'iceTransportPolicy': 'relay',
    });
    _pc = pc;
    _diag = _diag.copyWith(relayOnly: relayOnly);
    for (final track in _local!.getTracks()) {
      await pc.addTrack(track, _local!);
    }
    pc.onIceCandidate = (c) {
      final candidate = c.candidate;
      if (candidate == null || candidate.isEmpty || _closed) return;
      final kind = candidateKind(candidate) ?? 'other';
      _localKinds[kind] = (_localKinds[kind] ?? 0) + 1;
      _emit();
      _candidates.add(
        CallCandidate(
          candidate: candidate,
          sdpMid: c.sdpMid,
          sdpMLineIndex: c.sdpMLineIndex,
        ),
      );
    };
    pc.onTrack = (event) {
      if (event.streams.isNotEmpty && !_closed) {
        _remote.add(event.streams.first);
        if (event.track.kind == 'audio') _reapplySpeaker();
      }
    };
    pc.onIceConnectionState = (state) {
      _diag = _diag.copyWith(iceState: _name(state));
      _emit();
    };
    pc.onIceGatheringState = (state) {
      _diag = _diag.copyWith(gathering: _name(state));
      _emit();
    };
    pc.onConnectionState = (state) {
      if (_closed) return;
      _diag = _diag.copyWith(connectionState: _name(state));
      _emit();
      final link = switch (state) {
        RTCPeerConnectionState.RTCPeerConnectionStateConnected =>
          MediaLink.connected,
        RTCPeerConnectionState.RTCPeerConnectionStateDisconnected =>
          MediaLink.interrupted,
        RTCPeerConnectionState.RTCPeerConnectionStateFailed => MediaLink.failed,
        RTCPeerConnectionState.RTCPeerConnectionStateNew ||
        RTCPeerConnectionState.RTCPeerConnectionStateConnecting =>
          MediaLink.connecting,
        RTCPeerConnectionState.RTCPeerConnectionStateClosed => null,
      };
      if (link != null) _link.add(link);
      if (link == MediaLink.connected) _reapplySpeaker();
    };
    _statsTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(_readStats()),
    );
    // Video calls start on the loudspeaker, voice calls at the ear, like the phone app.
    await setSpeakerOn(video);
  }

  /// The route the user wants. Android only honours a choice made once the call audio is running and
  /// otherwise falls back to the earpiece, so it is applied again when the link comes up and a moment later.
  var _speaker = false;
  Timer? _speakerRetry;

  Future<void> _applySpeaker() async {
    if (_closed) return;
    try {
      await Helper.setSpeakerphoneOn(_speaker);
    } catch (e) {
      debugPrint('Setting the speaker failed: $e');
    }
  }

  void _reapplySpeaker() {
    unawaited(_applySpeaker());
    _speakerRetry?.cancel();
    _speakerRetry = Timer(const Duration(milliseconds: 800), () {
      unawaited(_applySpeaker());
    });
  }

  RTCPeerConnection get _peer {
    final pc = _pc;
    if (pc == null) throw StateError('CallMedia.open() was not called');
    return pc;
  }

  @override
  Future<String> createOffer() async {
    final offer = await _peer.createOffer();
    await _peer.setLocalDescription(offer);
    return offer.sdp!;
  }

  @override
  Future<String> createAnswer(String offer) async {
    await _setRemote(RTCSessionDescription(offer, 'offer'));
    final answer = await _peer.createAnswer();
    await _peer.setLocalDescription(answer);
    return answer.sdp!;
  }

  @override
  Future<void> acceptAnswer(String answer) =>
      _setRemote(RTCSessionDescription(answer, 'answer'));

  Future<void> _setRemote(RTCSessionDescription description) async {
    await _peer.setRemoteDescription(description);
    _haveRemoteDescription = true;
    // Candidates that arrived before the description can only be added now.
    for (final c in List.of(_pendingRemote)) {
      await _addCandidate(c);
    }
    _pendingRemote.clear();
  }

  @override
  Future<void> addRemoteCandidate(CallCandidate candidate) async {
    final kind = candidateKind(candidate.candidate) ?? 'other';
    _remoteKinds[kind] = (_remoteKinds[kind] ?? 0) + 1;
    _emit();
    final c = RTCIceCandidate(
      candidate.candidate,
      candidate.sdpMid,
      candidate.sdpMLineIndex,
    );
    if (!_haveRemoteDescription) {
      _pendingRemote.add(c);
      return;
    }
    await _addCandidate(c);
  }

  Future<void> _addCandidate(RTCIceCandidate c) async {
    try {
      await _peer.addCandidate(c);
    } catch (e) {
      debugPrint(
        'Skipping an ICE candidate WebRTC refused: $e',
      ); // one bad candidate must not end the call
    }
  }

  @override
  Future<void> setMicEnabled(bool enabled) async {
    for (final t in _local?.getAudioTracks() ?? const <MediaStreamTrack>[]) {
      t.enabled = enabled;
    }
  }

  @override
  Future<void> setCameraEnabled(bool enabled) async {
    for (final t in _local?.getVideoTracks() ?? const <MediaStreamTrack>[]) {
      t.enabled = enabled;
    }
  }

  @override
  Future<void> switchCamera() async {
    final tracks = _local?.getVideoTracks() ?? const <MediaStreamTrack>[];
    if (tracks.isNotEmpty) await Helper.switchCamera(tracks.first);
  }

  @override
  Future<void> setSpeakerOn(bool on) async {
    _speaker = on;
    await _applySpeaker();
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _statsTimer?.cancel();
    _speakerRetry?.cancel();
    _closed = true;
    for (final t in _local?.getTracks() ?? const <MediaStreamTrack>[]) {
      await t.stop();
    }
    await _local?.dispose();
    _local = null;
    await _pc?.close();
    _pc = null;
    await _candidates.close();
    await _link.close();
    await _remote.close();
    await _diagnostics.close();
  }
}
