import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/mood_theme.dart';

/// The full-screen mood backdrop: a soft gradient plus an ambient glow in the top corner.
///
/// With no [mood] it follows the app theme, which already animates over 800 ms when the partner's
/// mood changes (so one instance in the app shell tints every screen). Pass a [mood] to drive it
/// yourself, e.g. a splash screen or the Set Mood preview; changes then animate over 800 ms.
class AnimatedGradientBackground extends StatelessWidget {
  const AnimatedGradientBackground({super.key, required this.child, this.mood, this.glow = true});

  final Widget child;
  final MoodTheme? mood;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final explicit = mood;
    if (explicit == null) return _paint(brightness, MoodTheme.of(context));
    return _AnimatedMood(mood: explicit, builder: (context, m) => _paint(brightness, m));
  }

  Widget _paint(Brightness brightness, MoodTheme m) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: m.backgroundGradient(brightness)),
      child: LayoutBuilder(builder: (context, box) {
        final size = box.maxWidth.isFinite ? box.maxWidth * 1.15 : 480.0;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (glow && m.mood != null)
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
                      gradient: RadialGradient(colors: [m.glow(brightness).withValues(alpha: 0.5), m.glow(brightness).withValues(alpha: 0)]),
                    ),
                  ),
                ),
              ),
            ColoredBox(color: m.veil(brightness)),
            child,
          ],
        );
      }),
    );
  }
}

class _MoodTween extends Tween<MoodTheme> {
  _MoodTween({super.begin});

  @override
  MoodTheme lerp(double t) => begin!.lerp(end!, t);
}

class _AnimatedMood extends ImplicitlyAnimatedWidget {
  const _AnimatedMood({required this.mood, required this.builder}) : super(duration: AppMotion.mood, curve: Curves.easeInOut);

  final MoodTheme mood;
  final Widget Function(BuildContext, MoodTheme) builder;

  @override
  AnimatedWidgetBaseState<_AnimatedMood> createState() => _AnimatedMoodState();
}

class _AnimatedMoodState extends AnimatedWidgetBaseState<_AnimatedMood> {
  _MoodTween? _tween;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _tween = visitor(_tween, widget.mood, (v) => _MoodTween(begin: v as MoodTheme)) as _MoodTween?;
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _tween!.evaluate(animation));
}
