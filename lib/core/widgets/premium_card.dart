import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/mood_palette.dart';
import '../theme/mood_theme.dart';
import 'pressable.dart';

/// The one surface of the app: rounded, lifted by a large soft shadow, with a hairline in the mood's colour.
/// Pass [onTap] to make it a button (it shrinks slightly under the finger), [hero] for the
/// larger radius and mood-tinted glow, and [delay] to fade it in as a screen appears.
class PremiumCard extends StatelessWidget {
  const PremiumCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.hero = false,
    this.tint,
    this.delay,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final bool hero;

  /// A colour to wash the card with (e.g. a mood gradient start). Defaults to the plain surface.
  final Color? tint;

  /// When set, the card fades and rises in after this delay.
  final Duration? delay;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final dark = brightness == Brightness.dark;
    final mood = MoodTheme.of(context);
    final border = MoodPalette.of(context).border;
    final radius = BorderRadius.circular(hero ? AppRadius.hero : AppRadius.card);
    final surface = dark ? theme.colorScheme.surfaceContainerHigh : theme.colorScheme.surfaceContainerLowest;
    final fill = tint == null ? surface : Color.alphaBlend(tint!.withValues(alpha: dark ? 0.16 : 0.34), surface);

    Widget card = Pressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: radius,
          border: border.a == 0 ? null : Border.all(color: border),
          boxShadow: AppShadows.soft(brightness, tint: hero ? mood.light.accent : null),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );

    final d = delay;
    if (d != null) {
      card = card.animate(delay: d).fadeIn(duration: AppMotion.calm, curve: AppMotion.curve).slideY(
            begin: 0.04,
            end: 0,
            duration: AppMotion.calm,
            curve: AppMotion.curve,
          );
    }
    return card;
  }
}
