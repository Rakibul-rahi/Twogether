import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/access_gate.dart';
import '../../../core/widgets/icon_tile.dart';
import '../../../core/widgets/premium_card.dart';
import '../../../core/widgets/screen_body.dart';
import '../../couple/application/couple_providers.dart';
import '../../doodle/application/doodle_providers.dart';
import '../../letters/application/letters_providers.dart';
import '../../letters/domain/letter.dart';
import '../../profile/application/profile_providers.dart';
import 'widgets/memory_cards.dart';

/// The Memories tab: the scrapbook of your story. Our Timeline, Photo Albums, Our Letters, Our Doodles.
class MemoriesScreen extends ConsumerWidget {
  const MemoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(accessProvider) != Access.paired) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Memories'),
          // A main tab: the big serif title of the design.
          titleTextStyle: Theme.of(context).textTheme.headlineMedium,
        ),
        body: const LockedFeature(
          icon: Icons.auto_stories_outlined,
          title: 'Your memories',
          description: 'Your story, photo albums, letters and doodles, all in one place.',
        ),
      );
    }
    final uid = ref.watch(currentUidProvider);
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final letters = ref.watch(lettersProvider).value ?? const <Letter>[];
    final waiting = letters
        .where((l) => l.recipientId == uid && l.status != LetterStatus.opened)
        .length;
    final hasDoodle = ref.watch(partnerDoodleProvider).value != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Memories'),
        // A main tab: the big serif title of the design.
        titleTextStyle: Theme.of(context).textTheme.headlineMedium,
      ),
      body: ScreenBody(
        children: [
          const TimelineCard(),
          const SizedBox(height: AppSpacing.md),
          const AlbumsCard(),
          const SizedBox(height: AppSpacing.md),
          PremiumCard(
            delay: const Duration(milliseconds: 40),
            onTap: () => context.push(Routes.letters),
            semanticLabel: waiting == 0
                ? 'Open When letters'
                : 'Open When letters, $waiting waiting for you',
            child: _Row(
              icon: Icons.mail_outline_rounded,
              eyebrow: 'Our Letters',
              title: 'Open When',
              text: waiting == 0
                  ? 'Letters that unlock on a date or when they are needed.'
                  : '$waiting waiting for you',
              highlight: waiting > 0,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PremiumCard(
            delay: const Duration(milliseconds: 120),
            onTap: () => context.push(Routes.doodles),
            semanticLabel: 'Our Doodles',
            child: _Row(
              icon: Icons.draw_outlined,
              eyebrow: 'Our Doodles',
              title: 'Little drawings',
              text: hasDoodle
                  ? 'See the latest from $partner, and draw one back.'
                  : 'Draw something for $partner. It shows on their home screen.',
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.text,
    this.highlight = false,
  });

  final IconData icon;
  final String eyebrow;
  final String title;
  final String text;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The icon in its tile and the chevron sit level with the eyebrow, as in the design.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconTile(icon),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.4),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(title, style: theme.textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                text,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: highlight
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        Icon(
          Icons.chevron_right_rounded,
          size: 20,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ],
    );
  }
}
