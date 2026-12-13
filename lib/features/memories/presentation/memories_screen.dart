import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/access_gate.dart';
import '../../../core/widgets/premium_card.dart';
import '../../../core/widgets/screen_body.dart';
import '../../couple/application/couple_providers.dart';
import '../../doodle/application/doodle_providers.dart';
import '../../letters/application/letters_providers.dart';
import '../../letters/domain/letter.dart';
import '../../profile/application/profile_providers.dart';

/// The Memories tab: keepsakes between the two of you. Today: Open When letters and doodles.
class MemoriesScreen extends ConsumerWidget {
  const MemoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(accessProvider) != Access.paired) {
      return Scaffold(
        appBar: AppBar(title: const Text('Memories')),
        body: const LockedFeature(
          icon: Icons.auto_stories_outlined,
          title: 'Your memories',
          description: 'Open When letters and doodles you keep for each other, all in one place.',
        ),
      );
    }
    final theme = Theme.of(context);
    final uid = ref.watch(currentUidProvider);
    final partner = ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final letters = ref.watch(lettersProvider).value ?? const <Letter>[];
    final waiting = letters.where((l) => l.recipientId == uid && l.status != LetterStatus.opened).length;
    final hasDoodle = ref.watch(partnerDoodleProvider).value != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Memories')),
      body: ScreenBody(
        children: [
          PremiumCard(
            delay: const Duration(milliseconds: 40),
            onTap: () => context.push(Routes.letters),
            semanticLabel: waiting == 0 ? 'Open When letters' : 'Open When letters, $waiting waiting for you',
            child: _Row(
              icon: Icons.mail_outline_rounded,
              eyebrow: 'Letters',
              title: 'Open When',
              text: waiting == 0 ? 'Letters that unlock on a date or when they are needed.' : '$waiting waiting for you',
              highlight: waiting > 0,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PremiumCard(
            delay: const Duration(milliseconds: 120),
            onTap: () => context.push(Routes.doodles),
            semanticLabel: 'Doodles',
            child: _Row(
              icon: Icons.draw_outlined,
              eyebrow: 'Doodles',
              title: 'Little drawings',
              text: hasDoodle ? 'See the latest from $partner, and draw one back.' : 'Draw something for $partner. It shows on their home screen.',
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'More is coming here: your story by month, and "on this day".',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.eyebrow, required this.title, required this.text, this.highlight = false});

  final IconData icon;
  final String eyebrow;
  final String title;
  final String text;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 32, color: theme.colorScheme.primary),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(eyebrow.toUpperCase(), style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.4)),
              const SizedBox(height: AppSpacing.xxs),
              Text(title, style: theme.textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.xxs),
              Text(text, style: theme.textTheme.bodyMedium?.copyWith(color: highlight ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
        Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
      ],
    );
  }
}
