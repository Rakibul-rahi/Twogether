import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/widgets/adaptive.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/screen_body.dart';
import '../../profile/application/profile_providers.dart';
import '../application/letters_providers.dart';
import '../domain/letter.dart';
import 'letters_screen.dart';

/// One letter, by id: where the letters list and a tapped letter notification lead. Shows the body when I may read
/// it; otherwise says why not (still sealed, waiting to be opened, gone) and offers the way on, never a spinner
/// for a read the rules refuse.
class LetterDetailScreen extends ConsumerWidget {
  const LetterDetailScreen({super.key, required this.letterId});

  final String letterId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final envelope = ref.watch(letterProvider(letterId));
    return Scaffold(
      appBar: AppBar(title: Text(envelope.value?.title ?? 'Letter')),
      body: AsyncValueView(
        value: envelope,
        onRetry: () => ref.invalidate(letterProvider(letterId)),
        data: (letter) {
          if (letter == null) {
            return const _Notice(
              icon: Icons.mail_outline,
              text: 'This letter isn\'t here any more.',
            );
          }
          if (letter.canRead(ref.watch(currentUidProvider))) {
            return _Body(letter: letter);
          }
          if (!letter.canOpen) {
            final when = letter.unlockAt == null
                ? 'its special day'
                : DateFormat.yMMMMd().format(letter.unlockAt!);
            return _Notice(
              icon: Icons.mail_lock,
              text: 'This one stays sealed until $when ✉️',
            );
          }
          return _Notice(
            icon: Icons.mark_email_unread_outlined,
            text: '${letter.hint()}. Your partner will know you opened it.',
            action: FilledButton.icon(
              onPressed: () => openLetter(context, ref, letter),
              icon: const Icon(Icons.drafts),
              label: const Text('Open letter'),
            ),
          );
        },
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.letter});

  final Letter letter;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncValueView(
    value: ref.watch(letterContentProvider(letter.id)),
    onRetry: () => ref.invalidate(letterContentProvider(letter.id)),
    data: (content) => content == null
        ? const _Notice(icon: Icons.mail_outline, text: 'This letter is empty.')
        : ScreenBody(
            padding: const EdgeInsets.symmetric(vertical: 24),
            children: [
              Text(
                content.body,
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(height: 1.6),
              ),
            ],
          ),
  );
}

/// Why the letter isn't shown, with a way on: [action] if there is something to do here, and always the list.
class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => CenteredBody(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 16),
        Text(text, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        ?action,
        TextButton(
          onPressed: () => context.go(Routes.letters),
          child: const Text('See all letters'),
        ),
      ],
    ),
  );
}
