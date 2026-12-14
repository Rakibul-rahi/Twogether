import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../domain/call.dart';

/// What the Worker did with a ring request.
typedef RingResult = ({bool rang, CallStatus status});

/// Call documents in Firestore and the Worker's call endpoints. Kept thin on purpose: the call's state
/// machine lives in `CallController`, which the tests run against a fake of this class.
class CallRepository {
  CallRepository(this._db, this._backend);

  final FirebaseFirestore _db;
  final BackendClient _backend;

  CollectionReference<Map<String, dynamic>> _calls(String coupleId) =>
      _db.collection(FirestorePaths.calls(coupleId));

  DocumentReference<Map<String, dynamic>> _call(
    String coupleId,
    String callId,
  ) => _db.doc(FirestorePaths.call(coupleId, callId));

  Call? _parse(DocumentSnapshot<Map<String, dynamic>> d) {
    if (!d.exists) return null;
    try {
      return Call.fromJson(d.dataWithId());
    } catch (e) {
      debugPrint(
        'Skipping unreadable call ${d.id}: $e',
      ); // one bad document must not break calling
      return null;
    }
  }

  String newCallId(String coupleId) => _calls(coupleId).doc().id;

  /// STUN/TURN servers for one call, straight from the Worker (TURN credentials are short-lived).
  Future<List<Map<String, dynamic>>> iceServers(String coupleId) async {
    final res = await _backend.post('/calls/ice-servers', {
      'coupleId': coupleId,
    });
    return [
      for (final s in res['iceServers'] as List)
        Map<String, dynamic>.from(s as Map),
    ];
  }

  /// Starts a call: the document, ringing, with my offer.
  Future<void> create({
    required String coupleId,
    required String callId,
    required String callerId,
    required String calleeId,
    required CallType type,
    required String offer,
  }) => _call(coupleId, callId).set({
    'callerId': callerId,
    'calleeId': calleeId,
    'type': type.name,
    'status': CallStatus.ringing.name,
    'offer': offer,
    'createdAt': FieldValue.serverTimestamp(),
  });

  /// Asks the Worker to ring the partner's phone.
  Future<RingResult> ring(String coupleId, String callId) async {
    final res = await _backend.post('/calls/ring', {
      'coupleId': coupleId,
      'callId': callId,
    });
    final status =
        CallStatus.values.asNameMap()[res['status']] ?? CallStatus.unknown;
    return (rang: res['rang'] == true, status: status);
  }

  /// Stops the partner's phone ringing and leaves them a missed call. Best effort.
  Future<void> announceMissed(String coupleId, String callId) async {
    try {
      await _backend.post('/calls/cancel', {
        'coupleId': coupleId,
        'callId': callId,
      });
    } catch (e) {
      debugPrint('Missed-call push failed: $e');
    }
  }

  Stream<Call?> watch(String coupleId, String callId) =>
      _call(coupleId, callId).snapshots().map(_parse);

  /// Calls ringing for me right now (normally none or one).
  Stream<List<Call>> watchRingingFor(String coupleId, String uid) =>
      _calls(coupleId)
          .where('calleeId', isEqualTo: uid)
          .where('status', isEqualTo: CallStatus.ringing.name)
          .snapshots()
          .map((s) => [for (final d in s.docs) ?_parse(d)]);

  /// The callee picks up.
  Future<void> accept({
    required String coupleId,
    required String callId,
    required String answer,
  }) => _call(coupleId, callId).update({
    'status': CallStatus.accepted.name,
    'answer': answer,
    'answeredAt': FieldValue.serverTimestamp(),
  });

  /// Adds my newly gathered ICE candidates to my own field.
  Future<void> addCandidates({
    required String coupleId,
    required String callId,
    required bool asCaller,
    required List<CallCandidate> candidates,
  }) => _call(coupleId, callId).update({
    asCaller ? 'callerCandidates' : 'calleeCandidates': FieldValue.arrayUnion([
      for (final c in candidates) c.toJson(),
    ]),
  });

  /// Ends the call as [status] (declined, busy, cancelled, missed, or ended with a [reason]).
  Future<void> end({
    required String coupleId,
    required String callId,
    required String uid,
    required CallStatus status,
    CallEndReason? reason,
  }) => _call(coupleId, callId).update({
    'status': status.name,
    'endedAt': FieldValue.serverTimestamp(),
    'endedBy': uid,
    if (status == CallStatus.ended)
      'endReason': (reason ?? CallEndReason.hangup).name,
  });

  /// One read of the call (used when a write was refused because the call changed meanwhile).
  Future<Call?> fetch(String coupleId, String callId) async =>
      _parse(await _call(coupleId, callId).get());
}
