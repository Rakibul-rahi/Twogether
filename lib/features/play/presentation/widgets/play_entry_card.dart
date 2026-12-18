import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/access_gate.dart';
import '../../../../core/widgets/premium_card.dart';
import '../../application/game_providers.dart';

/// The way into Together Mode, shown on Home and on the Together tab.
class PlayEntryCard extends ConsumerWidget {
  const PlayEntryCard({super.key, this.delay});

  final Duration? delay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final waiting = ref.watch(gameHubProvider).yourTurn.length;
    return PremiumCard(
      delay: delay,
      onTap: () {
        if (ensurePaired(context, ref)) context.push(Routes.play);
      },
      semanticLabel: waiting == 0
          ? 'Play together'
          : 'Play together, $waiting waiting for you',
      child: Row(
        children: [
          Icon(Icons.sports_esports_rounded, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Play together', style: theme.textTheme.titleMedium),
                Text(
                  waiting == 0
                      ? 'Games for the two of you, answers revealed together.'
                      : '$waiting waiting for you',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: waiting == 0
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
