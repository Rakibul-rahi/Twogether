import 'dart:async';

import 'package:couple/features/calls/application/call_controller.dart';
import 'package:couple/features/calls/application/call_media.dart';
import 'package:couple/features/calls/application/native_call_bridge.dart';
import 'package:couple/features/calls/application/native_call_ui.dart';
import 'package:couple/features/calls/domain/call.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'call_fakes.dart';

Future<void> settle() async {
  for (var i = 0; i < 12; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// The couple id, which a test can set after the app has "started" (a cold start from the lock screen).
class _CoupleId extends Notifier<String?> {
  @override
  String? build() => 'c1';
  void set(String? v) => state = v;
}

final _coupleIdProvider = NotifierProvider<_CoupleId, String?>(_CoupleId.new);

void main() {
  late FakeCallRepository repo;
  late FakeNativeCallUi ui;
  late List<FakeCallMedia> medias;
  late ProviderContainer c;
  late DateTime now;

  ProviderContainer make({String? coupleId = 'c1'}) {
    final container = ProviderContainer(
      overrides: [
        currentUidProvider.overrideWithValue('me'),
        _coupleIdProvider.overrideWith(() => _CoupleId()),
        currentCoupleIdProvider.overrideWith(
          (ref) => ref.watch(_coupleIdProvider),
        ),
        partnerIdProvider.overrideWithValue('you'),
        partnerProfileProvider.overrideWith(
          (ref) =>
              Stream.value(const AppUser(id: 'you', displayName: 'Sam Lee')),
        ),
        callNowProvider.overrideWithValue(() => now),
        callRepositoryProvider.overrideWithValue(repo),
        nativeCallUiProvider.overrideWithValue(ui),
        callMediaFactoryProvider.overrideWithValue(() {
          final m = FakeCallMedia();
          medias.add(m);
          return m;
        }),
        callTimingsProvider.overrideWithValue(
          const CallTimings(
            ringTimeout: Duration(milliseconds: 400),
            connectTimeout: Duration(seconds: 5),
            candidateBatch: Duration(milliseconds: 20),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(callControllerProvider, (_, _) {});
    container.listen(partnerProfileProvider, (_, _) {});
    if (coupleId == null) container.read(_coupleIdProvider.notifier).set(null);
    return container;
  }

  Future<void> start() async {
    c.listen(callNativeBridgeProvider, (_, _) {});
    await settle();
  }

  setUp(() {
    repo = FakeCallRepository();
    ui = FakeNativeCallUi();
    medias = [];
    now = DateTime.now();
    c = make();
  });

  CallController ctl() => c.read(callControllerProvider.notifier);
  CallSession s() => c.read(callControllerProvider);

  test('a voice call is routed through the phone\'s call: earpiece once connected, then the speaker button', () async {
    await start();
    await ctl().startCall(CallType.audio);
    await settle();
    final id = s().callId!;
    repo.partnerAccepts(id);
    await settle();
    expect(
      ui.log.where((e) => e.startsWith('route')),
      isEmpty,
    ); // not before the media is up
    medias.last.emitLink(MediaLink.connected);
    await settle();
    expect(ui.log.last, 'route $id phone');

    await ctl().toggleSpeaker();
    await settle();
    expect(ui.log.last, 'route $id speaker');
    expect(medias.last.log, contains('speaker true'));

    // Asked once more a moment after connecting, with the choice made since.
    await Future<void>.delayed(
      nativeRouteRetry + const Duration(milliseconds: 100),
    );
    expect(ui.log.where((e) => e.startsWith('route')), [
      'route $id phone',
      'route $id speaker',
      'route $id speaker',
    ]);
    await ctl().hangUp();
    await settle();
  });

  group('answering on the phone\'s own call screen', () {
    test(
      'Accept, app already running: the call is loaded, answered and connects',
      () async {
        await start();
        repo.incoming('in1');
        ui.calls['in1'] = const NativeActiveCall(
          callId: 'in1',
          accepted: false,
          coupleId: 'c1',
        );
        ui.tap(NativeCallEventKind.accepted, 'in1', coupleId: 'c1');
        await settle();
        expect(repo.events, contains('accept in1 my-answer'));
        expect(s().phase, CallPhase.connecting);
        expect(s().callId, 'in1');
        // The phone's UI already runs the ongoing-call service for a call accepted there: not started twice.
        expect(ui.log.where((e) => e.startsWith('startOngoing')), isEmpty);

        medias.last.emitLink(MediaLink.connected);
        await settle();
        expect(ui.log, contains('connected in1'));

        await ctl().hangUp();
        await settle();
        expect(ui.log.last, 'end in1');
        expect(s().phase, CallPhase.ended);
      },
    );

    test('Accept while the in-app incoming screen is already up: answers that call', () async {
      await start();
      final call = repo.incoming('in1');
      ctl().showIncoming(call);
      ui.tap(NativeCallEventKind.accepted, 'in1');
      await settle();
      expect(repo.events.where((e) => e.startsWith('accept')), hasLength(1));
      expect(s().phase, CallPhase.connecting);
    });

    test(
      'Decline: written to the call even if the app never showed it',
      () async {
        await start();
        repo.incoming('in1');
        ui.tap(NativeCallEventKind.declined, 'in1', coupleId: 'c1');
        await settle();
        expect(repo.docs['in1']!.status, CallStatus.declined);
        expect(s().phase, CallPhase.idle);
      },
    );

    test(
      'Decline while the in-app incoming screen is up: ends it there too',
      () async {
        await start();
        ctl().showIncoming(repo.incoming('in1'));
        ui.tap(NativeCallEventKind.declined, 'in1');
        await settle();
        expect(repo.docs['in1']!.status, CallStatus.declined);
        expect(s().endStatus, CallStatus.declined);
      },
    );

    test('Accept for a call that was cancelled meanwhile: nothing starts, and the phone\'s call UI is cleared', () async {
      await start();
      repo.incoming('in1');
      repo.partnerEnds('in1', CallStatus.cancelled);
      ui.calls['in1'] = const NativeActiveCall(callId: 'in1', accepted: true);
      ui.tap(NativeCallEventKind.accepted, 'in1');
      await settle();
      expect(s().phase, CallPhase.idle);
      expect(medias, isEmpty);
      expect(ui.log, contains('end in1'));
    });

    test('Accept on a call that is a little older than the ring (the app took time to start) still answers', () async {
      await start();
      repo.incoming(
        'in1',
        createdAt: DateTime.now().subtract(const Duration(seconds: 60)),
      );
      ui.tap(NativeCallEventKind.accepted, 'in1');
      await settle();
      expect(repo.events, contains('accept in1 my-answer'));
    });

    test('a call that is far too old is not answered', () async {
      await start();
      repo.incoming(
        'in1',
        createdAt: DateTime.now().subtract(const Duration(minutes: 10)),
      );
      ui.tap(NativeCallEventKind.accepted, 'in1');
      await settle();
      expect(repo.events.where((e) => e.startsWith('accept')), isEmpty);
      expect(s().phase, CallPhase.idle);
    });

    test('the app started by the Accept tap: the call the phone remembers is answered once the couple has loaded', () async {
      c = make(coupleId: null); // signed in, couple not loaded yet
      ui.startupCalls = const [
        NativeActiveCall(callId: 'in1', accepted: true, coupleId: 'c1'),
      ];
      repo.incoming('in1');
      await start();
      expect(
        repo.events.where((e) => e.startsWith('accept')),
        isEmpty,
      ); // not ready
      expect(s().phase, CallPhase.idle);

      c.read(_coupleIdProvider.notifier).set('c1'); // the profile arrives
      await settle();
      expect(repo.events, contains('accept in1 my-answer'));
      expect(s().phase, CallPhase.connecting);
    });

    test('an answer that waited too long for the app to start is dropped, not carried out much later', () async {
      c = make(coupleId: null);
      repo.incoming('in1');
      await start();
      ui.tap(NativeCallEventKind.accepted, 'in1');
      await settle();
      now = now.add(const Duration(minutes: 3));
      c.read(_coupleIdProvider.notifier).set('c1');
      await settle();
      expect(repo.events.where((e) => e.startsWith('accept')), isEmpty);
      expect(s().phase, CallPhase.idle);
    });

    test('a call the phone remembers as ringing (not accepted) is not answered on its own', () async {
      ui.startupCalls = const [
        NativeActiveCall(callId: 'in1', accepted: false),
      ];
      repo.incoming('in1');
      await start();
      expect(repo.events.where((e) => e.startsWith('accept')), isEmpty);
    });

    test('Decline while I am in another call still reaches the caller; Accept is not honoured', () async {
      await start();
      await ctl().startCall(CallType.audio);
      repo.incoming('in1');
      ui.tap(NativeCallEventKind.declined, 'in1', coupleId: 'c1');
      await settle();
      expect(repo.docs['in1']!.status, CallStatus.declined);
      expect(s().callId, 'k1');

      repo.incoming('in2');
      ui.tap(NativeCallEventKind.accepted, 'in2');
      await settle();
      expect(s().callId, 'k1');
      expect(repo.docs['in2']!.status, CallStatus.ringing);
    });
  });

  group('showing my call on the phone', () {
    test('a call I start gets the ongoing-call notification (it keeps the mic alive), and goes when it ends', () async {
      await start();
      await ctl().startCall(CallType.video);
      await settle();
      expect(ui.log, ['startOngoing k1 Sam video']);
      repo.partnerAccepts('k1');
      await settle();
      medias.last.emitLink(MediaLink.connected);
      await settle();
      // A video call is heard on the loudspeaker, asked of the phone's call once it is up.
      expect(ui.log, [
        'startOngoing k1 Sam video',
        'connected k1',
        'route k1 speaker',
      ]);
      await ctl().hangUp();
      await settle();
      expect(ui.log.last, 'end k1');
      expect(ui.log.where((e) => e.startsWith('startOngoing')), hasLength(1));
    });

    test('a call I answer in the app also gets it', () async {
      await start();
      ctl().showIncoming(repo.incoming('in1', type: CallType.audio));
      await ctl().accept();
      await settle();
      expect(ui.log, ['startOngoing in1 Sam audio']);
    });

    test('answering in the app while the phone\'s ring screen is still up takes it down, and its echo is not a hang-up', () async {
      await start();
      ui.calls['in1'] = const NativeActiveCall(
        callId: 'in1',
        accepted: false,
        coupleId: 'c1',
      );
      ctl().showIncoming(repo.incoming('in1'));
      await ctl().accept();
      await settle();
      expect(ui.log, ['end in1', 'startOngoing in1 Sam video']);
      ui.tap(
        NativeCallEventKind.ended,
        'in1',
      ); // the phone reports the ring screen as ended
      await settle();
      expect(s().phase, CallPhase.connecting);
      expect(repo.events.where((e) => e.startsWith('end ')), isEmpty);
    });

    test('declining in the app takes the phone\'s ring screen down', () async {
      await start();
      ui.calls['in1'] = const NativeActiveCall(callId: 'in1', accepted: false);
      ctl().showIncoming(repo.incoming('in1'));
      await ctl().decline();
      await settle();
      expect(ui.log, ['end in1']);
    });

    test('"Hang up" on the ongoing-call notification ends the call', () async {
      await start();
      await ctl().startCall(CallType.audio);
      repo.partnerAccepts('k1');
      await settle();
      medias.last.emitLink(MediaLink.connected);
      await settle();
      ui.tap(NativeCallEventKind.ended, 'k1');
      await settle();
      expect(repo.events.last, 'end k1 ended hangup');
      expect(s().phase, CallPhase.ended);
    });

    test('an "ended" event for another call, or for a call that is over, does nothing', () async {
      await start();
      await ctl().startCall(CallType.audio);
      ui.tap(NativeCallEventKind.ended, 'someone-else');
      await settle();
      expect(s().phase, CallPhase.outgoing);
      await ctl().hangUp();
      await settle();
      final writes = repo.events.length;
      ui.tap(NativeCallEventKind.ended, 'k1');
      await settle();
      expect(repo.events, hasLength(writes));
    });
  });
}
