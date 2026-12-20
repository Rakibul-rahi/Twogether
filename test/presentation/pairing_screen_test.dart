import 'package:couple/features/auth/application/auth_providers.dart';
import 'package:couple/features/auth/data/auth_repository.dart';
import 'package:couple/features/pairing/presentation/pairing_screen.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Auth extends Fake implements AuthRepository {
  bool verified = false;
  Object? failWith;
  int sent = 0;

  @override
  Future<bool> refreshEmailVerified() async => failWith != null ? throw failWith! : verified;

  @override
  Future<void> sendVerificationEmail() async => sent++;
}

void main() {
  testWidgets('a live code can be copied, but no invite link is offered until we own a domain (D7)', (tester) async {
    final me = AppUser(
      id: 'me',
      displayName: 'Me',
      inviteCode: 'ABC234',
      inviteExpiresAt: DateTime.now().add(const Duration(hours: 24)),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserProfileProvider.overrideWith((ref) => Stream.value(me)),
          emailVerifiedProvider.overrideWith((ref) async => true),
        ],
        child: const MaterialApp(home: PairingScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ABC234'), findsOneWidget);
    expect(find.text('Copy code'), findsOneWidget);
    expect(find.text('Copy invite link'), findsNothing);
    expect(find.textContaining('couple.app'), findsNothing);
  });

  group('an unconfirmed email', () {
    Future<_Auth> pump(WidgetTester tester, {Object? failWith}) async {
      final auth = _Auth()..failWith = failWith;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(auth),
            authStateProvider.overrideWith((ref) => Stream.value(null)),
            currentUserProfileProvider.overrideWith((ref) => Stream.value(const AppUser(id: 'me', displayName: 'Me'))),
          ],
          child: const MaterialApp(home: PairingScreen()),
        ),
      );
      await tester.pumpAndSettle();
      return auth;
    }

    testWidgets('has to be confirmed before a code can be made or entered', (tester) async {
      final auth = await pump(tester);
      expect(find.text('Confirm your email first'), findsOneWidget);
      expect(find.text('Generate code'), findsNothing);
      expect(find.text('Enter a code'), findsNothing);

      await tester.tap(find.text('Send me a new link'));
      await tester.pumpAndSettle();
      expect(auth.sent, 1);

      await tester.tap(find.text("I've opened the link"));
      await tester.pump();
      await tester.pump();
      expect(find.text('Confirm your email first'), findsOneWidget);

      auth.verified = true;
      await tester.pumpAndSettle();
      await tester.tap(find.text("I've opened the link"));
      await tester.pumpAndSettle();
      expect(find.text('Generate code'), findsOneWidget);
    });

    testWidgets('is checked again when the app comes back from the mail app', (tester) async {
      final auth = await pump(tester);
      auth.verified = true;
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pumpAndSettle();
      expect(find.text('Generate code'), findsOneWidget);
    });

    testWidgets('that cannot be checked offers another try, without technical text', (tester) async {
      final auth = await pump(tester, failWith: StateError('secret text'));
      expect(find.textContaining('secret text'), findsNothing);
      auth
        ..failWith = null
        ..verified = true;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Generate code'), findsOneWidget);
    });
  });
}
