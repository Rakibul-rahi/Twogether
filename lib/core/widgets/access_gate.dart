import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../features/profile/application/profile_providers.dart';

/// How far the visitor has come: browsing as a guest, signed in, or signed in and paired.
enum Access { guest, signedIn, paired }

final accessProvider = Provider<Access>((ref) {
  if (ref.watch(currentUidProvider) == null) return Access.guest;
  return ref.watch(currentCoupleIdProvider) == null ? Access.signedIn : Access.paired;
});

/// Call before any action that needs a shared space. Sends guests to sign-in and
/// unpaired users to pairing, and returns true only when the action can go ahead.
bool ensurePaired(BuildContext context, WidgetRef ref) {
  switch (ref.read(accessProvider)) {
    case Access.paired:
      return true;
    case Access.guest:
      context.push(Routes.signIn);
      return false;
    case Access.signedIn:
      context.push(Routes.pair);
      return false;
  }
}

/// Shown in place of a tab's content when the visitor can't use it yet: says what
/// the feature does and offers the next step (sign up / sign in, or connect a partner).
class LockedFeature extends ConsumerWidget {
  const LockedFeature({super.key, required this.icon, required this.title, required this.description});

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(title, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(description, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            const AccessActions(),
          ],
        ),
      ),
    );
  }
}

/// The next-step buttons for the current access level; nothing once paired.
class AccessActions extends ConsumerWidget {
  const AccessActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(accessProvider)) {
      Access.paired => const SizedBox.shrink(),
      Access.signedIn => FilledButton.icon(
          onPressed: () => context.push(Routes.pair),
          icon: const Icon(Icons.favorite),
          label: const Text('Connect with your partner'),
        ),
      Access.guest => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: () => context.push(Routes.signIn),
              child: const Text('Create an account'),
            ),
            TextButton(
              onPressed: () => context.push(Routes.signInExisting),
              child: const Text('I already have an account'),
            ),
          ],
        ),
    };
  }
}
