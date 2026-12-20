import 'dart:async';

import 'package:couple/app/notification_routing.dart';
import 'package:couple/app/router.dart';
import 'package:couple/app/router_hold.dart';
import 'package:couple/app/splash_screen.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/backend/backend_client.dart';
import 'package:couple/core/firebase/firebase_providers.dart';
import 'package:couple/core/notifications/push_service.dart';
import 'package:couple/features/auth/application/auth_providers.dart';
import 'package:couple/features/auth/data/auth_repository.dart';
import 'package:couple/features/auth/presentation/sign_in_screen.dart';
import 'package:couple/features/calls/application/native_call_bridge.dart';
import 'package:couple/features/home_widget/home_widget_sync.dart';
import 'package:couple/features/letters/application/letters_providers.dart';
import 'package:couple/features/letters/data/letters_repository.dart';
import 'package:couple/features/letters/domain/letter.dart';
import 'package:couple/features/letters/presentation/invite_message_screen.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/pairing/application/pending_invite.dart';
import 'package:couple/features/pairing/data/pairing_repository.dart';
import 'package:couple/features/pairing/presentation/pairing_screen.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth extends Fake implements AuthRepository {
  _FakeAuth({this.failWith});

  /// Holds the request open, like a slow connection.
  Completer<void>? slow;
  final Object? failWith;
  final calls = <String>[];

  @override
  Future<void> signIn({required String email, required String password}) async {
    calls.add('signIn');
    await slow?.future;
    if (failWith != null) throw failWith!;
  }

  @override
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    calls.add('signUp');
    await slow?.future;
    if (failWith != null) throw failWith!;
  }
}

class _FakePairing extends Fake implements PairingRepository {
  _FakePairing({
    required this.duringJoin,
    this.letterId = 'SEALED1',
    this.fail,
  });
  final void Function() duringJoin;
  final String? letterId;
  final Object? fail;

  @override
  Future<String?> acceptInvite(String rawCode) async {
    duringJoin(); // the profile stream reports the new couple while the join is still finishing
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (fail != null) throw fail!;
    return letterId;
  }
}

/// Like the rules: the body can only be read once the letter is opened, and it can only be opened once.
class _FakeLetters extends Fake implements LettersRepository {
  var status = LetterStatus.sealed;
  var opened = 0;
  Object? failRead;

  Letter get _letter => Letter(
    id: 'SEALED1',
    authorId: 'you',
    recipientId: 'me',
    title: 'Open when you join',
    unlockType: UnlockType.mood,
    status: status,
    fromInvite: true,
  );

  @override
  Stream<List<Letter>> watchAll(String coupleId) => Stream.value([_letter]);
  @override
  Stream<Letter?> watchLetter(String coupleId, String id) =>
      Stream.value(_letter);
  @override
  Future<void> open(String coupleId, String id) async {
    if (status == LetterStatus.opened) throw StateError('already opened');
    opened++;
    status = LetterStatus.opened;
  }

  @override
  Future<LetterContent?> readContent(String coupleId, String id) async {
    if (status != LetterStatus.opened) throw StateError('permission-denied');
    if (failRead != null) throw failRead!;
    return LetterContent(id: id, authorId: 'you', body: 'Finally, you and me.');
  }
}

class _FakeUser extends Fake implements User {
  @override
  String get uid => 'me';
}

class _NoFirestore extends Fake implements FirebaseFirestore {}

class _NoAuth extends Fake implements FirebaseAuth {}

class _NoBackend extends Fake implements BackendClient {}

/// What the app's own shell and Home would otherwise reach for.
final _noServices = <Override>[
  emailVerifiedProvider.overrideWith((ref) async => true),
  firestoreProvider.overrideWithValue(_NoFirestore()),
  firebaseAuthProvider.overrideWithValue(_NoAuth()),
  backendProvider.overrideWithValue(_NoBackend()),
  pushSetupProvider.overrideWith((ref) {}),
  presenceHeartbeatProvider.overrideWith((ref) {}),
  homeWidgetSyncProvider.overrideWith((ref) {}),
  notificationRoutingProvider.overrideWith((ref) {}),
  callNativeBridgeProvider.overrideWith((ref) {}),
];

final _analytics = analyticsProvider.overrideWithValue(
  AppAnalytics((_, _) async {}),
);

final _profileReady = currentUserProfileProvider.overrideWith(
  (ref) => Stream.value(const AppUser(id: 'me', displayName: 'Alice')),
);

