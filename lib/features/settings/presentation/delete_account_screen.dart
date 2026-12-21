import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/access_gate.dart';
import '../../../core/widgets/screen_body.dart';
import '../../auth/application/auth_providers.dart';
import '../../couple/application/couple_providers.dart';
import '../application/account_deletion.dart';

/// Deletes the account for good, after saying what goes and asking for the password again.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _password.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text("This can't be undone."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;

    // Read now: once the account is gone this screen closes.
    final auth = ref.read(authRepositoryProvider);
    final router = GoRouter.of(context);
    final analytics = ref.read(analyticsProvider);
    final clearThisDevice = ref.read(clearThisDeviceProvider);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await auth.deleteAccount(_password.text);
    } catch (e, st) {
      logHandledError(e, st, 'delete your account');
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyError(e, action: 'delete your account');
        });
      }
      return;
    }
    analytics.accountDeleted();
    // Leave by ourselves: the router's sign-out redirect doesn't remove a pushed screen, so this one would stay
    // up with its spinner. `go` replaces the whole stack.
    router.go(Routes.home);
    messenger.showSnackBar(
      const SnackBar(content: Text('Your account was deleted.')),
    );
    unawaited(clearThisDevice());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final paired = ref.watch(accessProvider) == Access.paired;
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final canDelete = !_busy && _password.text.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Delete account')),
      body: ScreenBody(
        children: [
          const SizedBox(height: AppSpacing.md),
          Text('This deletes for good:', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          const _Point('Your profile, name and profile photos'),
          if (paired) ...[
            _Point(
              'Your shared space with $partner: moments, chat, letters, albums, answers and games. '
              'It closes for both of you right away and is deleted within minutes.',
            ),
            _Point(
              '$partner gets a notification that your account was deleted.',
            ),
          ] else
            const _Point(
              'Any shared space you left in the last 30 days, so it can no longer be restored',
            ),
          const _Point('Your invite codes and the notes sealed in them'),
          const SizedBox(height: AppSpacing.md),
          if (paired) ...[
            Text(
              'Only want to stop sharing with $partner? Unpair instead: you can reconnect within 30 days.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          TextField(
            controller: _password,
            obscureText: true,
            enabled: !_busy,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(
              labelText: 'Your password',
              helperText: 'To make sure it is you',
              errorText: _error,
              errorMaxLines: 3,
            ),
            onSubmitted: (_) => canDelete ? _delete() : null,
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: theme.colorScheme.onError,
            ),
            onPressed: canDelete ? _delete : null,
            child: _busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Delete my account'),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.remove_circle_outline, size: 18),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
