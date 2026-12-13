import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/quiz_theme.dart';

/// A small pill saying where a quiz stands ("Your turn", "Waiting for Sara", "Expired").
class QuizStatusChip extends StatelessWidget {
  const QuizStatusChip({
    super.key,
    required this.label,
    required this.icon,
    this.highlight = false,
  });

  final String label;
  final IconData icon;

  /// Tints it with the mood accent (something needs you) instead of the quiet default.
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = QuizTheme.of(context);
    final color = highlight ? q.accent : theme.colorScheme.onSurfaceVariant;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: highlight ? q.optionSelectedFill : q.pairFill,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs + 2,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: AppSpacing.xxs),
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: highlight ? theme.colorScheme.onSurface : color,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
