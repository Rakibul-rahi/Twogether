import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/mood_palette.dart';
import '../theme/mood_theme.dart';
import 'pressable.dart';

/// The one surface of the app: rounded and flat, separated from the background by tone and a hairline in the
/// mood's colour (no shadow). Pass [onTap] to make it a button (it shrinks slightly under the finger), [hero] for
/// the larger radius, and [delay] to fade it in as a screen appears.
class PremiumCard extends StatelessWidget {
  const PremiumCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.hero = false,
    this.tint,
    this.cornerWash = false,
    this.delay,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final bool hero;

  /// A colour to wash the card with (e.g. a mood gradient start). Defaults to the plain surface.
  final Color? tint;

  /// Let [tint] come in as light from the top-right corner, fading into the surface, instead of tinting the
  /// whole card evenly. For cards that carry a person's mood; a selected state keeps the even tint.
  final bool cornerWash;

  /// When set, the card fades and rises in after this delay.
  final Duration? delay;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final dark = brightness == Brightness.dark;
    final border = MoodPalette.of(context).border;
    // Game surfaces are rounder throughout.
    final radius = BorderRadius.circular(
      hero || MoodTheme.of(context).game ? AppRadius.hero : AppRadius.card,
    );
    final surface = dark
        ? theme.colorScheme.surfaceContainerHigh
        : theme.colorScheme.surfaceContainerLowest;
    final fill = tint == null
        ? surface
        : Color.alphaBlend(
            tint!.withValues(alpha: dark ? 0.16 : 0.34),
            surface,
          );
    final wash = tint != null && cornerWash
        ? LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [fill, surface],
            stops: const [0, 0.75],
          )
        : null;

    Widget card = Pressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: DecoratedBox(
        // The hairline on top: a photo running to the card's edge must not hide it.
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: border.a == 0 ? null : Border.all(color: border),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: wash == null ? fill : null,
            gradient: wash,
            borderRadius: radius,
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );

    final d = delay;
    // Reduced motion: the card is simply there.
    if (d != null && !MediaQuery.disableAnimationsOf(context)) {
      card = card
          .animate(delay: d)
          .fadeIn(duration: AppMotion.calm, curve: AppMotion.curve)
          .slideY(
            begin: 0.02,
            end: 0,
            duration: AppMotion.calm,
            curve: AppMotion.curve,
          );
    }
    return card;
  }
}
