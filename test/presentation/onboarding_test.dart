import 'dart:async';

import 'package:couple/app/router.dart';
import 'package:couple/core/firebase/firebase_providers.dart';
import 'package:couple/core/notifications/push_service.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/features/auth/application/auth_providers.dart';
import 'package:couple/features/onboarding/application/onboarding_providers.dart';
import 'package:couple/features/onboarding/presentation/onboarding_screen.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/data/user_repository.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeUsers implements UserRepository {
  final saved = <Map<String, Object?>>[];
  @override
  Future<void> updateProfile(
    String uid, {
    String? displayName,
    int? sleepStart,
    int? sleepEnd,
  }) async => saved.add({
    'uid': uid,
    'name': displayName,
    'sleepStart': sleepStart,
    'sleepEnd': sleepEnd,
  });
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMessaging implements FirebaseMessaging {
  int permissionRequests = 0;
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #requestPermission) {
      permissionRequests++;
      throw StateError(
        'declined in test',
      ); // the screen must carry on regardless
    }
    return super.noSuchMethod(invocation);
  }
}

class _FakeUser extends Fake implements User {
  _FakeUser(this.uid);
  @override
  final String uid;
}

Future<void> settle() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  group('who gets onboarding', () {
    ProviderContainer make(String? uid) {
      final c = ProviderContainer(
        overrides: [currentUidProvider.overrideWithValue(uid)],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('nobody, until an account is created on this phone', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await make('me').read(onboardingProvider.future), isFalse);
      expect(await make(null).read(onboardingProvider.future), isFalse);
    });

    test(
      'the account created right after expectNewAccount, and only that one',
      () async {
        SharedPreferences.setMockInitialValues({});
        await expectNewAccount();
        expect(
          await make('new-user').read(onboardingProvider.future),
          isTrue,
        ); // binds to this account
        expect(
          await make('new-user').read(onboardingProvider.future),
          isTrue,
        ); // still pending after a restart
        expect(
          await make('someone-else').read(onboardingProvider.future),
          isFalse,
        ); // another account on the phone
      },
    );

    test(
      'complete() ends it for good; a failed sign-up leaves nothing behind',
      () async {
        SharedPreferences.setMockInitialValues({});
        final c = make('me');
        await expectNewAccount();
        c.invalidate(onboardingProvider);
        expect(await c.read(onboardingProvider.future), isTrue);
        await c.read(onboardingProvider.notifier).complete();
        expect(c.read(onboardingProvider).value, isFalse);
        expect(await make('me').read(onboardingProvider.future), isFalse);

        await expectNewAccount();
        await cancelExpectedAccount();
        expect(await make('me2').read(onboardingProvider.future), isFalse);
      },
    );
  });

  test('time zone offsets read naturally', () {
    expect(formatUtcOffset(const Duration(hours: 6)), 'UTC+6');
    expect(formatUtcOffset(const Duration(hours: 5, minutes: 30)), 'UTC+5:30');
    expect(
      formatUtcOffset(const Duration(hours: -3, minutes: -30)),
      'UTC-3:30',
    );
    expect(formatUtcOffset(Duration.zero), 'UTC+0');
  });

  group('the flow', () {
    late _FakeUsers users;
    late _FakeMessaging messaging;
    late GoRouter router;
    late ProviderContainer container;

    Future<void> pump(WidgetTester tester, {String? coupleId}) async {
      SharedPreferences.setMockInitialValues({
        'onboarding_pending': true,
        'onboarding_uid': 'me',
      });
      users = _FakeUsers();
      messaging = _FakeMessaging();
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      router = GoRouter(
        initialLocation: Routes.welcome,
        routes: [
          GoRoute(
            path: Routes.welcome,
            builder: (_, _) =>
                const OnboardingScreen(utcOffset: Duration(hours: 6)),
          ),
          GoRoute(
            path: Routes.home,
            builder: (_, _) => const Scaffold(body: Text('HOME PAGE')),
          ),
          GoRoute(
            path: Routes.pair,
            builder: (_, _) => const Scaffold(body: Text('PAIR PAGE')),
          ),
        ],
      );
      final overrides = <Override>[
        currentUidProvider.overrideWithValue('me'),
        currentCoupleIdProvider.overrideWithValue(coupleId),
        currentUserProfileProvider.overrideWith(
          (ref) => Stream.value(
            AppUser(id: 'me', displayName: 'Alice', coupleId: coupleId),
          ),
        ),
        userRepositoryProvider.overrideWithValue(users),
        messagingProvider.overrideWithValue(messaging),
      ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides,
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return MaterialApp.router(
                routerConfig: router,
                theme: AppTheme.light(),
              );
            },
          ),
        ),
      );
      await tester.runAsync(settle);
      await tester.pumpAndSettle();
    }

    Future<void> next(WidgetTester tester) async {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'three intro pages, then about you, then notifications, then pairing',
      (tester) async {
        await pump(tester);
        expect(find.text('Feel closer, every day'), findsOneWidget);
        await next(tester);
        expect(find.text('Small things that matter'), findsOneWidget);
        await next(tester);
        expect(find.text('Just the two of you'), findsOneWidget);
        await next(tester);

        expect(find.text('A little about you'), findsOneWidget);
        expect(
          find.text('Alice'),
          findsOneWidget,
        ); // name from sign-up is prefilled
        expect(find.text('Time zone: UTC+6'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'Alice Rahman');
        await tester.tap(find.text('Continue'));
        await tester.runAsync(settle);
        await tester.pumpAndSettle();
        expect(users.saved.single, {
          'uid': 'me',
          'name': 'Alice Rahman',
          'sleepStart': null,
          'sleepEnd': null,
        });

        expect(find.text('Know when they think of you'), findsOneWidget);
        await tester.tap(find.text('Turn on notifications'));
        await tester.runAsync(settle);
        await tester.pumpAndSettle();
        expect(messaging.permissionRequests, 1);
        expect(await pushPermissionAsked(), isTrue);
        expect(
          container.read(onboardingProvider).value,
          isFalse,
        ); // never shown again
        expect(find.text('PAIR PAGE'), findsOneWidget); // then pairing
      },
    );

    testWidgets(
      'Skip jumps past the intro; "Not now" never asks for the permission, and a paired person goes Home',
      (tester) async {
        await pump(tester, coupleId: 'c1');
        await tester.tap(find.text('Skip'));
        await tester.pumpAndSettle();
        expect(find.text('A little about you'), findsOneWidget);
        expect(find.text('Skip'), findsNothing);
        await tester.tap(find.text('Continue'));
        await tester.runAsync(settle);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Not now'));
        await tester.runAsync(settle);
        await tester.pumpAndSettle();
        expect(messaging.permissionRequests, 0);
        expect(
          await pushPermissionAsked(),
          isTrue,
        ); // so Home does not ask either
        expect(find.text('HOME PAGE'), findsOneWidget);
      },
    );

    testWidgets('a blank name keeps the one from sign-up', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.text('Continue'));
      await tester.runAsync(settle);
      await tester.pumpAndSettle();
      expect(users.saved.single['name'], isNull);
    });
  });

  testWidgets(
    'the router sends a new account to onboarding and nowhere else until it is done',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'onboarding_pending': true,
        'onboarding_uid': 'me',
      });
      late GoRouter router;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith(
              (ref) => Stream.value(_FakeUser('me')),
            ),
            currentUserProfileProvider.overrideWith(
              (ref) =>
                  Stream.value(const AppUser(id: 'me', displayName: 'Alice')),
            ),
            userRepositoryProvider.overrideWithValue(_FakeUsers()),
            messagingProvider.overrideWithValue(_FakeMessaging()),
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
      await tester.runAsync(settle);
      await tester.pumpAndSettle();
      expect(find.text('Feel closer, every day'), findsOneWidget);
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        Routes.welcome,
      );

      router.go(Routes.chat); // trying to get around it
      await tester.pumpAndSettle();
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        Routes.welcome,
      );
      router.go('/our-day'); // an old path too
      await tester.pumpAndSettle();
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        Routes.welcome,
      );
    },
  );
}
