import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/friendly_error.dart';
import '../../../core/widgets/async_value_view.dart';
import '../application/auth_providers.dart';

/// Asks for the link in our email to be opened before pairing. Checks again by itself when the app comes back to
/// the front, which is what happens after opening the link. UX only: the rules and the Worker enforce it.
class VerifyEmailCard extends ConsumerStatefulWidget {
  const VerifyEmailCard({super.key});

  @override
  ConsumerState<VerifyEmailCard> createState() => _VerifyEmailCardState();
}

class _VerifyEmailCardState extends ConsumerState<VerifyEmailCard> {
  late final AppLifecycleListener _lifecycle;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(emailVerifiedProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<String?> Function() task, {
    required String action,
  }) async {
    setState(() => _busy = true);
    String? message;
    final ok = await guarded(
      context,
      () async => message = await task(),
      action: action,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok && message != null) showSnack(context, message!);
  }

  Future<void> _check() => _run(action: 'check your email address', () async {
    final verified = await ref.refresh(emailVerifiedProvider.future);
    return verified
        ? null
        : 'Not confirmed yet. Open the link in the email, then try again.';
  });

  Future<void> _send() => _run(action: 'send the email', () async {
    await ref.read(authRepositoryProvider).sendVerificationEmail();
    return 'Email sent. Check your spam folder too.';
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final email =
        ref.watch(authStateProvider).value?.email ?? 'your email address';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.mark_email_unread_outlined,
              size: 48,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              'Confirm your email first',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'This keeps your shared space safe. Open the link we email to $email, then come back here.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _check,
              child: const Text("I've opened the link"),
            ),
            TextButton(
              onPressed: _busy ? null : _send,
              child: const Text('Send me a new link'),
            ),
            const SizedBox(height: 4),
            Text(
              'Wrong address? Sign out in Profile & settings and create your account again.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
