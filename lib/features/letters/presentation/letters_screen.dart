import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/widgets/access_gate.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../profile/application/profile_providers.dart';
import '../application/letters_providers.dart';
import '../domain/letter.dart';
import '../../../core/widgets/screen_body.dart';
import '../../../core/widgets/adaptive.dart';

class LettersScreen extends ConsumerWidget {
  const LettersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUidProvider);
    if (ref.watch(accessProvider) != Access.paired) {
      return Scaffold(
        appBar: AppBar(title: const Text('Our Letters')),
        body: const LockedFeature(
          icon: Icons.mail_outline,
          title: '"Open when..." letters',
          description:
              'Write letters for your partner to open on a special date, or whenever they miss you, '
              'need a smile or can\'t sleep. They stay sealed until then.',
        ),
      );
    }
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Our Letters'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'For you'),
              Tab(text: 'From you'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => context.push(Routes.writeLetter),
          icon: const Icon(Icons.edit),
          label: const Text('Write'),
        ),
        body: AsyncValueView(
          value: ref.watch(lettersProvider),
          onRetry: () => ref.invalidate(lettersProvider),
          data: (letters) => TabBarView(
            children: [
              _LetterList(
                letters: letters.where((l) => l.recipientId == uid).toList(),
                incoming: true,
              ),
              _LetterList(
                letters: letters.where((l) => l.authorId == uid).toList(),
                incoming: false,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LetterList extends ConsumerWidget {
  const _LetterList({required this.letters, required this.incoming});

  final List<Letter> letters;
  final bool incoming;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (letters.isEmpty) {
      return CenteredBody(
        child: Text(
          incoming ? 'No letters yet' : 'Write your first "Open when…" letter',
          textAlign: TextAlign.center,
        ),
      );
    }
    return ScreenBody(
      padding: const EdgeInsets.only(top: 16, bottom: 96),
      children: [for (final l in letters) _tile(context, ref, l)],
    );
  }

  Widget _tile(BuildContext context, WidgetRef ref, Letter l) {
    final sealed = l.status != LetterStatus.opened;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(sealed ? Icons.mail_lock : Icons.drafts, size: 32),
        title: Text(l.title),
        subtitle: Text(
          incoming
              ? l.hint()
              : l.status == LetterStatus.opened
              ? 'Opened ${l.openedAt == null ? '' : DateFormat.MMMd().format(l.openedAt!)}'
              : l.unlockAt != null
              ? 'Unlocks ${DateFormat.MMMd().format(l.unlockAt!)}'
              : 'Sealed',
        ),
        onTap: () => incoming
            ? openIncomingLetter(context, ref, l)
            : context.push(Routes.letter(l.id)),
      ),
    );
  }
}

/// Opens a letter addressed to me: explains why if it's still locked, otherwise asks,
/// marks it opened and shows it.
Future<void> openIncomingLetter(
  BuildContext context,
  WidgetRef ref,
  Letter l,
) async {
  if (!l.canOpen) {
    final when = l.unlockAt == null
        ? 'its special day'
        : DateFormat.yMMMMd().format(l.unlockAt!);
    showSnack(context, 'This one stays sealed until $when ✉️');
    return;
  }
  if (l.status != LetterStatus.opened) {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l.title),
        content: const Text(
          'Open this letter now? Your partner will know you opened it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not yet'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Open'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    if (!await openLetter(context, ref, l)) return;
  }
  if (context.mounted) context.push(Routes.letter(l.id));
}

/// Marks a letter addressed to me as opened (the partner is told) and counts it. False if it failed (already
/// reported to the person).
Future<bool> openLetter(BuildContext context, WidgetRef ref, Letter l) async {
  final coupleId = ref.read(currentCoupleIdProvider);
  if (coupleId == null) return false;
  final opened = await guarded(
    context,
    () => ref.read(lettersRepositoryProvider).open(coupleId, l.id),
    action: 'open this letter',
  );
  if (opened) ref.read(analyticsProvider).letterOpened();
  return opened;
}
