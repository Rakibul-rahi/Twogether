import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/contrast.dart';
import '../theme/mood_theme.dart';
import 'network_photo.dart';

/// A round avatar (photo or initial) sitting in a soft mood-coloured glow. The glow follows the
/// app's mood unless [glowColor] is given; [breathing] makes it pulse slowly.
class SoftAvatar extends StatelessWidget {
  const SoftAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 72,
    this.glowColor,
    this.showGlow = true,
    this.breathing = false,
  });

  final String name;
  final String? imageUrl;
  final double size;
  final Color? glowColor;
  final bool showGlow;
  final bool breathing;

  String get _initial => name.trim().isEmpty
      ? '?'
      : String.fromCharCode(name.trim().runes.first).toUpperCase();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = theme.brightness;
    final mood = MoodTheme.of(context);
    final glow = glowColor ?? mood.glow(b);
    final accent = mood.accentFor(b);

    // Opaque: the glow behind would otherwise shine through and swallow the initial.
    final fill = Color.alphaBlend(
      accent.withValues(alpha: b == Brightness.dark ? 0.24 : 0.16),
      theme.colorScheme.surfaceContainerHigh,
    );
    final ink = readableOn(
      [fill],
      theme.colorScheme.primary,
      toward: theme.colorScheme.onSurface,
    );

    final initial = Center(
      child: Text(
        _initial,
        style: theme.textTheme.titleLarge?.copyWith(
          fontSize: size * 0.4,
          color: ink,
        ),
      ),
    );
    final url = imageUrl;
    final face = ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: ColoredBox(
          color: fill,
          child: url == null || url.isEmpty
              ? initial
              : NetworkPhoto(
                  url: url,
                  // Two sizes only, so most screens share the same small cached copy.
                  square: size > 100 ? 640 : 320,
                  face: true,
                  placeholder: initial,
                ),
        ),
      ),
    );

    Widget avatar = AnimatedContainer(
      duration: AppMotion.mood,
      curve: Curves.easeInOut,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: showGlow
            ? [
                BoxShadow(
                  color: glow,
                  blurRadius: size * 0.55,
                  spreadRadius: size * 0.06,
                ),
              ]
            : null,
      ),
      child: face,
    );
    if (breathing && !MediaQuery.disableAnimationsOf(context)) {
      avatar = avatar
          .animate(onPlay: (c) => c.repeat(reverse: true))
          .scale(
            begin: const Offset(1, 1),
            end: const Offset(1.045, 1.045),
            duration: AppMotion.breathe,
            curve: Curves.easeInOut,
          );
    }
    return Semantics(
      image: true,
      label: name.trim().isEmpty ? 'Profile photo' : '$name\'s photo',
      child: ExcludeSemantics(child: avatar),
    );
  }
}
