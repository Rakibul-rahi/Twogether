import 'package:couple/features/calls/application/call_push_handler.dart';
import 'package:couple/features/calls/application/native_call_ui.dart';
import 'package:couple/features/calls/domain/call.dart';
import 'package:couple/features/calls/domain/call_push.dart';
import 'package:flutter_test/flutter_test.dart';

import 'call_fakes.dart';

void main() {
  final created = DateTime(2026, 12, 14, 20);
  Map<String, dynamic> ring({Map<String, dynamic> over = const {}}) => {
    // What the Worker sends (everything is a string in FCM data).
    'type': 'call',
    'callId': 'k1',
    'coupleId': 'c1',
    'callType': 'video',
    'callerName': 'Sam',
    'createdAt': '${created.millisecondsSinceEpoch}',
    'title': 'Sam',
    'body': 'Incoming video call',
    ...over,
  };
  Map<String, dynamic> missed({Map<String, dynamic> over = const {}}) => {
    'type': 'call_missed',
    'callId': 'k1',
    'callType': 'audio',
    'title': 'Sam',
    'body': 'Missed voice call',
    ...over,
  };

  group('parsing a call push', () {
    test('a ring', () {
      final p = parseCallPush(ring())!;
      expect(
        (p.kind, p.callId, p.coupleId, p.callerName, p.type),
        (CallPushKind.ring, 'k1', 'c1', 'Sam', CallType.video),
      );
      expect(p.createdAt, created);
    });

    test('a missed call', () {
      final p = parseCallPush(missed())!;
      expect(
        (p.kind, p.callId, p.callerName, p.type),
        (CallPushKind.missed, 'k1', 'Sam', CallType.audio),
      );
    });

    test('anything else, or anything malformed, is not a call push', () {
      expect(parseCallPush({'type': 'message', 'messageId': 'm1'}), isNull);
      expect(parseCallPush(const {}), isNull);
      expect(parseCallPush(ring(over: {'callId': '../x'})), isNull);
      expect(parseCallPush(ring(over: {'callId': ''})), isNull);
      expect(parseCallPush(ring(over: {'coupleId': 'c1/x'})), isNull);
      expect(
        parseCallPush(ring(over: {'coupleId': ''})),
        isNull,
      ); // a ring needs the couple
      expect(
        parseCallPush(ring(over: {'createdAt': 'soon'})),
        isNull,
      ); // and a start time
      expect(parseCallPush(missed(over: {'callId': 7})), isNull);
    });

    test('a missing name falls back; a missing call type means voice', () {
      final p = parseCallPush(
        ring(over: {'callerName': '  ', 'title': null, 'callType': 'hologram'}),
      )!;
      expect((p.callerName, p.type), ('Your partner', CallType.audio));
    });

    test('stale rings: older than the limit; a phone clock behind the server is fine', () {
      final p = parseCallPush(ring())!;
      expect(isRingStale(p, created.add(const Duration(seconds: 74))), isFalse);
      expect(isRingStale(p, created.add(const Duration(seconds: 76))), isTrue);
      expect(
        isRingStale(p, created.subtract(const Duration(minutes: 5))),
        isFalse,
      );
      expect(
        isRingStale(parseCallPush(missed())!, created),
        isTrue,
      ); // no start time: never rings
    });
  });

  group('a call push reaching a phone with the app closed', () {
    late FakeNativeCallUi ui;
    setUp(() => ui = FakeNativeCallUi());
    final now = created.add(const Duration(seconds: 3));

    test(
      'a ring shows the phone\'s call screen, with the couple it came from',
      () async {
        await handleCallPush(ring(), ui, now: now);
        expect(ui.log, ['showIncoming k1 c1 Sam video']);
      },
    );

    test('a ring that arrived too late is ignored', () async {
      await handleCallPush(
        ring(),
        ui,
        now: created.add(const Duration(minutes: 3)),
      );
      expect(ui.log, isEmpty);
    });

    test('the same ring delivered twice rings once', () async {
      await handleCallPush(ring(), ui, now: now);
      await handleCallPush(ring(), ui, now: now);
      expect(ui.log, ['showIncoming k1 c1 Sam video']);
    });

    test('a different call rings even if another is up', () async {
      await handleCallPush(ring(), ui, now: now);
      await handleCallPush(ring(over: {'callId': 'k2'}), ui, now: now);
      expect(ui.log, [
        'showIncoming k1 c1 Sam video',
        'showIncoming k2 c1 Sam video',
      ]);
    });

    test('the caller giving up while it rings: stop ringing and leave a missed call', () async {
      await handleCallPush(ring(), ui, now: now);
      ui.log.clear();
      await handleCallPush(missed(), ui);
      expect(ui.log, ['end k1', 'showMissed k1 Sam audio']);
    });

    test('a missed-call push for a call that isn\'t ringing here does nothing (declined, rang out, or never rang)', () async {
      await handleCallPush(missed(), ui);
      expect(ui.log, isEmpty);
    });

    test(
      'a call I already accepted is never turned into a missed call',
      () async {
        ui.calls['k1'] = const NativeActiveCall(callId: 'k1', accepted: true);
        await handleCallPush(missed(), ui);
        expect(ui.log, isEmpty);
      },
    );

    test('pushes that are not about calls are left alone', () async {
      await handleCallPush({'type': 'message', 'messageId': 'm1'}, ui);
      expect(ui.log, isEmpty);
    });
  });

  group('declining a ringing call', () {
    test('writes "declined" as me', () async {
      final repo = FakeCallRepository()..incoming('k1');
      expect(
        await declineRingingCall(repo, coupleId: 'c1', callId: 'k1', uid: 'me'),
        isTrue,
      );
      expect(repo.docs['k1']!.status, CallStatus.declined);
      expect(repo.events, ['end k1 declined']);
    });

    test('a call that already changed (cancelled, answered elsewhere) is left alone, with no error', () async {
      final repo = FakeCallRepository()..incoming('k1');
      repo.partnerEnds('k1', CallStatus.cancelled);
      expect(
        await declineRingingCall(repo, coupleId: 'c1', callId: 'k1', uid: 'me'),
        isFalse,
      );
      expect(repo.docs['k1']!.status, CallStatus.cancelled);
    });

    test('a call that doesn\'t exist is not an error either', () async {
      final repo = FakeCallRepository();
      expect(
        await declineRingingCall(
          repo,
          coupleId: 'c1',
          callId: 'nope',
          uid: 'me',
        ),
        isFalse,
      );
    });
  });
}
