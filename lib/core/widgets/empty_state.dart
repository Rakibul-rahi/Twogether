import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'adaptive.dart';
import 'gradient_button.dart';

/// A calm, centred "nothing here yet" with one clear next step.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.text, this.actionLabel, this.onAction, this.bottomSpace = 0});

  final IconData icon;
  final String title;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Kept free below, for a button floating over the screen.
  final double bottomSpace;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CenteredBody(
      padding: const EdgeInsets.all(AppSpacing.xl) + EdgeInsets.only(bottom: bottomSpace),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(shape: BoxShape.circle, color: theme.colorScheme.primary.withValues(alpha: 0.12)),
              child: Icon(icon, size: 38, color: theme.colorScheme.primary),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(title, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xs),
            Text(text, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant), textAlign: TextAlign.center),
            if (actionLabel != null) ...[
              const SizedBox(height: AppSpacing.lg),
              GradientButton(label: actionLabel!, onPressed: onAction, expanded: false),
            ],
          ],
        ),
    );
  }
}
