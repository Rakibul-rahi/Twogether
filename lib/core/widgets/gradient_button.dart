import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/mood_theme.dart';
import 'pressable.dart';

/// The primary action: a pill filled with the current mood's accent gradient. [tonal] gives the
/// quiet version (tinted, no gradient) for secondary actions. Light haptic on press.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.tonal = false,
    this.expanded = true,
    this.mood,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Shows a spinner and ignores presses.
  final bool loading;
  final bool tonal;

  /// Fill the available width (default) or hug the content.
  final bool expanded;

  /// Override the look (otherwise the app's current mood).
  final MoodTheme? mood;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = theme.brightness;
    final m = mood ?? MoodTheme.of(context);
    final enabled = onPressed != null && !loading;
    final fg = tonal ? m.accentFor(b) : m.onAccent(b);

    final content = Row(
      mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
        else if (icon != null)
          Icon(icon, size: 20, color: fg),
        if (loading || icon != null) const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelLarge?.copyWith(color: fg)),
        ),
      ],
    );

    return AnimatedOpacity(
      opacity: onPressed == null ? 0.5 : 1,
      duration: AppMotion.calm,
      child: Pressable(
        onTap: enabled
            ? () {
                HapticFeedback.lightImpact();
                onPressed!();
              }
            : null,
        semanticLabel: label,
        child: AnimatedContainer(
          duration: AppMotion.calm,
          curve: AppMotion.curve,
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            gradient: tonal ? null : m.accentGradient(b),
            color: tonal ? m.accentFor(b).withValues(alpha: b == Brightness.dark ? 0.2 : 0.12) : null,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            boxShadow: tonal || !enabled
                ? null
                : [BoxShadow(color: m.accentFor(b).withValues(alpha: b == Brightness.dark ? 0.25 : 0.32), blurRadius: 24, offset: const Offset(0, 10))],
          ),
          child: content,
        ),
      ),
    );
  }
}
