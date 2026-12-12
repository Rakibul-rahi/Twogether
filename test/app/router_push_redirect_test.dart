import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Reproduces the app's router shape: tabs are normal routes, sign-in / pairing are opened with `push`,
/// and a redirect rule sends a signed-in user away from /sign-in whenever the router refreshes.
void main() {
  testWidgets('a redirect on refresh does NOT move a screen that was opened with push', (tester) async {
    var signedIn = false;
    final refresh = ValueNotifier<int>(0);
    final router = GoRouter(
      initialLocation: '/home',
      refreshListenable: refresh,
      redirect: (context, state) => signedIn && state.matchedLocation == '/sign-in' ? '/home' : null,
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const Text('HOME')),
        GoRoute(path: '/sign-in', builder: (_, _) => const Text('SIGN IN')),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    expect(find.text('HOME'), findsOneWidget);

    router.push('/sign-in');
    await tester.pumpAndSettle();
    expect(find.text('SIGN IN'), findsOneWidget);

    // The user signs in: the auth stream fires and the router refreshes, exactly like routerProvider does.
    signedIn = true;
    refresh.value++;
    await tester.pumpAndSettle();

    // This documents the bug: the pushed screen stays.
    expect(find.text('SIGN IN'), findsOneWidget, reason: 'if this fails, go_router now redirects pushed routes and the explicit go() is optional');
    expect(find.text('HOME'), findsNothing);

    // The fix the screens use: navigate explicitly once the action succeeded.
    router.go('/home');
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
    expect(find.text('SIGN IN'), findsNothing);
  });
}
