import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../domain/call.dart';
import '../domain/call_diagnostics.dart';

/// The media connection's health, simplified from WebRTC's peer-connection states.
enum MediaLink { connecting, connected, interrupted, failed }

/// Everything a call does with WebRTC, behind one small interface: the controller holds the call's logic and
/// the tests replace this with a fake. Swapping the media provider later (docs/VIDEO_CALLS_PLAN.md, section 7)
/// means a new implementation of this class, nothing else.
abstract class CallMedia {
  /// Asks for the microphone (and camera for [video]) and prepares the peer connection.
  /// Throws a `FriendlyException` when the person refused the permission.
  ///
  /// [relayOnly] makes the call use the relay server only (a dev-build testing switch): if it works, the relay
  /// path works.
  Future<void> open({
    required List<Map<String, dynamic>> iceServers,
    required bool video,
    bool relayOnly = false,
  });

  /// Caller: makes the offer (and sets it as the local description).
  Future<String> createOffer();

  /// Callee: takes the caller's offer and makes the answer.
  Future<String> createAnswer(String offer);

  /// Caller: takes the callee's answer.
  Future<void> acceptAnswer(String answer);

  Future<void> addRemoteCandidate(CallCandidate candidate);

  /// My ICE candidates as WebRTC finds them; they go to the other side through the call document.
  Stream<CallCandidate> get localCandidates;

  Stream<MediaLink> get link;

  /// Connection details for finding out why a call doesn't connect, about every two seconds.
  Stream<CallDiagnostics> get diagnostics;

  /// The details right now (null if there are none).
  Future<CallDiagnostics?> snapshot();

  /// For the call screen (null until available, and always null in tests).
  MediaStream? get localStream;
  Stream<MediaStream?> get remoteStream;

  Future<void> setMicEnabled(bool enabled);
  Future<void> setCameraEnabled(bool enabled);
  Future<void> switchCamera();
  Future<void> setSpeakerOn(bool on);

  /// Stops the camera and microphone and closes the connection. Safe to call more than once.
  Future<void> close();
}
