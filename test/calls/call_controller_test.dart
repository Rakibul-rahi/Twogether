import 'package:couple/core/errors/friendly_error.dart';
import 'package:couple/features/calls/application/call_controller.dart';
import 'package:couple/features/calls/application/call_debug.dart';
import 'package:couple/features/calls/domain/call_diagnostics.dart';
import 'package:couple/features/calls/application/call_media.dart';
import 'package:couple/features/calls/domain/call.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'call_fakes.dart';

Future<void> settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<void> wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

CallCandidate cand(String c) =>
    CallCandidate(candidate: c, sdpMid: '0', sdpMLineIndex: 0);

void main() {
  late FakeCallRepository repo;
  late List<FakeCallMedia> medias;
  late ProviderContainer c;
  Object? failNextOpen;
  var earlyCandidates = <String>[];

  ProviderContainer make({String? coupleId = 'c1', String? partner = 'you'}) {
    final container = ProviderContainer(
      overrides: [
        currentUidProvider.overrideWithValue('me'),
        currentCoupleIdProvider.overrideWithValue(coupleId),
        partnerIdProvider.overrideWithValue(partner),
        callRepositoryProvider.overrideWithValue(repo),
        callMediaFactoryProvider.overrideWithValue(() {
          final m = FakeCallMedia()
            ..failOpen = failNextOpen
            ..candidatesOnOffer = earlyCandidates;
          failNextOpen = null;
          medias.add(m);
          return m;
        }),
        callTimingsProvider.overrideWithValue(
          const CallTimings(
            ringTimeout: Duration(milliseconds: 150),
            connectTimeout: Duration(milliseconds: 150),
            candidateBatch: Duration(milliseconds: 20),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(callControllerProvider, (_, _) {});
    return container;
  }

  setUp(() {
    repo = FakeCallRepository();
    medias = [];
    failNextOpen = null;
    earlyCandidates = [];
    c = make();
  });

  CallController ctl() => c.read(callControllerProvider.notifier);
  CallSession s() => c.read(callControllerProvider);
  FakeCallMedia media() => medias.last;

  group('calling my partner', () {
    test('creates the ringing call with my offer, rings, and sends my candidates in one batch', () async {
      await ctl().startCall(CallType.video);
      expect(s().phase, CallPhase.outgoing);
      expect(s().isCaller, isTrue);
      expect(s().cameraOn, isTrue);
      expect(media().log, ['open video=true servers=1', 'createOffer']);
      expect(repo.events, ['iceServers', 'create k1 video', 'ring k1']);
      final call = repo.docs['k1']!;
      expect(
        (call.callerId, call.calleeId, call.offer, call.status),
        ('me', 'you', 'my-offer', CallStatus.ringing),
      );

      media()
        ..emitCandidate('a')
        ..emitCandidate('b')
        ..emitCandidate('c');
      await wait(40);
      expect(repo.candidateWrites.map((w) => w.length), [3]);
      expect(repo.docs['k1']!.callerCandidates.map((c) => c.candidate), [
        'a',
        'b',
        'c',
      ]);
    });

    test(
      'candidates found before the call document exists are sent once it does',
      () async {
        earlyCandidates = ['early'];
        repo.createDelay = const Duration(
          milliseconds: 80,
        ); // slower than a candidate batch
        await ctl().startCall(CallType.audio);
        await wait(40);
        expect(repo.docs['k1']!.callerCandidates.map((c) => c.candidate), [
          'early',
        ]);
      },
    );

    test('never sends more candidates than the rules allow', () async {
      await ctl().startCall(CallType.audio);
      for (var i = 0; i < 70; i++) {
        media().emitCandidate('c$i');
      }
      await wait(40);
      media().emitCandidate('late');
      await wait(40);
      expect(repo.docs['k1']!.callerCandidates, hasLength(callMaxCandidates));
    });

    test('partner answers: answer applied, their candidates applied once each, connected, then I hang up', () async {
      await ctl().startCall(CallType.video);
      repo.partnerAccepts('k1');
      await settle();
      expect(s().phase, CallPhase.connecting);
      expect(media().log, contains('acceptAnswer their-answer'));

      repo.partnerCandidates('k1', [cand('x'), cand('y')]);
      await settle();
      repo.partnerCandidates('k1', [cand('z')]);
      await settle();
      expect(media().remote.map((c) => c.candidate), ['x', 'y', 'z']);

      media().emitLink(MediaLink.connected);
      await settle();
      expect(s().phase, CallPhase.connected);
      expect(s().connectedAt, isNotNull);

      await ctl().hangUp();
      expect(repo.events.last, 'end k1 ended hangup');
      expect(s().phase, CallPhase.ended);
      expect(s().endStatus, CallStatus.ended);
      expect(media().closed, isTrue);
    });

    test('nobody answers: after the ring timeout the call is missed and the partner told', () async {
      await ctl().startCall(CallType.audio);
      await wait(200);
      expect(
        repo.events,
        containsAllInOrder(['end k1 missed', 'announceMissed k1']),
      );
      expect(s().phase, CallPhase.ended);
      expect(s().endStatus, CallStatus.missed);
      expect(media().closed, isTrue);
    });

    test('I cancel while it rings: cancelled, partner told, no missed timer firing later', () async {
      await ctl().startCall(CallType.audio);
      await ctl().hangUp();
      expect(
        repo.events,
        containsAllInOrder(['end k1 cancelled', 'announceMissed k1']),
      );
      expect(s().endStatus, CallStatus.cancelled);
      await wait(200);
      expect(repo.events.where((e) => e.startsWith('end')), hasLength(1));
    });

    test('partner declines: ends here, media released', () async {
      await ctl().startCall(CallType.video);
      repo.partnerEnds('k1', CallStatus.declined);
      await settle();
      expect(s().phase, CallPhase.ended);
      expect(s().endStatus, CallStatus.declined);
      expect(media().closed, isTrue);
    });

    test(
      'partner hangs up a connected call: ends here with their reason',
      () async {
        await ctl().startCall(CallType.audio);
        repo.partnerAccepts('k1');
        await settle();
        media().emitLink(MediaLink.connected);
        repo.partnerEnds('k1', CallStatus.ended, reason: CallEndReason.network);
        await settle();
        expect(
          (s().endStatus, s().endReason),
          (CallStatus.ended, CallEndReason.network),
        );
        expect(
          repo.events.where((e) => e.startsWith('end')),
          isEmpty,
        ); // nothing written by me
      },
    );

    test(
      'we both called at once and mine came second: mine ends as busy',
      () async {
        repo.ringResult = (rang: false, status: CallStatus.busy);
        await ctl().startCall(CallType.audio);
        await settle();
        expect(s().phase, CallPhase.ended);
        expect(s().endStatus, CallStatus.busy);
        expect(media().closed, isTrue);
      },
    );

    test('busy is followed from the ring reply alone, before any snapshot shows it', () async {
      repo
        ..ringResult = (rang: false, status: CallStatus.busy)
        ..publishBusy = false;
      await ctl().startCall(CallType.audio);
      expect(s().endStatus, CallStatus.busy);
      expect(media().closed, isTrue);
    });

    test(
      'a failed ring request keeps the call going (an open app still sees it)',
      () async {
        repo.failRing = Exception('worker down');
        await ctl().startCall(CallType.audio);
        expect(s().phase, CallPhase.outgoing);
      },
    );

    test('no call servers: ends with the error, nothing created', () async {
      repo.failIceServers = Exception('offline');
      await ctl().startCall(CallType.video);
      expect(s().phase, CallPhase.ended);
      expect(s().error, isNotNull);
      expect(repo.docs, isEmpty);
      expect(medias, isEmpty);
    });

    test('microphone refused: ends with the friendly message, nothing created, media released', () async {
      failNextOpen = const FriendlyException(
        'Allow microphone access in Settings to make calls.',
      );
      await ctl().startCall(CallType.audio);
      expect(s().phase, CallPhase.ended);
      expect(
        friendlyError(s().error!),
        'Allow microphone access in Settings to make calls.',
      );
      expect(repo.docs, isEmpty);
      expect(media().closed, isTrue);
    });

    test('not paired: refuses with a friendly message', () async {
      c = make(partner: null);
      await ctl().startCall(CallType.audio);
      expect(s().phase, CallPhase.ended);
      expect(s().error, isA<FriendlyException>());
      expect(repo.events, isEmpty);
    });

    test('a second call cannot start while one is in progress', () async {
      await ctl().startCall(CallType.audio);
      await ctl().startCall(CallType.video);
      expect(repo.events.where((e) => e.startsWith('create')), hasLength(1));
      expect(s().type, CallType.audio);
    });

    test('my hang-up crosses their answer: the refused write makes me follow the answered call', () async {
      await ctl().startCall(CallType.audio);
      repo.silently(
        'k1',
        (c) => c.copyWith(status: CallStatus.accepted, answer: 'their-answer'),
      );
      await ctl()
          .hangUp(); // cancelling is refused: the call is already accepted
      await settle();
      expect(s().phase, CallPhase.connecting);
      expect(media().log, contains('acceptAnswer their-answer'));
      expect(repo.events, isNot(contains('announceMissed k1')));
    });

    test('the media fails: the call ends with a network reason', () async {
      await ctl().startCall(CallType.audio);
      repo.partnerAccepts('k1');
      await settle();
      media().emitLink(MediaLink.connected);
      await settle();
      media().emitLink(MediaLink.interrupted);
      await settle();
      expect(s().phase, CallPhase.reconnecting);
      media().emitLink(MediaLink.failed);
      await settle();
      expect(repo.events.last, 'end k1 ended network');
      expect(s().endReason, CallEndReason.network);
    });

    test('answered but never connects: ends with a network reason after the connect timeout', () async {
      await ctl().startCall(CallType.audio);
      repo.partnerAccepts('k1');
      await settle();
      await wait(200);
      expect(repo.events.last, 'end k1 ended network');
      expect(s().phase, CallPhase.ended);
    });

    test(
      'the relay-only switch reaches the media; it is off by default',
      () async {
        await ctl().startCall(CallType.audio);
        expect(media().log.first, 'open video=false servers=1');
        await ctl().hangUp();
        ctl().dismiss();
        c.read(callRelayOnlyProvider.notifier).state = true;
        await ctl().startCall(CallType.audio);
        expect(media().log.first, 'open video=false servers=1 relayOnly');
      },
    );

    test('connection details follow the call, and the last look is kept when it ends', () async {
      await ctl().startCall(CallType.audio);
      expect(s().diagnostics, isNull);
      media().emitDiagnostics(
        const CallDiagnostics(iceState: 'Checking', local: {'relay': 2}),
      );
      await settle();
      expect(s().diagnostics!.iceState, 'Checking');
      media().finalDiagnostics = const CallDiagnostics(
        iceState: 'Failed',
        local: {'relay': 2, 'host': 4},
      );
      repo.partnerAccepts('k1');
      await settle();
      media().emitLink(MediaLink.failed);
      await settle();
      expect(s().phase, CallPhase.ended);
      expect(s().endReason, CallEndReason.network);
      expect(
        s().diagnostics!.iceState,
        'Failed',
      ); // the final snapshot, not the earlier one
      expect(s().diagnostics!.local['host'], 4);
    });

    test('dismiss returns to idle only once the call has ended', () async {
      await ctl().startCall(CallType.audio);
      ctl().dismiss();
      expect(s().phase, CallPhase.outgoing);
      await ctl().hangUp();
      ctl().dismiss();
      expect(s().phase, CallPhase.idle);
    });

    test('in-call controls reach the media', () async {
      await ctl().startCall(CallType.video);
      await ctl().toggleMic();
      await ctl().toggleCamera();
      await ctl().switchCamera();
      await ctl().toggleSpeaker();
      expect(media().log.skip(2), [
        'mic false',
        'camera false',
        'switchCamera',
        'speaker false',
      ]);
      expect(
        (s().micOn, s().cameraOn, s().frontCamera, s().speakerOn),
        (false, false, false, false),
      );
    });

    test('camera controls do nothing on a voice call', () async {
      await ctl().startCall(CallType.audio);
      await ctl().toggleCamera();
      await ctl().switchCamera();
      expect(media().log.skip(2), isEmpty);
    });
  });

  group('my partner calls me', () {
    test('a fresh ringing call shows as incoming; answering sends my answer and candidates', () async {
      final call = repo.incoming('in1', candidates: [cand('p1')]);
      ctl().showIncoming(call);
      expect(s().phase, CallPhase.incoming);
      expect(
        (s().isCaller, s().partnerId, s().type),
        (false, 'you', CallType.video),
      );

      await ctl().accept();
      expect(media().log, [
        'open video=true servers=1',
        'createAnswer offer-in1',
      ]);
      expect(repo.events, contains('accept in1 my-answer'));
      expect(media().remote.map((c) => c.candidate), ['p1']);
      expect(s().phase, CallPhase.connecting);

      media().emitCandidate('m1');
      await wait(40);
      expect(repo.docs['in1']!.calleeCandidates.map((c) => c.candidate), [
        'm1',
      ]);

      repo.partnerCandidates('in1', [cand('p2')]);
      await settle();
      expect(media().remote.map((c) => c.candidate), ['p1', 'p2']);

      media().emitLink(MediaLink.connected);
      await settle();
      expect(s().phase, CallPhase.connected);
    });

    test('a stale or someone else\'s ringing call is ignored', () async {
      ctl().showIncoming(
        repo.incoming(
          'old',
          createdAt: DateTime.now().subtract(const Duration(seconds: 60)),
        ),
      );
      expect(s().phase, CallPhase.idle);
      ctl().showIncoming(
        Call(
          id: 'x',
          callerId: 'me',
          calleeId: 'you',
          status: CallStatus.ringing,
          createdAt: DateTime.now(),
        ),
      );
      expect(s().phase, CallPhase.idle);
    });

    test('I decline', () async {
      ctl().showIncoming(repo.incoming('in1'));
      await ctl().decline();
      expect(repo.events, contains('end in1 declined'));
      expect(s().endStatus, CallStatus.declined);
      expect(medias, isEmpty); // the camera never opened
    });

    test('the caller gives up while it rings: ends here as missed', () async {
      ctl().showIncoming(repo.incoming('in1'));
      await settle();
      repo.partnerEnds('in1', CallStatus.missed);
      await settle();
      expect(s().endStatus, CallStatus.missed);
    });

    test('I answer just as they cancel: the refused answer ends the call as cancelled', () async {
      ctl().showIncoming(repo.incoming('in1'));
      await settle();
      repo.partnerEnds('in1', CallStatus.cancelled, publish: false);
      await ctl().accept();
      expect(s().phase, CallPhase.ended);
      expect(s().endStatus, CallStatus.cancelled);
      expect(media().closed, isTrue);
    });

    test('they hang up mid-call', () async {
      ctl().showIncoming(repo.incoming('in1', type: CallType.audio));
      await ctl().accept();
      media().emitLink(MediaLink.connected);
      await settle();
      repo.partnerEnds('in1', CallStatus.ended, reason: CallEndReason.hangup);
      await settle();
      expect((s().phase, s().endStatus), (CallPhase.ended, CallStatus.ended));
      expect(media().closed, isTrue);
    });

    test('hanging up an incoming call declines it', () async {
      ctl().showIncoming(repo.incoming('in1'));
      await ctl().hangUp();
      expect(repo.events, contains('end in1 declined'));
    });
  });

  group('incoming call watcher', () {
    test(
      'shows a call that starts ringing for me while the app is open',
      () async {
        c.listen(incomingCallWatcherProvider, (_, _) {});
        await settle();
        repo.incoming('in1');
        await settle();
        expect((s().phase, s().callId), (CallPhase.incoming, 'in1'));
      },
    );

    test('when we both call at once, their call shows as soon as mine closes as busy', () async {
      c.listen(incomingCallWatcherProvider, (_, _) {});
      await settle();
      repo.ringResult = (rang: false, status: CallStatus.busy);
      final started = ctl().startCall(CallType.audio);
      repo.incoming(
        'theirs',
        createdAt: DateTime.now().subtract(const Duration(seconds: 1)),
      );
      await started;
      await settle();
      expect((s().phase, s().callId), (CallPhase.incoming, 'theirs'));
    });

    test('a call I just declined never comes back from a ringing list that hasn\'t caught up', () async {
      final call = repo.incoming('in1');
      ctl().showIncoming(call);
      await ctl().decline();
      ctl().dismiss();
      ctl().showIncoming(call); // the stale copy, still "ringing"
      expect(s().phase, CallPhase.idle);
    });

    test('leaves my ongoing call alone', () async {
      c.listen(incomingCallWatcherProvider, (_, _) {});
      await ctl().startCall(CallType.audio);
      repo.incoming('in1');
      await settle();
      expect(s().callId, 'k1');
    });
  });
}
