import 'package:couple/app/router.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/errors/friendly_error.dart';
import 'package:couple/core/widgets/access_gate.dart';
import 'package:couple/features/auth/application/auth_providers.dart';
import 'package:couple/features/auth/data/auth_repository.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:couple/features/settings/application/account_deletion.dart';
import 'package:couple/features/settings/presentation/delete_account_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _Auth extends Fake implements AuthRepository {
  _Auth(this.log, {this.error});
  final List<String> log;
  final Object? error;

  @override
  Future<void> deleteAccount(String password) async {
    log.add('delete $password');
    if (error != null) throw error!;
  }
}

void main() {
  Future<List<String>> pump(
    WidgetTester tester, {
    required bool paired,
    Object? error,
  }) async {
    final log = <String>[];
    final events = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_Auth(log, error: error)),
          accessProvider.overrideWithValue(
            paired ? Access.paired : Access.signedIn,
          ),
          partnerProfileProvider.overrideWith(
            (ref) => Stream.value(
              paired ? const AppUser(id: 'p', displayName: 'Sara Khan') : null,
            ),
          ),
          analyticsProvider.overrideWithValue(
            AppAnalytics((name, _) async => events.add(name)),
          ),
          clearThisDeviceProvider.overrideWithValue(
            () async => log.add('cleared'),
          ),
        ],
        // Opened with push from another screen, as from Settings: a pushed screen must leave by itself.
        child: MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: Routes.settings,
            routes: [
              GoRoute(
                path: Routes.home,
                builder: (_, _) => const Scaffold(body: Text('HOME')),
              ),
              GoRoute(
                path: Routes.settings,
                builder: (context, _) => TextButton(
                  onPressed: () => context.push(Routes.deleteAccount),
                  child: const Text('open'),
                ),
              ),
              GoRoute(
                path: Routes.deleteAccount,
                builder: (_, _) => const DeleteAccountScreen(),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    addTearDown(() => log.addAll(events.map((e) => 'event $e')));
    return log;
  }

  Finder deleteButton() =>
      find.widgetWithText(FilledButton, 'Delete my account');

  testWidgets(
    'paired: says the shared space goes and the partner is told, and offers unpairing instead',
    (tester) async {
      await pump(tester, paired: true);
      expect(find.textContaining('shared space with Sara'), findsOneWidget);
      expect(find.textContaining('Sara gets a notification'), findsOneWidget);
      expect(find.textContaining('Unpair instead'), findsOneWidget);
    },
  );

  testWidgets('not paired: no partner wording', (tester) async {
    await pump(tester, paired: false);
    expect(find.textContaining('Sara'), findsNothing);
    expect(find.textContaining('Unpair instead'), findsNothing);
  });

  testWidgets(
    'needs the password, then a second yes, before anything is deleted',
    (tester) async {
      final log = await pump(tester, paired: true);
      expect(tester.widget<FilledButton>(deleteButton()).onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'secret');
      await tester.pump();
      await tester.tap(deleteButton());
      await tester.pumpAndSettle();
      expect(find.text("This can't be undone."), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(log, isEmpty);

      await tester.tap(deleteButton());
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(log, ['delete secret', 'cleared']);
      // Not left on a spinner: the screen leaves for Home by itself and says what happened.
      expect(find.byType(DeleteAccountScreen), findsNothing);
      expect(find.text('HOME'), findsOneWidget);
      expect(find.text('Your account was deleted.'), findsOneWidget);
    },
  );

  testWidgets(
    'a failure shows a readable reason under the field and keeps everything on this phone',
    (tester) async {
      final log = await pump(
        tester,
        paired: false,
        error: const FriendlyException("That password isn't right."),
      );
      await tester.enterText(find.byType(TextField), 'nope');
      await tester.pump();
      await tester.tap(deleteButton());
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(log, ['delete nope']);
      expect(find.text("That password isn't right."), findsOneWidget);
      expect(tester.widget<FilledButton>(deleteButton()).onPressed, isNotNull);
    },
  );
}
