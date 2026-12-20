import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/features/auth/application/auth_providers.dart';
import 'package:couple/features/auth/data/auth_repository.dart';
import 'package:couple/features/auth/presentation/sign_in_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Auth extends Fake implements AuthRepository {
  final calls = <String>[];

  @override
  Future<void> signIn({required String email, required String password}) async {
    calls.add('signIn');
    throw StateError('stop here');
  }

  @override
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async => calls.add('signUp');

  @override
  Future<void> sendPasswordReset(String email) async => calls.add('reset');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<_Auth> pump(WidgetTester tester, {required bool signUp}) async {
    final auth = _Auth();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          analyticsProvider.overrideWithValue(AppAnalytics((_, _) async {})),
        ],
        child: MaterialApp(home: SignInScreen(startWithSignUp: signUp)),
      ),
    );
    return auth;
  }

  testWidgets('a weak password does not create an account', (tester) async {
    final auth = await pump(tester, signUp: true);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Alice');
    await tester.enterText(fields.at(1), 'alice@example.com');
    await tester.enterText(fields.at(2), 'Password123!');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(auth.calls, isEmpty);
    expect(find.textContaining('Too easy to guess'), findsOneWidget);
  });

  testWidgets('a short password says so, and stops complaining once it is long enough', (tester) async {
    final auth = await pump(tester, signUp: true);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Alice');
    await tester.enterText(fields.at(1), 'alice@example.com');
    await tester.enterText(fields.at(2), 'blue1234');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(auth.calls, isEmpty);
    expect(find.text('Too short: 8 of at least 10 characters'), findsOneWidget);

    await tester.enterText(fields.at(2), 'blue1234mountain');
    await tester.pumpAndSettle();
    expect(find.textContaining('Too short'), findsNothing);
  });

  testWidgets("the keyboard's done key sends the form", (tester) async {
    final auth = await pump(tester, signUp: false);
    await tester.enterText(find.byType(TextFormField).at(0), 'me@example.com');
    await tester.showKeyboard(find.byType(TextFormField).at(1));
    await tester.enterText(find.byType(TextFormField).at(1), 'abc123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(auth.calls, ['signIn']);
  });

  testWidgets('signing in waits for the keyboard to close, and sends once', (tester) async {
    final auth = await pump(tester, signUp: false);
    await tester.enterText(find.byType(TextFormField).at(0), 'me@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'abc123');
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    await tester.pump();
    final button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Sign in'));
    button.onPressed!();
    button.onPressed!();
    await tester.pump(const Duration(milliseconds: 100));
    expect(auth.calls, isEmpty);

    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(auth.calls, ['signIn']);
  });

  testWidgets('an older account with a short password can still sign in', (
    tester,
  ) async {
    final auth = await pump(tester, signUp: false);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'me@example.com');
    await tester.enterText(fields.at(1), 'abc123');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(auth.calls, ['signIn']);
  });

  testWidgets('the password is hidden until asked for', (tester) async {
    await pump(tester, signUp: false);
    EditableText password() =>
        tester.widget<EditableText>(find.byType(EditableText).at(1));
    expect(password().obscureText, isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(password().obscureText, isFalse);
    expect(password().enableSuggestions, isFalse);
  });

  testWidgets('a reset never says whether the account exists', (tester) async {
    final auth = await pump(tester, signUp: false);
    await tester.enterText(find.byType(TextFormField).at(0), 'me@example.com');
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(auth.calls, ['reset']);
    expect(find.textContaining('If that email has an account'), findsOneWidget);
  });
}
