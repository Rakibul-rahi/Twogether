import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../../core/errors/friendly_error.dart';
import '../application/call_media.dart';
import '../domain/call.dart';

/// [CallMedia] on `flutter_webrtc`: one peer connection, phone to phone, relayed by TURN only when a direct
/// path fails. Not covered by unit tests (it needs real devices); see docs/VIDEO_CALLS_PLAN.md, section 6.
class WebRtcCallMedia implements CallMedia {
  RTCPeerConnection? _pc;
  MediaStream? _local;
  final _candidates = StreamController<CallCandidate>.broadcast();
  final _link = StreamController<MediaLink>.broadcast();
  final _remote = StreamController<MediaStream?>.broadcast();
  final _pendingRemote = <RTCIceCandidate>[];
  var _haveRemoteDescription = false;
  var _closed = false;

  @override
  MediaStream? get localStream => _local;

  @override
  Stream<MediaStream?> get remoteStream => _remote.stream;

  @override
  Stream<CallCandidate> get localCandidates => _candidates.stream;

  @override
  Stream<MediaLink> get link => _link.stream;

  @override
  Future<void> open({
    required List<Map<String, dynamic>> iceServers,
    required bool video,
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
    });
    _pc = pc;
    for (final track in _local!.getTracks()) {
      await pc.addTrack(track, _local!);
    }
    pc.onIceCandidate = (c) {
      final candidate = c.candidate;
      if (candidate == null || candidate.isEmpty || _closed) return;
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
      }
    };
    pc.onConnectionState = (state) {
      if (_closed) return;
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
    };
    // Video calls start on the loudspeaker, voice calls at the ear, like the phone app.
    await setSpeakerOn(video);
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
  Future<void> setSpeakerOn(bool on) => Helper.setSpeakerphoneOn(on);

  @override
  Future<void> close() async {
    if (_closed) return;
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
  }
}
