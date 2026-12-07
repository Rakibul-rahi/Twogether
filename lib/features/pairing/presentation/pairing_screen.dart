import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/async_value_view.dart';
import '../../auth/application/auth_providers.dart';
import '../application/pending_invite.dart';
import '../data/pairing_repository.dart';

class PairingScreen extends ConsumerStatefulWidget {
  const PairingScreen({super.key});

  @override
  ConsumerState<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends ConsumerState<PairingScreen> {
  final _code = TextEditingController();
  final _letterBody = TextEditingController();
  Invite? _invite;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final pending = ref.read(pendingInviteCodeProvider);
    if (pending != null) _code.text = pending;
  }

  @override
  void dispose() {
    _code.dispose();
    _letterBody.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } on FirebaseFunctionsException catch (e) {
      if (mounted) showSnack(context, e.message ?? 'Something went wrong');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createInvite() => _run(() async {
        final invite = await ref.read(pairingRepositoryProvider).createInvite(
              firstLetterTitle: 'Open when you join',
              firstLetterBody: _letterBody.text,
            );
        setState(() => _invite = invite);
      });

  // On success the user's coupleId changes and the router moves to Home automatically.
  Future<void> _join() => _run(() async {
        if (_code.text.trim().length < 6) throw FirebaseFunctionsException(code: 'invalid', message: 'Enter the 6-character code');
        await ref.read(pairingRepositoryProvider).acceptInvite(_code.text);
        ref.read(pendingInviteCodeProvider.notifier).set(null);
      });

  @override
  Widget build(BuildContext context) {
    ref.listen(pendingInviteCodeProvider, (_, code) {
      if (code != null) _code.text = code;
    });
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Connect with your partner'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Invite your partner', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  const Text('Leave them a sealed letter. It\'ll be waiting when they join.'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _letterBody,
                    minLines: 3,
                    maxLines: 6,
                    decoration: const InputDecoration(hintText: 'Write something sweet (optional)'),
                  ),
                  const SizedBox(height: 12),
                  if (_invite == null)
                    FilledButton.icon(
                      onPressed: _busy ? null : _createInvite,
                      icon: const Icon(Icons.mail_lock_outlined),
                      label: const Text('Create invite'),
                    )
                  else ...[
                    SelectableText(
                      _invite!.code,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.displaySmall?.copyWith(letterSpacing: 6),
                    ),
                    Text(
                      'Expires ${DateFormat.MMMd().add_jm().format(_invite!.expiresAt)}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _invite!.link));
                        showSnack(context, 'Invite link copied');
                      },
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy invite link'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Got a code?', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _code,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 6,
                    decoration: const InputDecoration(labelText: 'Partner\'s invite code'),
                  ),
                  FilledButton(onPressed: _busy ? null : _join, child: const Text('Join')),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
