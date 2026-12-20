import 'package:couple/app/router.dart';
import 'package:couple/features/calls/application/call_controller.dart';
import 'package:couple/features/calls/application/call_media.dart';
import 'package:couple/features/calls/domain/call.dart';
import 'package:couple/features/calls/domain/call_diagnostics.dart';
import 'package:couple/features/calls/presentation/call_actions.dart';
import 'package:couple/features/calls/presentation/call_format.dart';
import 'package:couple/features/calls/presentation/call_screen.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/play/application/game_providers.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../play/game_fakes.dart';
import 'call_fakes.dart';

void main() {
  group('status line', () {
    const out = CallSession(
      phase: CallPhase.outgoing,
      isCaller: true,
      type: CallType.video,
    );
    CallSession ended(
      CallStatus st, {
      bool caller = true,
      CallEndReason? reason,
      Object? error,
    }) => CallSession(
      phase: CallPhase.ended,
      isCaller: caller,
      endStatus: st,
      endReason: reason,
      error: error,
    );

    test('each phase reads naturally', () {
      expect(callStatusText(out), 'Calling…');
      expect(
        callStatusText(
          const CallSession(phase: CallPhase.outgoing, mediaOpen: true),
        ),
        'Ringing…',
      );
      expect(
        callStatusText(
          const CallSession(phase: CallPhase.incoming, type: CallType.video),
        ),
        'Incoming video call',
      );
      expect(
        callStatusText(const CallSession(phase: CallPhase.incoming)),
        'Incoming voice call',
      );
      expect(
        callStatusText(const CallSession(phase: CallPhase.connecting)),
        'Connecting…',
      );
      expect(
        callStatusText(
          const CallSession(phase: CallPhase.connected),
          elapsed: const Duration(seconds: 247),
        ),
        '4:07',
      );
      expect(
        callStatusText(const CallSession(phase: CallPhase.reconnecting)),
        'Reconnecting…',
      );
    });

    test('how a call ended, from my side', () {
      expect(callStatusText(ended(CallStatus.declined)), 'Call declined');
      expect(
        callStatusText(ended(CallStatus.declined, caller: false)),
        'You declined',
      );
      expect(callStatusText(ended(CallStatus.busy)), 'Busy');
      expect(callStatusText(ended(CallStatus.missed)), 'No answer');
      expect(callStatusText(ended(CallStatus.cancelled)), 'Call cancelled');
      expect(
        callStatusText(ended(CallStatus.missed, caller: false)),
        'Missed call',
      );
      expect(
        callStatusText(ended(CallStatus.cancelled, caller: false)),
        'Missed call',
      );
      expect(callStatusText(ended(CallStatus.ended)), 'Call ended');
      expect(
        callStatusText(ended(CallStatus.ended, reason: CallEndReason.network)),
        'Call dropped: the connection was lost',
      );
      expect(
        callStatusText(ended(CallStatus.cancelled, error: Exception('x'))),
        startsWith("Couldn't connect the call."),
      );
    });

    test('durations', () {
      expect(callDuration(Duration.zero), '0:00');
      expect(callDuration(const Duration(minutes: 12, seconds: 5)), '12:05');
      expect(
        callDuration(const Duration(hours: 1, minutes: 2, seconds: 33)),
        '1:02:33',
      );
    });
  });

  group('call screen', () {
    late FakeCallRepository repo;
    late List<FakeCallMedia> medias;
    late List<bool> screenOn;
    late GoRouter router;
    late ProviderContainer container;
    late DateTime now;

    Future<void> pumpApp(
      WidgetTester tester, {
      String? partner = 'you',
      bool details = false,
    }) async {
      repo = FakeCallRepository();
      medias = [];
      screenOn = [];
      now = DateTime(2026, 12, 14, 20);
      router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Consumer(
              builder: (context, ref, _) {
                ref.watch(callNavigationProvider);
                ref.watch(incomingCallWatcherProvider);
                return Scaffold(
                  body: Column(
                    children: [
                      TextButton(
                        onPressed: () =>
                            startCallFromUi(context, ref, CallType.video),
                        child: const Text('video'),
                      ),
                      TextButton(
                        onPressed: () =>
                            startCallFromUi(context, ref, CallType.audio),
                        child: const Text('voice'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          GoRoute(path: Routes.call, builder: (_, _) => const CallScreen()),
          GoRoute(path: Routes.pair, builder: (_, _) => const Text('pairing')),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUidProvider.overrideWithValue('me'),
            currentCoupleIdProvider.overrideWithValue(
              partner == null ? null : 'c1',
            ),
            partnerIdProvider.overrideWithValue(partner),
            partnerProfileProvider.overrideWith(
              (ref) => Stream.value(
                const AppUser(id: 'you', displayName: 'Sam Lee'),
              ),
            ),
            routerProvider.overrideWithValue(router),
            callRepositoryProvider.overrideWithValue(repo),
            gameRepositoryProvider.overrideWithValue(FakeGames()),
            callMediaFactoryProvider.overrideWithValue(() {
              final m = FakeCallMedia();
              medias.add(m);
              return m;
            }),
            keepScreenOnProvider.overrideWithValue(
              (on) async => screenOn.add(on),
            ),
            callNowProvider.overrideWithValue(() => now),
            callDiagnosticsVisibleProvider.overrideWithValue(details),
          ],
          child: Builder(
            builder: (context) {
              container = ProviderScope.containerOf(context);
              return MaterialApp.router(routerConfig: router);
            },
          ),
        ),
      );
      await tester.pump();
    }

    /// Unmounts everything, so the call's timers and listeners are released before the test ends.
    Future<void> tearDownApp(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }

    /// Lets a push or pop (started from a listener) build and finish its transition.
    Future<void> frames(WidgetTester tester) async {
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    String path() =>
        router.routerDelegate.currentConfiguration.last.matchedLocation;

    testWidgets(
      'a video call opens the call screen with its controls; ending it closes the screen',
      (tester) async {
        await pumpApp(tester);
        await tester.tap(find.text('video'));
        await frames(tester);
        expect(path(), Routes.call);
        expect(find.text('Sam'), findsOneWidget);
        expect(find.text('Ringing…'), findsOneWidget);
        for (final label in ['Mute', 'Camera off', 'Flip', 'Speaker', 'End']) {
          expect(find.byTooltip(label), findsOneWidget, reason: label);
        }
        expect(screenOn.last, isTrue);

        await tester.tap(find.byTooltip('Mute'));
        await frames(tester);
        expect(medias.last.log, contains('mic false'));
        expect(find.byTooltip('Unmute'), findsOneWidget);

        await tester.tap(find.byTooltip('End'));
        await frames(tester);
        expect(repo.events, contains('end k1 cancelled'));
        expect(find.text('Call cancelled'), findsOneWidget);
        expect(screenOn.last, isFalse);

        await tester.pump(callEndedLinger);
        await frames(tester);
        expect(path(), '/');
        expect(container.read(callControllerProvider).phase, CallPhase.idle);
        await tearDownApp(tester);
      },
    );

    testWidgets(
      'dev builds show the connection details and keep a dropped call on screen until closed',
      (tester) async {
        await pumpApp(tester, details: true);
        await tester.tap(find.text('voice'));
        await frames(tester);
        medias.last.emitDiagnostics(
          const CallDiagnostics(
            iceState: 'Checking',
            local: {'host': 4, 'relay': 2},
          ),
        );
        await tester.pump();
        expect(find.textContaining('ICE Checking'), findsOneWidget);
        expect(find.textContaining('Mine: host 4 · relay 2'), findsOneWidget);

        repo.partnerAccepts('k1');
        await frames(tester);
        medias.last.finalDiagnostics = const CallDiagnostics(
          iceState: 'Failed',
          pairs: PairCounts(failed: 6),
        );
        medias.last.emitLink(MediaLink.failed);
        await frames(tester);
        expect(
          find.text('Call dropped: the connection was lost'),
          findsOneWidget,
        );
        expect(find.textContaining('ICE Failed'), findsOneWidget);
        expect(find.textContaining('6 failed'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        expect(path(), Routes.call); // stays: the details can be read
        await tester.tap(find.text('Close'));
        await frames(tester);
        expect(path(), '/');
        await tearDownApp(tester);
      },
    );

    testWidgets(
      'normal builds show no connection details, and a dropped call closes by itself',
      (tester) async {
        await pumpApp(tester);
        await tester.tap(find.text('voice'));
        await frames(tester);
        medias.last.emitDiagnostics(
          const CallDiagnostics(iceState: 'Checking'),
        );
        await tester.pump();
        expect(find.textContaining('ICE '), findsNothing);
        repo.partnerAccepts('k1');
        await frames(tester);
        medias.last.emitLink(MediaLink.failed);
        await frames(tester);
        expect(find.text('Close'), findsNothing);
        await tester.pump(callEndedLinger);
        await frames(tester);
        expect(path(), '/');
        await tearDownApp(tester);
      },
    );

    testWidgets(
      'a voice call has no camera controls and keeps the screen free to turn off',
      (tester) async {
        await pumpApp(tester);
        await tester.tap(find.text('voice'));
        await frames(tester);
        expect(find.byTooltip('Camera off'), findsNothing);
        expect(find.byTooltip('Flip'), findsNothing);
        expect(
          find.byTooltip('Phone'),
          findsOneWidget,
        ); // voice calls start at the ear
        expect(screenOn.where((on) => on), isEmpty);
        await tester.tap(find.byTooltip('End'));
        await tester.pump();
        await tearDownApp(tester);
      },
    );

    testWidgets(
      'the partner calls: the screen opens by itself; accepting connects; the timer runs',
      (tester) async {
        await pumpApp(tester);
        repo.incoming('in1', type: CallType.audio);
        await frames(tester);
        expect(path(), Routes.call);
        expect(find.text('Incoming voice call'), findsOneWidget);

        await tester.tap(find.byTooltip('Accept'));
        await frames(tester);
        expect(repo.events, contains('accept in1 my-answer'));
        expect(find.text('Connecting…'), findsOneWidget);

        medias.last.emitLink(MediaLink.connected);
        await frames(tester);
        expect(find.text('0:00'), findsOneWidget);
        now = now.add(const Duration(seconds: 65));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('1:05'), findsOneWidget);
        await tearDownApp(tester);
      },
    );

    testWidgets('declining an incoming call', (tester) async {
      await pumpApp(tester);
      repo.incoming('in1');
      await frames(tester);
      await tester.tap(find.byTooltip('Decline'));
      await frames(tester);
      expect(repo.events, contains('end in1 declined'));
      // ignore: avoid_print
      print(
        'DEBUG ${tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).toList()} ${container.read(callControllerProvider).phase} ${container.read(callControllerProvider).endStatus} ${path()}',
      );
      expect(find.text('You declined'), findsOneWidget);
      await tearDownApp(tester);
    });

    testWidgets('a failed call keeps its message on screen until closed', (
      tester,
    ) async {
      await pumpApp(tester);
      repo.failIceServers = Exception('offline');
      await tester.tap(find.text('video'));
      await frames(tester);
      expect(find.textContaining("Couldn't connect the call."), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      expect(path(), Routes.call); // no auto-close for an error
      await tester.tap(find.text('Close'));
      await frames(tester);
      expect(path(), '/');
      await tearDownApp(tester);
    });

    testWidgets('the back button does not leave a call in progress', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(find.text('voice'));
      await frames(tester);
      await tester.binding.handlePopRoute();
      await frames(tester);
      expect(path(), Routes.call);
      await tearDownApp(tester);
    });

    testWidgets('call buttons send someone who is not paired to pairing', (
      tester,
    ) async {
      await pumpApp(tester, partner: null);
      await tester.tap(find.text('video'));
      await frames(tester);
      expect(path(), Routes.pair);
      expect(repo.events, isEmpty);
      await tearDownApp(tester);
    });

    testWidgets(
      'a call button during a call goes back to it instead of starting another',
      (tester) async {
        await pumpApp(tester);
        await tester.tap(find.text('voice'));
        await frames(tester);
        router.go('/'); // e.g. the screen was left some other way
        await frames(tester);
        await tester.tap(find.text('video'));
        await frames(tester);
        expect(path(), Routes.call);
        expect(repo.events.where((e) => e.startsWith('create')), hasLength(1));
        await tearDownApp(tester);
      },
    );
  });
}
