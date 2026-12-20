import 'package:couple/features/calls/application/native_call_bridge.dart';
import 'package:couple/app/app_shell.dart';
import 'package:couple/app/notification_routing.dart';
import 'package:couple/app/router.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/notifications/push_service.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/core/widgets/access_gate.dart';
import 'package:couple/features/album/application/album_providers.dart';
import 'package:couple/features/chat/presentation/chat_screen.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/doodle/application/doodle_providers.dart';
import 'package:couple/features/doodle/domain/doodle.dart';
import 'package:couple/features/home_widget/home_widget_sync.dart';
import 'package:couple/features/letters/application/letters_providers.dart';
import 'package:couple/features/letters/domain/letter.dart';
import 'package:couple/features/memories/presentation/memories_screen.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:couple/features/timeline/application/timeline_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('old paths still work', () {
    test('each renamed tab or screen has a redirect to where it lives now', () {
      expect(legacyRoute('/our-day'), Routes.moments);
      expect(legacyRoute('/letters'), Routes.letters);
      expect(legacyRoute('/doodles'), Routes.doodles);
      expect(legacyRoute('/letters/abc123'), '/memories/letters/abc123');
      expect(Routes.letter('abc123'), '/memories/letters/abc123');
    });
    test('current paths and the compose screen are left alone', () {
      for (final p in [
        '/home',
        '/moments',
        '/chat',
        '/memories',
        '/memories/letters',
        '/memories/letters/x',
        '/together',
        '/letters/new',
        '/doodle',
        '/quizzes',
        '/albums/a1',
      ]) {
        expect(legacyRoute(p), isNull, reason: p);
      }
    });
  });

  group('five-tab shell', () {
    late List<String> screens;

    Future<void> pumpShell(WidgetTester tester) async {
      tester.view.physicalSize = const Size(
        400,
        800,
      ); // a phone: the tabs are at the bottom
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      screens = [];
      Widget page(String name) =>
          Scaffold(body: Center(child: Text('PAGE $name')));
      final router = GoRouter(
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
            currentUidProvider.overrideWithValue(null),
            currentCoupleIdProvider.overrideWithValue(null),
            clockProvider.overrideWith(
              (ref) => Stream.value(DateTime(2026, 12, 14)),
            ),
            analyticsProvider.overrideWithValue(
              AppAnalytics(
                (n, p) async => screens.add('${p?['firebase_screen']}'),
              ),
            ),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            theme: AppTheme.light(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'Home, Moments, Chat, Memories, Together, in that order, each opening its own page',
      (tester) async {
        await pumpShell(tester);
        final labels = tester
            .widgetList<NavigationDestination>(
              find.byType(NavigationDestination),
            )
            .map((d) => d.label)
            .toList();
        expect(labels, ['Home', 'Moments', 'Chat', 'Memories', 'Together']);
        expect(find.text('PAGE home'), findsOneWidget);
        for (final name in ['Moments', 'Chat', 'Memories', 'Together']) {
          await tester.tap(
            find.descendant(
              of: find.byType(NavigationBar),
              matching: find.text(name),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.text('PAGE ${name.toLowerCase()}'),
            findsOneWidget,
            reason: name,
          );
        }
        expect(screens, [
          'moments',
          'chat',
          'memories',
          'together',
        ]); // analytics uses fixed names, never user content
      },
    );

    testWidgets('a page makes room for the keyboard once, not twice', (
      tester,
    ) async {
      await pumpShell(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      final page = find.ancestor(
        of: find.text('PAGE home'),
        matching: find.byType(Center),
      );
      expect(tester.getRect(page.first).bottom, 500);
    });

    testWidgets(
      'on a tablet, or a phone on its side, the tabs are at the side, and turning the phone keeps the page',
      (tester) async {
        await pumpShell(tester);
        await tester.tap(find.text('Memories'));
        await tester.pumpAndSettle();
        final page = tester.element(find.text('PAGE memories'));
        for (final size in const [Size(800, 400), Size(800, 1280)]) {
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          expect(find.byType(NavigationBar), findsNothing);
          expect(find.byType(NavigationRail), findsOneWidget);
          expect(tester.element(find.text('PAGE memories')), same(page));
        }
        await tester.tap(find.text('Together'));
        await tester.pumpAndSettle();
        expect(find.text('PAGE together'), findsOneWidget);
      },
    );
  });

  group('Chat tab', () {
    testWidgets(
      'is the real chat now: someone who is not paired is told what it is for',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [accessProvider.overrideWith((ref) => Access.signedIn)],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const ChatScreen(),
            ),
          ),
        );
        expect(find.text('Chat with your partner'), findsOneWidget);
        expect(find.text('Chat is coming soon'), findsNothing);
      },
    );
  });

  group('Memories tab', () {
    Letter letter(
      String id, {
      required String to,
      LetterStatus status = LetterStatus.sealed,
    }) => Letter(
      id: id,
      authorId: to == 'me' ? 'you' : 'me',
      recipientId: to,
      title: 'T$id',
      unlockType: UnlockType.mood,
      status: status,
    );

    Future<List<String>> pumpMemories(
      WidgetTester tester, {
      required bool paired,
      List<Letter> letters = const [],
      bool partnerDoodle = false,
    }) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final opened = <String>[];
      final router = GoRouter(
        initialLocation: Routes.memories,
        routes: [
          GoRoute(
            path: Routes.memories,
            builder: (_, _) => const MemoriesScreen(),
          ),
          GoRoute(
            path: Routes.letters,
            builder: (_, _) {
              opened.add('letters');
              return const Scaffold(body: Text('LETTERS PAGE'));
            },
          ),
          GoRoute(
            path: Routes.doodles,
            builder: (_, _) {
              opened.add('doodles');
              return const Scaffold(body: Text('DOODLES PAGE'));
            },
          ),
        ],
      );
      final overrides = <Override>[
        accessProvider.overrideWith(
          (ref) => paired ? Access.paired : Access.guest,
        ),
        currentUidProvider.overrideWithValue('me'),
        partnerProfileProvider.overrideWith(
          (ref) =>
              Stream.value(const AppUser(id: 'you', displayName: 'Sara Khan')),
        ),
        lettersProvider.overrideWith((ref) => Stream.value(letters)),
        // the scrapbook previews above the letters and doodles
        albumsProvider.overrideWith((ref) => Stream.value(const [])),
        milestonesProvider.overrideWith((ref) => Stream.value(const [])),
        currentCoupleProvider.overrideWith((ref) => Stream.value(null)),
        partnerDoodleProvider.overrideWith(
          (ref) => Stream.value(
            partnerDoodle
                ? const Doodle(
                    id: 'you',
                    authorId: 'you',
                    mediaUrl: 'https://x/y',
                  )
                : null,
          ),
        ),
      ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides,
          child: MaterialApp.router(
            routerConfig: router,
            theme: AppTheme.light(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));
      return opened;
    }

    testWidgets('a guest sees what Memories is for, not the cards', (
      tester,
    ) async {
      await pumpMemories(tester, paired: false);
      expect(find.text('Your memories'), findsOneWidget);
      expect(find.text('Open When'), findsNothing);
    });

    testWidgets(
      'paired: letters and doodles cards, counting letters waiting for you',
      (tester) async {
        await pumpMemories(
          tester,
          paired: true,
          letters: [
            letter('a', to: 'me'),
            letter('b', to: 'me', status: LetterStatus.opened),
            letter('c', to: 'you'),
          ],
        );
        expect(find.text('Open When'), findsOneWidget);
        expect(find.text('1 waiting for you'), findsOneWidget);
        expect(
          find.text('Draw something for Sara. It shows on their home screen.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'nothing waiting, and a doodle from the partner changes the doodles line',
      (tester) async {
        await pumpMemories(tester, paired: true, partnerDoodle: true);
        expect(find.textContaining('waiting for you'), findsNothing);
        expect(
          find.text('See the latest from Sara, and draw one back.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('each card opens its screen', (tester) async {
      final opened = await pumpMemories(tester, paired: true);
      await tester.tap(find.text('Open When'));
      await tester.pumpAndSettle();
      expect(find.text('LETTERS PAGE'), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Little drawings'));
      await tester.pumpAndSettle();
      expect(find.text('DOODLES PAGE'), findsOneWidget);
      expect(opened, ['letters', 'doodles']);
    });
  });
}
