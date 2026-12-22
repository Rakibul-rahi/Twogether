import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/mood_theme.dart';
import 'pressable.dart';

/// The primary action: a rounded rectangle filled with the current mood's accent gradient and a soft glow of it.
/// [tonal] gives the quiet version (a surface with a hairline, no glow) for secondary actions. Light haptic on press.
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
    final dark = b == Brightness.dark;
    final fg = tonal ? theme.colorScheme.onSurface : m.onAccent(b);
    final iconColor = tonal ? m.ink(b) : fg;

    final content = Row(
      mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        else if (icon != null)
          Icon(icon, size: 20, color: iconColor),
        if (loading || icon != null) const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelLarge?.copyWith(color: fg),
          ),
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
          padding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            gradient: tonal ? null : m.accentGradient(b),
            // Tonal: a quiet surface of its own, so it reads on every mood background.
            color: tonal
                ? (dark
                      ? theme.colorScheme.surfaceContainerHigh
                      : Colors.white.withValues(alpha: 0.78))
                : null,
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: tonal
                ? Border.all(
                    color: dark ? AppColors.darkLine : AppColors.lightLine,
                  )
                : null,
            boxShadow: !enabled || tonal
                ? null
                : [
                    BoxShadow(
                      color: m.accentFor(b).withValues(alpha: 0.28),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
          ),
          child: content,
        ),
      ),
    );
  }
}
