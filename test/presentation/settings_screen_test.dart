import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/couple/domain/couple.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:couple/features/settings/presentation/settings_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester, {required String? coupleId}) async {
  SharedPreferences.setMockInitialValues({});
  // Tall enough for the whole list: rows below the fold are not built.
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUidProvider.overrideWithValue('me'),
        currentCoupleIdProvider.overrideWithValue(coupleId),
        currentUserProfileProvider.overrideWith((ref) => Stream.value(AppUser(id: 'me', displayName: 'Me', coupleId: coupleId))),
        currentCoupleProvider.overrideWith((ref) => Stream.value(coupleId == null ? null : Couple(id: coupleId, members: ['me', 'you']))),
      ],
      child: const MaterialApp(home: SettingsScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('without a partner there is no Unpair and no anniversary, but the personal settings stay', (tester) async {
    await _pump(tester, coupleId: null);
    expect(find.text('Unpair'), findsNothing);
    expect(find.text('Together since'), findsNothing);
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('Sleep schedule'), findsOneWidget);
    expect(find.text('App lock'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
  });

  testWidgets('with a partner, Unpair and the anniversary are there, and Unpair explains how to get everything back', (tester) async {
    await _pump(tester, coupleId: 'c1');
    expect(find.text('Together since'), findsOneWidget);
    expect(find.text('Unpair'), findsOneWidget);
    expect(find.text('Reconnect within 30 days to get everything back'), findsOneWidget);

    await tester.ensureVisible(find.text('Unpair'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unpair'));
    await tester.pumpAndSettle();
    expect(find.textContaining('connect again with a new code within those 30 days, everything comes back'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
  });
}
