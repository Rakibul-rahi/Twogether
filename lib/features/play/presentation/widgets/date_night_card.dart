import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/game_theme.dart';
import '../../../../core/widgets/premium_card.dart';
import '../../domain/game_session.dart';
import '../date_screen.dart';

/// Plan a Virtual Date Night: opens the theme picker.
class DateNightCard extends StatelessWidget {
  const DateNightCard({super.key, required this.partner, this.delay});

  final String partner;
  final Duration? delay;

  @override
  Widget build(BuildContext context) =>
      GameTheme(child: Builder(builder: _card));

  // Built inside the game theme, so the theme picker it opens has it too.
  Widget _card(BuildContext context) {
    final theme = Theme.of(context);
    return PremiumCard(
      delay: delay,
      onTap: () => showDateThemePicker(context),
      semanticLabel: 'Plan a Virtual Date Night with $partner',
      child: Row(
        children: [
          Icon(Icons.nightlife_rounded, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(GameKind.date.title, style: theme.textTheme.titleMedium),
                Text(
                  GameKind.date.blurb,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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
