import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/premium_card.dart';
import '../../domain/game_info.dart';
import '../../domain/game_session.dart';

IconData gameIcon(GameKind kind) => switch (kind) {
  GameKind.wyr => Icons.compare_arrows_rounded,
  GameKind.likely => Icons.how_to_vote_rounded,
  GameKind.sentence => Icons.edit_note_rounded,
  GameKind.trivia => Icons.psychology_alt_rounded,
  GameKind.draw => Icons.brush_rounded,
  GameKind.date => Icons.nightlife_rounded,
  GameKind.unknown => Icons.sports_esports_rounded,
};

/// One game: icon, name, a line about it, how long it takes, and how it is played.
class GameCard extends StatelessWidget {
  const GameCard({
    super.key,
    required this.info,
    required this.partner,
    required this.onPlay,
    this.busy = false,
    this.delay,
  });

  final GameInfo info;
  final String partner;

  /// Null while another game is being started.
  final VoidCallback? onPlay;
  final bool busy;
  final Duration? delay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final chips = [
      info.live ? 'Play together live' : 'Play anytime',
      if (info.callFriendly) 'Great on a call',
    ];
    return PremiumCard(
      delay: delay,
      onTap: onPlay,
      semanticLabel:
          '${info.kind.title}. ${info.description} About ${info.minutes} minutes. ${chips.join('. ')}. Play with $partner',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(gameIcon(info.kind), size: 30, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The minutes go under a title that needs the whole line.
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.xs,
                  children: [
                    Text(info.kind.title, style: theme.textTheme.titleMedium),
                    Text(
                      '~${info.minutes} min',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  info.description,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: 4,
                  children: [
                    for (final c in chips)
                      _Chip(c, live: c == 'Play together live'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          if (busy)
            const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Icon(
              Icons.play_circle_fill_rounded,
              color: theme.colorScheme.primary,
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, {required this.live});

  final String text;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = live
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: color.withValues(alpha: 0.10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          text,
          style: theme.textTheme.labelSmall?.copyWith(color: color),
        ),
      ),
    );
  }
}
