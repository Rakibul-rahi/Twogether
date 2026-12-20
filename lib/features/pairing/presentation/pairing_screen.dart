import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/router_hold.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/presentation/verify_email_card.dart';
import '../../profile/application/profile_providers.dart';
import '../application/pending_invite.dart';
import '../data/pairing_repository.dart';
import '../../../core/widgets/screen_body.dart';

enum _Mode { create, enter }

/// Connect with a partner: either make a code (with an optional sealed message) to send them,
/// or type in the code they sent you.
class PairingScreen extends ConsumerStatefulWidget {
  const PairingScreen({super.key});

  @override
  ConsumerState<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends ConsumerState<PairingScreen> {
  final _code = TextEditingController();
  final _message = TextEditingController();
  late _Mode _mode;
  Invite? _created;
  bool _createdHasLetter = false;
  bool _writingNew = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final pending = ref.read(pendingInviteCodeProvider);
    if (pending != null) _code.text = pending;
    _mode = pending != null ? _Mode.enter : _Mode.create;
  }

  @override
  void dispose() {
    _code.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task, {required String action}) async {
    setState(() => _busy = true);
    try {
      await task();
    } catch (e, st) {
      logHandledError(e, st);
      if (mounted) showSnack(context, friendlyError(e, action: action));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _generate() => _run(action: 'create your code', () async {
        final invite = await ref.read(pairingRepositoryProvider).createInvite(
              firstLetterTitle: 'Open when you join',
              firstLetterBody: _message.text,
            );
        ref.read(analyticsProvider).pairCodeCreated(hasMessage: _message.text.trim().isNotEmpty);
        setState(() {
          _createdHasLetter = _message.text.trim().isNotEmpty;
          _created = invite;
          _writingNew = false;
        });
        _message.clear();
      });

  // On success the partner's sealed message opens first, if they left one; from there it's on to Home.
  Future<void> _join() => _run(action: 'connect', () async {
        // Read before the await so nothing depends on this screen still being alive afterwards.
        final analytics = ref.read(analyticsProvider);
        final router = ref.read(routerHoldProvider.notifier);
        final pending = ref.read(pendingInviteCodeProvider.notifier);
        router.hold();
        try {
          final letterId = await ref.read(pairingRepositoryProvider).acceptInvite(_code.text);
          analytics.pairingCompleted(hadMessage: letterId != null);
          pending.set(null);
          router.release();
          // This screen is opened with `push`, which go_router's redirect does not move: leave explicitly.
          if (mounted) context.go(letterId == null ? Routes.home : Routes.joined(letterId));
        } catch (_) {
          router.release();
          // Connected, but the last step failed: nothing left to do on this screen.
          if (mounted && ref.read(currentCoupleIdProvider) != null) context.go(Routes.home);
          rethrow;
        }
      });

  /// The live code: the one just made, else the one saved on the profile from an earlier visit.
  Invite? _liveInvite() {
    final me = ref.watch(currentUserProfileProvider).value;
    final saved = me?.inviteCode != null && me?.inviteExpiresAt != null
        ? Invite(code: me!.inviteCode!, expiresAt: me.inviteExpiresAt!)
        : null;
    final invite = _created ?? saved;
    return invite != null && invite.isLive ? invite : null;
  }

  @override
  Widget build(BuildContext context) {
    // The partner used OUR code: we are paired now, so leave. (While we join with their code ourselves,
    // `_join` navigates once it has finished, so the sealed-message hand-over is not skipped.)
    ref.listen(currentCoupleIdProvider, (previous, next) {
      if (previous == null && next != null && !_busy) context.go(Routes.home);
    });
    ref.listen(pendingInviteCodeProvider, (_, code) {
      if (code != null) {
        _code.text = code;
        setState(() => _mode = _Mode.enter);
      }
    });

    final verified = ref.watch(emailVerifiedProvider);
    return Scaffold(
      appBar: AppBar(title: const FittedBox(fit: BoxFit.scaleDown, child: Text('Connect with your partner'))),
      body: AsyncValueView(
        value: verified,
        onRetry: () => ref.invalidate(emailVerifiedProvider),
        data: (verified) => verified ? _pairing(context) : const ScreenBody(
          padding: EdgeInsets.symmetric(vertical: 20),
          children: [VerifyEmailCard()],
        ),
      ),
    );
  }

  Widget _pairing(BuildContext context) => ScreenBody(
        padding: const EdgeInsets.symmetric(vertical: 20),
        children: [
          SegmentedButton<_Mode>(
            segments: const [
              ButtonSegment(value: _Mode.create, icon: Icon(Icons.vpn_key_outlined), label: Text('Create a code')),
              ButtonSegment(value: _Mode.enter, icon: Icon(Icons.keyboard_outlined), label: Text('Enter a code')),
            ],
            selected: {_mode},
            onSelectionChanged: (s) => setState(() => _mode = s.first),
          ),
          const SizedBox(height: 20),
          if (_mode == _Mode.create) _createCard(context) else _enterCard(context),
        ],
      );

  Widget _createCard(BuildContext context) {
    final theme = Theme.of(context);
    final invite = _writingNew ? null : _liveInvite();
    final hasLetter = _created != null
        ? _createdHasLetter
        : (ref.watch(currentUserProfileProvider).value?.inviteHasLetter ?? false);

    if (invite == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Invite your partner', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              const Text(
                'We\'ll make a private code for you to send them. Add a message if you like: '
                'it stays sealed and opens for them the moment they join with your code.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _message,
                minLines: 3,
                maxLines: 8,
                maxLength: 20000,
                buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                decoration: const InputDecoration(
                  labelText: 'Sealed message (optional)',
                  hintText: 'Write something for them to open when they join',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _busy ? null : _generate,
                icon: const Icon(Icons.mail_lock_outlined),
                label: Text(_busy ? 'Making your code…' : 'Generate code'),
              ),
              if (_writingNew)
                TextButton(onPressed: () => setState(() => _writingNew = false), child: const Text('Keep my current code')),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Your code', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text('Send this to your partner. They sign up, choose "Enter a code" and type it in.'),
            const SizedBox(height: 4),
            Text(
              'Connecting again with someone you unpaired from in the last 30 days? Same steps: '
              'your old moments, letters and answers come back when they enter this code.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            SelectableText(
              invite.code,
              textAlign: TextAlign.center,
              style: theme.textTheme.displaySmall?.copyWith(letterSpacing: 6, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Works once · expires ${DateFormat.MMMd().add_jm().format(invite.expiresAt)}',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(hasLetter ? Icons.mail_lock : Icons.mail_outline),
              title: Text(hasLetter ? 'Your sealed message is attached' : 'No message attached'),
              subtitle: Text(hasLetter
                  ? 'It opens for them as soon as they join.'
                  : 'Make a new code if you want to add one.'),
            ),
            FilledButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: invite.code));
                showSnack(context, 'Code copied');
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copy code'),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                        _created = null;
                        _writingNew = true;
                      }),
              child: const Text('Make a new code (cancels this one)'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _enterCard(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Got a code from your partner?', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text('Type it in to join their space. If they left you a sealed message, it opens right after.'),
            const SizedBox(height: 8),
            Text(
              'Were you connected with this person before? If you unpaired in the last 30 days, using their new code '
              'brings your old moments, letters and answers back.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _code,
              textAlign: TextAlign.center,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              maxLength: 6,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
              ],
              style: theme.textTheme.headlineSmall?.copyWith(letterSpacing: 6),
              decoration: const InputDecoration(labelText: 'Partner\'s code', hintText: 'ABC234'),
              onSubmitted: (_) => _busy ? null : _join(),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : _join,
              child: Text(_busy ? 'Connecting…' : 'Connect'),
            ),
          ],
        ),
      ),
    );
  }
}
