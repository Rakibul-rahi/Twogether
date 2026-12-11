import 'package:couple/features/settings/presentation/app_lock_gate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app() => const ProviderScope(
      child: MaterialApp(home: AppLockGate(child: Text('private content'))),
    );

void main() {
  testWidgets('with app lock on, the app is covered while loading and shows Unlock after', (tester) async {
    SharedPreferences.setMockInitialValues({'app_lock_enabled': true});
    await tester.pumpWidget(_app());
    // First frame: the saved setting has not loaded yet, so the cover is already up.
    expect(find.byType(Scaffold), findsOneWidget);
    expect(find.text('Unlock'), findsNothing);

    await tester.pumpAndSettle();
    expect(find.text('Unlock'), findsOneWidget);
    // The app stays mounted underneath (navigation state survives), just hidden by the cover.
    expect(find.text('private content', skipOffstage: false), findsOneWidget);
  });

  testWidgets('with app lock on, going inactive covers the app without Unlock', (tester) async {
    SharedPreferences.setMockInitialValues({'app_lock_enabled': true});
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(find.text('Unlock'), findsNothing);
  });

  testWidgets('with app lock off, nothing covers the app', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.byType(Scaffold), findsNothing);
    expect(find.text('private content'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.byType(Scaffold), findsNothing);
  });
}
