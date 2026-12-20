import 'package:couple/features/calls/application/native_call_bridge.dart';
import 'package:couple/app/app_shell.dart';
import 'package:couple/app/notification_routing.dart';
import 'package:couple/app/router.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/notifications/push_service.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/features/chat/application/chat_providers.dart';
import 'package:couple/features/chat/domain/chat_message.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/home_widget/home_widget_sync.dart';
import 'package:couple/features/love/application/love_providers.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:couple/features/quiz/application/quiz_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'chat_fakes.dart';

void main() {
  late FakeChat chat;
  late GoRouter router;

  setUp(() => chat = FakeChat());

  Future<void> pumpShell(WidgetTester tester) async {
    tester.view.physicalSize = const Size(
      400,
      800,
    ); // a phone: the tabs are at the bottom
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget page(String name) =>
        Scaffold(body: Center(child: Text('PAGE $name')));
    router = GoRouter(
      initialLocation: Routes.home,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => AppShell(shell: shell),
          branches: [
            for (final (path, name) in [
              (Routes.home, 'home'),
              (Routes.moments, 'moments'),
              (Routes.chat, 'chat'),
              (Routes.memories, 'memories'),
              (Routes.together, 'together'),
            ])
              StatefulShellBranch(
                routes: [GoRoute(path: path, builder: (_, _) => page(name))],
              ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pushSetupProvider.overrideWith((ref) {}),
          presenceHeartbeatProvider.overrideWith((ref) {}),
          homeWidgetSyncProvider.overrideWith((ref) {}),
          notificationRoutingProvider.overrideWith((ref) {}),
          callNativeBridgeProvider.overrideWith((ref) {}),
          incomingTapProvider.overrideWith((ref) => const Stream.empty()),
          quizSessionsProvider.overrideWith((ref) => Stream.value(const [])),
          clockProvider.overrideWith(
            (ref) => Stream.value(DateTime(2026, 12, 14)),
          ),
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          partnerIdProvider.overrideWithValue('you'),
          partnerProfileProvider.overrideWith(
            (ref) => Stream.value(
              const AppUser(id: 'you', displayName: 'Sara Khan'),
            ),
          ),
          chatRepositoryProvider.overrideWithValue(chat),
          analyticsProvider.overrideWithValue(AppAnalytics((n, p) async {})),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.light(),
        ),
      ),
    );
    await tester.runAsync(() async {
      for (var i = 0; i < 6; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    });
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 6; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    });
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
  }

  Badge badge(WidgetTester tester) => tester.widget<Badge>(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.byType(Badge),
    ),
  );

  group('unread badge on the Chat tab', () {
    testWidgets('no badge when nothing is unread', (tester) async {
      await pumpShell(tester);
      expect(badge(tester).isLabelVisible, isFalse);
    });

    testWidgets(
      'shows how many of the partner\'s messages are unread, and says so to screen readers',
      (tester) async {
        chat.seed('a', 'you', 10);
        chat.seed('b', 'you', 20);
        chat.seed('c', 'me', 30); // mine: not counted
        chat.seed('d', 'you', 40);
        chat.seedMany(0);
        await pumpShell(tester);
        expect(badge(tester).isLabelVisible, isTrue);
        expect(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('3'),
          ),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(RegExp('Chat.*3 unread messages')),
          findsOneWidget,
        );
      },
    );

    testWidgets('"30+" when the whole page is unread', (tester) async {
      chat.seedMany(35);
      await pumpShell(tester);
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('30+'),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'it follows new messages live, and is hidden while the Chat tab is the one on screen',
      (tester) async {
        await pumpShell(tester);
        expect(badge(tester).isLabelVisible, isFalse);
        chat.arrive('a', 'you', DateTime.now());
        await settle(tester);
        expect(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Chat'),
          ),
        );
        await settle(tester);
        expect(find.text('PAGE chat'), findsOneWidget);
        expect(badge(tester).isLabelVisible, isFalse);
      },
    );
  });

  group('banner for a new message while the app is open', () {
    testWidgets(
      'shows who it is from and what it says, and tapping it opens Chat',
      (tester) async {
        await pumpShell(tester);
        chat.arrive(
          'a',
          'you',
          DateTime.now(),
          text: 'thinking of you right now',
        );
        await settle(tester);
        expect(find.text('Sara'), findsOneWidget);
        expect(find.text('thinking of you right now'), findsOneWidget);
        await tester.pump(
          const Duration(milliseconds: 600),
        ); // the banner slides in
        await tester.tap(find.text('thinking of you right now'));
        await settle(tester);
        expect(find.text('PAGE chat'), findsOneWidget);
        await tester.pump(
          const Duration(seconds: 6),
        ); // let the banner's own timers finish
      },
    );

    testWidgets('several at once say how many, with the newest one\'s text', (
      tester,
    ) async {
      await pumpShell(tester);
      final now = DateTime.now();
      chat.arriveTogether([
        ('a', 'you', now.subtract(const Duration(seconds: 2)), 'first one'),
        ('b', 'you', now, 'second one'),
      ]);
      await settle(tester);
      expect(find.text('Sara sent 2 messages'), findsOneWidget);
      expect(find.text('second one'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('a photo shows a plain line, not the picture', (tester) async {
      await pumpShell(tester);
      chat.arrive('p', 'you', DateTime.now(), kind: ChatMessageKind.photo);
      await settle(tester);
      expect(find.text('Sent you a photo'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets(
      'no banner for my own message, when Chat is on screen, when chat is muted, or on first load',
      (tester) async {
        chat.arrive(
          'old',
          'you',
          DateTime.now(),
          text: 'already there when the app opened',
        );
        await pumpShell(tester);
        expect(
          find.text('already there when the app opened'),
          findsNothing,
        ); // first load

        chat.arrive('mine', 'me', DateTime.now(), text: 'i wrote this');
        await settle(tester);
        expect(find.text('i wrote this'), findsNothing);

        chat.setServerState('me', const ChatState(muted: true));
        await settle(tester);
        chat.arrive('m1', 'you', DateTime.now(), text: 'while muted');
        await settle(tester);
        expect(find.text('while muted'), findsNothing);
        chat.setServerState('me', const ChatState());
        await settle(tester);

        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Chat'),
          ),
        );
        await settle(tester);
        chat.arrive('m2', 'you', DateTime.now(), text: 'while in chat');
        await settle(tester);
        expect(find.text('while in chat'), findsNothing);
      },
    );

    testWidgets('a banner leaves by itself', (tester) async {
      await pumpShell(tester);
      chat.arrive('a', 'you', DateTime.now(), text: 'hello there');
      await settle(tester);
      expect(find.text('hello there'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('hello there'), findsNothing);
    });
  });
}
