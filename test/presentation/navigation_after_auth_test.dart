import 'dart:async';

import 'package:couple/app/router.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/features/auth/application/auth_providers.dart';
import 'package:couple/features/auth/data/auth_repository.dart';
import 'package:couple/features/auth/presentation/sign_in_screen.dart';
import 'package:couple/features/letters/application/letters_providers.dart';
import 'package:couple/features/pairing/application/pending_invite.dart';
import 'package:couple/features/pairing/data/pairing_repository.dart';
import 'package:couple/features/pairing/presentation/pairing_screen.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth extends Fake implements AuthRepository {
  _FakeAuth({this.failWith});
  final Object? failWith;
  final calls = <String>[];

  @override
  Future<void> signIn({required String email, required String password}) async {
    calls.add('signIn');
    if (failWith != null) throw failWith!;
  }

  @override
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    calls.add('signUp');
    if (failWith != null) throw failWith!;
  }
}

class _FakePairing extends Fake implements PairingRepository {
  _FakePairing({required this.duringJoin});
  final void Function() duringJoin;

  @override
  Future<String?> acceptInvite(String rawCode) async {
    duringJoin(); // the profile stream reports the new couple while the join is still finishing
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return 'SEALED1';
  }
}

final _analytics = analyticsProvider.overrideWithValue(
  AppAnalytics((_, _) async {}),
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
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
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
        overrides: [authRepositoryProvider.overrideWithValue(auth), _analytics],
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
        overrides: [authRepositoryProvider.overrideWithValue(auth), _analytics],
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

    testWidgets(
      'the joiner goes Home once the join has finished, and the sealed-message hand-over survives',
      (tester) async {
        final profile = StreamController<AppUser?>();
        addTearDown(profile.close);
        profile.add(AppUser(id: 'me', displayName: 'Me'));
        await _pump(
          tester,
          overrides: [
            currentUserProfileProvider.overrideWith((ref) => profile.stream),
            pairingRepositoryProvider.overrideWithValue(
              _FakePairing(duringJoin: () => profile.add(paired)),
            ),
            _analytics,
          ],
          open: Routes.pair,
        );

        await tester.tap(find.text('Enter a code'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'ABC234');
        await tester.tap(find.widgetWithText(FilledButton, 'Connect'));
        await tester.pumpAndSettle();

        expect(find.text('HOME'), findsOneWidget);
        expect(find.byType(PairingScreen), findsNothing);
        final container = ProviderScope.containerOf(
          tester.element(find.text('HOME')),
        );
        expect(
          container.read(justJoinedLetterProvider),
          'SEALED1',
        ); // Home uses this to offer the sealed message
        expect(container.read(pendingInviteCodeProvider), isNull);
      },
    );
  });
}