/// Home, with the screen under test opened with `push` exactly like the app does.
Future<GoRouter> _pump(
  WidgetTester tester, {
  required List<Override> overrides,
  required String open,
}) async {
  final router = GoRouter(
    initialLocation: Routes.home,
    routes: [
      GoRoute(
        path: Routes.home,
        builder: (_, _) => const Scaffold(body: Text('HOME')),
      ),
      GoRoute(
        path: Routes.signIn,
        builder: (_, state) => SignInScreen(
          startWithSignUp: state.uri.queryParameters['mode'] != 'login',
        ),
      ),
      GoRoute(path: Routes.pair, builder: (_, _) => const PairingScreen()),
      GoRoute(
        path: Routes.joined(':id'),
        builder: (_, s) =>
            InviteMessageScreen(letterId: s.pathParameters['id']!),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [emailVerifiedProvider.overrideWith((ref) async => true), ...overrides],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  router.push(open);
  await tester.pumpAndSettle();
  return router;
}

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({}),
  ); // sign-up notes "onboarding next" on the phone

  group('after signing in or up you land on Home', () {
    testWidgets('sign in', (tester) async {
      final auth = _FakeAuth();
      await _pump(
        tester,
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          _profileReady,
          _analytics,
        ],
        open: Routes.signInExisting,
      );
      expect(find.text('SIGN IN'), findsNothing);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'me@example.com');
      await tester.enterText(fields.at(1), 'secret-password');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      expect(auth.calls, ['signIn']);
      expect(find.text('HOME'), findsOneWidget);
      expect(find.byType(SignInScreen), findsNothing);
    });

    testWidgets('sign up', (tester) async {
      final auth = _FakeAuth();
      await _pump(
        tester,
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          _profileReady,
          _analytics,
        ],
        open: Routes.signIn,
      );
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Alice');
      await tester.enterText(fields.at(1), 'alice@example.com');
      await tester.enterText(fields.at(2), 'secret-password');
      await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
      await tester.pumpAndSettle();

      expect(auth.calls, ['signUp']);
      expect(find.text('HOME'), findsOneWidget);
      expect(find.byType(SignInScreen), findsNothing);
    });

    testWidgets(
      'a failed sign-in stays put and says why, without technical text',
      (tester) async {
        final auth = _FakeAuth(
          failWith: FirebaseAuthException(
            code: 'wrong-password',
            message: 'raw firebase text',
          ),
        );
        await _pump(
          tester,
          overrides: [
            authRepositoryProvider.overrideWithValue(auth),
            _analytics,
          ],
          open: Routes.signInExisting,
        );
        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), 'me@example.com');
        await tester.enterText(fields.at(1), 'wrong-password');
        await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
        await tester.pumpAndSettle();

        expect(find.byType(SignInScreen), findsOneWidget);
        expect(find.text('HOME'), findsNothing);
        expect(
          find.textContaining(
            "Couldn't sign in. Email or password is incorrect.",
          ),
          findsOneWidget,
        );
        expect(find.textContaining('raw firebase text'), findsNothing);
        // The form is back, with what was typed.
        expect(find.byType(SplashScreen), findsNothing);
        expect(find.text('me@example.com'), findsOneWidget);
      },
    );

    testWidgets(
      'creating an account shows a loading screen until the profile is there, never the form or an empty Home',
      (tester) async {
        final auth = _FakeAuth()..slow = Completer<void>();
        final profile = StreamController<AppUser?>();
        addTearDown(profile.close);
        profile.add(null);
        await _pump(
          tester,
          overrides: [
            authRepositoryProvider.overrideWithValue(auth),
            currentUserProfileProvider.overrideWith((ref) => profile.stream),
            _analytics,
          ],
          open: Routes.signIn,
        );
        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), 'Alice');
        await tester.enterText(fields.at(1), 'alice@example.com');
        await tester.enterText(fields.at(2), 'secret-password');
        await tester.tap(find.widgetWithText(FilledButton, 'Create account'));

        void loading() {
          expect(find.text('Creating your account…'), findsOneWidget);
          expect(find.byType(CircularProgressIndicator), findsOneWidget);
          expect(find.byType(TextFormField), findsNothing);
          expect(find.text('HOME'), findsNothing);
        }

        await tester.pump(const Duration(milliseconds: 300));
        loading();
        auth.slow!.complete(); // the account exists, the profile isn't here yet
        await tester.pump(const Duration(seconds: 2));
        loading();
        profile.add(const AppUser(id: 'me', displayName: 'Alice'));
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          expect(
            find.byType(TextFormField),
            findsNothing,
          ); // no flash of the form on the way out
        }
        await tester.pumpAndSettle();
        expect(find.text('HOME'), findsOneWidget);
      },
    );

    for (final signUp in [true, false]) {
      testWidgets(
        "with the app's own router the loading screen stays until the ${signUp ? 'welcome pages' : 'real Home'}",
        (tester) async {
          final signedIn = StreamController<User?>.broadcast();
          final profile = StreamController<AppUser?>.broadcast();
          addTearDown(signedIn.close);
          addTearDown(profile.close);
          final auth = _FakeAuth()..slow = Completer<void>();
          late GoRouter router;
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                authRepositoryProvider.overrideWithValue(auth),
                authStateProvider.overrideWith((ref) async* {
                  yield null;
                  yield* signedIn.stream;
                }),
                currentUserProfileProvider.overrideWith((ref) {
                  if (ref.watch(currentUidProvider) == null) {
                    return Stream.value(null);
                  }
                  return profile.stream;
                }),
                ..._noServices,
                _analytics,
              ],
              child: Consumer(
                builder: (context, ref, _) {
                  router = ref.watch(routerProvider);
                  return MaterialApp.router(routerConfig: router);
                },
              ),
            ),
          );
          Future<void> frames(int n, [void Function()? check]) async {
            for (var i = 0; i < n; i++) {
              await tester.pump(const Duration(milliseconds: 100));
              check?.call();
            }
          }

          await frames(5);
          router.push(signUp ? Routes.signIn : Routes.signInExisting);
          await frames(8);
          final fields = find.byType(TextFormField);
          await tester.enterText(fields.at(0), signUp ? 'Alice' : 'a@b.com');
          await tester.enterText(fields.at(1), signUp ? 'a@b.com' : 'secret-1');
          if (signUp) await tester.enterText(fields.at(2), 'secret-password');
          await tester.tap(
            find.widgetWithText(
              FilledButton,
              signUp ? 'Create account' : 'Sign in',
            ),
          );
          final text = signUp ? 'Creating your account…' : 'Signing you in…';
          void loading() => expect(find.text(text), findsOneWidget);

          await frames(3, loading);
          signedIn.add(
            _FakeUser(),
          ); // Firebase reports the user before the rest is done
          await frames(10, loading);
          auth.slow!.complete();
          await frames(10, loading);
          profile.add(const AppUser(id: 'me', displayName: 'Alice'));
          await frames(
            15,
            () => expect(find.byType(TextFormField), findsNothing),
          );
          expect(
            router.routerDelegate.currentConfiguration.uri.path,
            signUp ? Routes.welcome : Routes.home,
          );
          expect(find.text(text), findsNothing);
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(minutes: 1));
        },
      );
    }

    testWidgets(
      'a profile that never loads does not trap you on the loading screen',
      (tester) async {
        await _pump(
          tester,
          overrides: [
            authRepositoryProvider.overrideWithValue(_FakeAuth()),
            currentUserProfileProvider.overrideWith(
              (ref) => Stream.value(null),
            ),
            _analytics,
          ],
          open: Routes.signInExisting,
        );
        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), 'me@example.com');
        await tester.enterText(fields.at(1), 'secret-password');
        await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
        await tester.pump(const Duration(seconds: 2));
        expect(find.text('Signing you in…'), findsOneWidget);
        await tester.pump(const Duration(seconds: 9));
        await tester.pumpAndSettle();
        expect(find.text('HOME'), findsOneWidget);
      },
    );
  });

  group('pairing', () {
    final paired = AppUser(id: 'me', displayName: 'Me', coupleId: 'c1');

    testWidgets(
      'the person who made the code is taken Home when their partner uses it',
      (tester) async {
        final profile = StreamController<AppUser?>();
        addTearDown(profile.close);
        profile.add(AppUser(id: 'me', displayName: 'Me')); // not paired yet
        await _pump(
          tester,
          overrides: [
            currentUserProfileProvider.overrideWith((ref) => profile.stream),
            _analytics,
          ],
          open: Routes.pair,
        );
        expect(find.byType(PairingScreen), findsOneWidget);

        profile.add(paired); // the partner joined: our coupleId appears
        await tester.pumpAndSettle();
        expect(find.text('HOME'), findsOneWidget);
        expect(find.byType(PairingScreen), findsNothing);
      },
    );

    Future<void> enterCode(WidgetTester tester) async {
      await tester.tap(find.text('Enter a code'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'ABC234');
      await tester.tap(find.widgetWithText(FilledButton, 'Connect'));
    }

    Future<_FakeLetters> join(
      WidgetTester tester, {
      String? letterId = 'SEALED1',
      Object? fail,
      Object? failRead,
    }) async {
      final letters = _FakeLetters()..failRead = failRead;
      final profile = StreamController<AppUser?>();
      addTearDown(profile.close);
      profile.add(AppUser(id: 'me', displayName: 'Me'));
      await _pump(
        tester,
        overrides: [
          currentUserProfileProvider.overrideWith((ref) => profile.stream),
          partnerProfileProvider.overrideWith(
            (ref) =>
                Stream.value(const AppUser(id: 'you', displayName: 'Sara')),
          ),
          lettersRepositoryProvider.overrideWithValue(letters),
          pairingRepositoryProvider.overrideWithValue(
            _FakePairing(
              duringJoin: () => profile.add(paired),
              letterId: letterId,
              fail: fail,
            ),
          ),
          _analytics,
        ],
        open: Routes.pair,
      );
      await enterCode(tester);
      await tester.pumpAndSettle();
      return letters;
    }

    testWidgets(
      "the joiner sees their partner's message first, then goes Home",
      (tester) async {
        final letters = await join(tester);
        expect(find.byType(PairingScreen), findsNothing);
        expect(find.text('HOME'), findsNothing);
        expect(find.text('A message from Sara'), findsOneWidget);
        expect(find.text('Finally, you and me.'), findsOneWidget);
        expect(letters.opened, 1);

        await tester.tap(find.text('Continue to Home'));
        await tester.pumpAndSettle();
        expect(find.text('HOME'), findsOneWidget);
        expect(find.byType(InviteMessageScreen), findsNothing);
        final container = ProviderScope.containerOf(
          tester.element(find.text('HOME')),
        );
        expect(container.read(pendingInviteCodeProvider), isNull);
        expect(container.read(routerHoldProvider), isFalse);
      },
    );

    testWidgets('without a message the joiner goes straight Home', (
      tester,
    ) async {
      final letters = await join(tester, letterId: null);
      expect(find.text('HOME'), findsOneWidget);
      expect(letters.opened, 0);
    });

    testWidgets(
      'a message that fails to load can be tried again, and is opened only once',
      (tester) async {
        final letters = await join(tester, failRead: StateError('secret text'));
        expect(find.textContaining('secret text'), findsNothing);
        expect(find.text('Continue to Home'), findsOneWidget); // never stuck
        letters.failRead = null;
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(find.text('Finally, you and me.'), findsOneWidget);
        expect(letters.opened, 1);
      },
    );

    testWidgets(
      'connected, but handing over the message failed: Home, with a kind message',
      (tester) async {
        await join(tester, fail: StateError('secret text'));
        expect(find.text('HOME'), findsOneWidget);
        expect(find.byType(PairingScreen), findsNothing);
        expect(find.textContaining('secret text'), findsNothing);
      },
    );

    testWidgets(
      "with the app's own router (as after onboarding) the message still comes before Home",
      (tester) async {
        final letters = _FakeLetters();
        final profile = StreamController<AppUser?>();
        addTearDown(profile.close);
        profile.add(AppUser(id: 'me', displayName: 'Me'));
        late GoRouter router;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateProvider.overrideWith(
                (ref) => Stream.value(_FakeUser()),
              ),
              currentUserProfileProvider.overrideWith((ref) => profile.stream),
              lettersRepositoryProvider.overrideWithValue(letters),
              pairingRepositoryProvider.overrideWithValue(
                _FakePairing(duringJoin: () => profile.add(paired)),
              ),
              ..._noServices,
              _analytics,
            ],
            child: Consumer(
              builder: (context, ref, _) {
                router = ref.watch(routerProvider);
                return MaterialApp.router(routerConfig: router);
              },
            ),
          ),
        );
        Future<void> frames(int n) async {
          for (var i = 0; i < n; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }

        String path() => router.routerDelegate.currentConfiguration.uri.path;
        await frames(5);
        router.go(
          Routes.pair,
        ); // not pushed: the router's redirects apply to it
        await tester.pumpAndSettle();
        expect(path(), Routes.pair);

        final seen = <String>[];
        router.routerDelegate.addListener(() => seen.add(path()));
        await enterCode(tester);
        await frames(15);
        expect(seen, isNot(contains(Routes.home)));
        expect(path(), Routes.joined('SEALED1'));
        expect(find.text('Finally, you and me.'), findsOneWidget);

        await tester.tap(find.text('Continue to Home'));
        await frames(10);
        expect(path(), Routes.home);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(minutes: 1));
      },
    );
  });
}
