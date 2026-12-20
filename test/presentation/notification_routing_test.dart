import 'dart:async';

import 'package:couple/features/calls/application/native_call_bridge.dart';
import 'package:couple/app/notification_routing.dart';
import 'package:couple/app/router.dart';
import 'package:couple/core/firebase/firebase_providers.dart';
import 'package:couple/core/notifications/push_service.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/features/auth/application/auth_providers.dart';
import 'package:couple/features/home_widget/home_widget_sync.dart';
import 'package:couple/features/love/application/love_providers.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:couple/features/quiz/application/quiz_providers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeMessaging implements FirebaseMessaging {
  _FakeMessaging(this.initial);
  final RemoteMessage? initial;
  @override
  Future<RemoteMessage?> getInitialMessage() async => initial;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUser extends Fake implements User {
  @override
  String get uid => 'me';
}

Future<void> settle() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  group('where a tapped notification goes', () {
    test('each kind opens its own screen', () {
      expect(routeForNotification({'type': 'tap'}), Routes.home);
      expect(routeForNotification({'type': 'paired'}), Routes.home);
      expect(routeForNotification({'type': 'account_closed'}), Routes.home);
      expect(routeForNotification({'type': 'doodle'}), '/memories/doodles');
      expect(routeForNotification({'type': 'message', 'messageId': 'm1'}), Routes.chat); // Chat, whichever message it was
      expect(routeForNotification({'type': 'call', 'callId': 'k1'}), Routes.chat); // a still-ringing call shows by itself
      expect(routeForNotification({'type': 'call_missed', 'callId': 'k1'}), Routes.chat);
      expect(
        routeForNotification({'type': 'moment', 'momentId': 'm1'}),
        Routes.moments,
      );
      expect(
        routeForNotification({'type': 'letter', 'letterId': 'L1'}),
        '/memories/letters/L1',
      );
      expect(
        routeForNotification({'type': 'letter_opened', 'letterId': 'L1'}),
        '/memories/letters/L1',
      );
      expect(
        routeForNotification({'type': 'question', 'dateKey': '2026-12-14'}),
        Routes.together,
      );
      expect(
        routeForNotification({'type': 'quiz', 'sessionId': 's-1_x'}),
        '/quizzes/result/s-1_x',
      );
      expect(routeForNotification({'type': 'game', 'sessionId': 'g-1_x'}), '/play/g-1_x');
    });

    test('missing ids fall back to the list, odd ids never build odd paths, unknown kinds do nothing', () {
      expect(routeForNotification({'type': 'letter'}), Routes.letters);
      expect(routeForNotification({'type': 'quiz'}), Routes.quizzes);
      expect(routeForNotification({'type': 'game'}), Routes.play);
      expect(routeForNotification({'type': 'game', 'sessionId': '../x'}), Routes.play);
      expect(
        routeForNotification({'type': 'quiz', 'sessionId': '../../settings'}),
        Routes.quizzes,
      );
      expect(
        routeForNotification({'type': 'quiz', 'sessionId': 'a/b'}),
        Routes.quizzes,
      );
      expect(
        routeForNotification({'type': 'letter', 'letterId': 42}),
        Routes.letters,
      );
      expect(routeForNotification({'type': 'something-new'}), isNull);
      expect(routeForNotification({}), isNull);
    });
  });

  group('the app opens it', () {
    Future<(GoRouter, StreamController<RemoteMessage>)> make(
      WidgetTester tester,
      RemoteMessage? initial,
    ) async {
      final router = GoRouter(
        initialLocation: Routes.home,
        routes: [
          GoRoute(path: Routes.home, builder: (_, _) => const SizedBox()),
          GoRoute(path: Routes.together, builder: (_, _) => const SizedBox()),
          GoRoute(
            path: '/quizzes/result/:id',
            builder: (_, _) => const SizedBox(),
          ),
        ],
      );
      final opened = StreamController<RemoteMessage>.broadcast();
      addTearDown(opened.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            routerProvider.overrideWithValue(router),
            messagingProvider.overrideWithValue(_FakeMessaging(initial)),
            notificationOpenedProvider.overrideWithValue(opened.stream),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              ref.watch(notificationRoutingProvider);
              return MaterialApp.router(routerConfig: router);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      return (router, opened);
    }

    String path(GoRouter r) => r.routerDelegate.currentConfiguration.uri.path;

    testWidgets('the notification that started the app', (tester) async {
      final (router, _) = await make(
        tester,
        const RemoteMessage(data: {'type': 'quiz', 'sessionId': 's9'}),
      );
      expect(path(router), '/quizzes/result/s9');
    });

    testWidgets('a notification tapped while the app was in the background', (
      tester,
    ) async {
      final (router, opened) = await make(tester, null);
      expect(path(router), Routes.home);
      opened.add(
        const RemoteMessage(
          data: {'type': 'question', 'dateKey': '2026-12-14'},
        ),
      );
      await tester.pumpAndSettle();
      expect(path(router), Routes.together);
    });

    testWidgets('an unknown notification leaves you where you are', (
      tester,
    ) async {
      final (router, opened) = await make(tester, null);
      opened.add(const RemoteMessage(data: {'type': 'mystery'}));
      await tester.pumpAndSettle();
      expect(path(router), Routes.home);
    });
  });

  group('links survive the splash', () {
    test('only paths inside the app are followed', () {
      expect(
        safeInternalPath('/memories/letters/abc'),
        '/memories/letters/abc',
      );
      expect(
        safeInternalPath('/quizzes/result/s1?x=1'),
        '/quizzes/result/s1?x=1',
      );
      for (final bad in [
        null,
        '',
        'memories',
        'https://evil.example/x',
        '//evil.example/x',
        '/redirect?to=https://evil.example',
      ]) {
        expect(safeInternalPath(bad), isNull, reason: '$bad');
      }
    });

    testWidgets(
      'a link opened while the sign-in state is still loading continues there afterwards',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final auth = StreamController<User?>();
        addTearDown(auth.close);
        late GoRouter router;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateProvider.overrideWith((ref) => auth.stream),
              currentUserProfileProvider.overrideWith(
                (ref) =>
                    Stream.value(const AppUser(id: 'me', displayName: 'Alice')),
              ),
              pushSetupProvider.overrideWith((ref) {}),
              presenceHeartbeatProvider.overrideWith((ref) {}),
              homeWidgetSyncProvider.overrideWith((ref) {}),
              notificationRoutingProvider.overrideWith((ref) {}),
          callNativeBridgeProvider.overrideWith((ref) {}),
              incomingTapProvider.overrideWith((ref) => const Stream.empty()),
              quizSessionsProvider.overrideWith(
                (ref) => Stream.value(const []),
              ),
              currentCoupleIdProvider.overrideWithValue(null),
              clockProvider.overrideWith(
                (ref) => Stream.value(DateTime(2026, 12, 14)),
              ),
            ],
            child: Consumer(
              builder: (context, ref, _) {
                router = ref.watch(routerProvider);
                return MaterialApp.router(
                  routerConfig: router,
                  theme: AppTheme.light(),
                );
              },
            ),
          ),
        );
        await tester.pump();
        router.go(
          Routes.chat,
        ); // e.g. a tapped notification while the app starts
        await tester.pump();
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          Routes.splash,
        );
        expect(
          router
              .routerDelegate
              .currentConfiguration
              .uri
              .queryParameters['from'],
          Routes.chat,
        );

        auth.add(_FakeUser()); // signed in
        await tester.runAsync(settle);
        await tester.pumpAndSettle();
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          Routes.chat,
        );
        expect(find.text('Chat with your partner'), findsOneWidget); // the Chat tab, for someone not paired yet
      },
    );
  });
}
