import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/mood_palette.dart';
import '../theme/mood_theme.dart';

/// The full-screen mood backdrop: a soft gradient plus an ambient glow in the top corner.
///
/// With no [mood] it follows the app theme, which already animates when the partner's mood or light/dark
/// changes (so one instance in the app shell tints every screen). Pass a [mood] to drive it yourself, e.g. a
/// preview; changes then animate over [AppMotion.mood].
class AnimatedGradientBackground extends StatelessWidget {
  const AnimatedGradientBackground({super.key, required this.child, this.mood, this.glow = true});

  final Widget child;
  final MoodTheme? mood;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final explicit = mood;
    if (explicit == null) return _paint(MoodPalette.of(context));
    return _AnimatedPalette(palette: explicit.palette(Theme.of(context).brightness), builder: (_, p) => _paint(p));
  }

  Widget _paint(MoodPalette p) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: p.backgroundGradient),
      child: LayoutBuilder(builder: (context, box) {
        final size = box.maxWidth.isFinite ? box.maxWidth * 1.15 : 480.0;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (glow && p.halo.a > 0)
              Positioned(
                top: -size * 0.45,
                right: -size * 0.3,
                width: size,
                height: size,
                child: IgnorePointer(
                  child: DecoratedBox(
                    key: const ValueKey('ambient-glow'),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [p.halo, p.halo.withValues(alpha: 0)]),
                    ),
                  ),
                ),
              ),
            // Keyed: the glow comes and goes in front of it in this list, and the app below must keep its state.
            KeyedSubtree(key: const ValueKey('content'), child: child),
          ],
        );
      }),
    );
  }
}

class _PaletteTween extends Tween<MoodPalette> {
  _PaletteTween({super.begin});

  @override
  MoodPalette lerp(double t) => begin!.lerp(end!, t);
}

class _AnimatedPalette extends ImplicitlyAnimatedWidget {
  const _AnimatedPalette({required this.palette, required this.builder}) : super(duration: AppMotion.mood, curve: Curves.easeInOut);

  final MoodPalette palette;
  final Widget Function(BuildContext, MoodPalette) builder;

  @override
  AnimatedWidgetBaseState<_AnimatedPalette> createState() => _AnimatedPaletteState();
}

class _AnimatedPaletteState extends AnimatedWidgetBaseState<_AnimatedPalette> {
  _PaletteTween? _tween;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _tween = visitor(_tween, widget.palette, (v) => _PaletteTween(begin: v as MoodPalette)) as _PaletteTween?;
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _tween!.evaluate(animation));
}
