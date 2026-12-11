import 'package:couple/features/pairing/presentation/pairing_screen.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
        overrides: [currentUserProfileProvider.overrideWith((ref) => Stream.value(me))],
        child: const MaterialApp(home: PairingScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('ABC234'), findsOneWidget);
    expect(find.text('Copy code'), findsOneWidget);
    expect(find.text('Copy invite link'), findsNothing);
    expect(find.textContaining('couple.app'), findsNothing);
  });
}
