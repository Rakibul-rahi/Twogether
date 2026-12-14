import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:couple/features/calls/domain/call.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime(2026, 12, 14, 10);

  test('reads a call document as Firestore returns it', () {
    final call = Call.fromJson({
      'id': 'k1',
      'callerId': 'me',
      'calleeId': 'you',
      'type': 'video',
      'status': 'accepted',
      'offer': 'o',
      'answer': 'a',
      'callerCandidates': [
        {'candidate': 'c1', 'sdpMid': '0', 'sdpMLineIndex': 0},
      ],
      'createdAt': Timestamp.fromDate(t0),
      'answeredAt': Timestamp.fromDate(t0.add(const Duration(seconds: 5))),
      'endedAt': Timestamp.fromDate(
        t0.add(const Duration(minutes: 3, seconds: 5)),
      ),
      'endReason': 'hangup',
    });
    expect(call.type, CallType.video);
    expect(call.status, CallStatus.accepted);
    expect(call.callerCandidates.single.candidate, 'c1');
    expect(call.calleeCandidates, isEmpty);
    expect(call.duration, const Duration(minutes: 3));
    expect(call.remoteCandidates('you').single.candidate, 'c1');
    expect(call.remoteCandidates('me'), isEmpty);
  });

  test('values from a newer app version never crash', () {
    final call = Call.fromJson({
      'id': 'k1',
      'callerId': 'a',
      'calleeId': 'b',
      'type': 'hologram',
      'status': 'on_hold',
      'endReason': 'meteor',
    });
    expect(call.type, CallType.audio);
    expect(call.status, CallStatus.unknown);
    expect(call.status.isLive, isFalse);
    expect(call.endReason, CallEndReason.error);
  });

  test('ringing for me: only a ringing call to me, started less than the ring timeout ago', () {
    final call = Call(
      id: 'k',
      callerId: 'you',
      calleeId: 'me',
      status: CallStatus.ringing,
      createdAt: t0,
    );
    expect(
      call.isRingingFor('me', t0.add(const Duration(seconds: 44))),
      isTrue,
    );
    expect(call.isRingingFor('me', t0.add(callRingTimeout)), isFalse);
    expect(call.isRingingFor('you', t0), isFalse);
    expect(
      call.copyWith(status: CallStatus.cancelled).isRingingFor('me', t0),
      isFalse,
    );
    expect(call.copyWith(createdAt: null).isRingingFor('me', t0), isFalse);
  });
}
