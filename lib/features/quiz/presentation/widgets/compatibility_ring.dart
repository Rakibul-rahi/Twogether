import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/quiz_theme.dart';

/// A ring that fills to the compatibility score while its number counts up (instant with reduced motion). The arc
/// runs from the result's colour into the heart: their two moods meeting the brand.
class CompatibilityRing extends StatelessWidget {
  const CompatibilityRing({
    super.key,
    required this.score,
    required this.color,
  });

  /// 0–100.
  final int score;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = QuizTheme.of(context);
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: 'Compatibility $score percent',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: QuizTheme.ringSize,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: reduce ? 1 : 0, end: 1),
          duration: reduce ? Duration.zero : QuizTheme.revealRingDuration,
          curve: QuizTheme.curve,
          builder: (context, t, _) => CustomPaint(
            painter: _RingPainter(
              progress: score / 100 * t,
              track: q.ringTrack,
              color: color,
              heart: theme.brightness == Brightness.dark
                  ? AppColors.heart
                  : AppColors.heartDeep,
            ),
            child: Center(
              child: Text(
                '${(score * t).round()}%',
                style: theme.textTheme.displayMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.track,
    required this.color,
    required this.heart,
  });

  final double progress;
  final Color track;
  final Color color;
  final Color heart;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(QuizTheme.ringStroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = QuizTheme.ringStroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, base..color = track);
    if (progress > 0) {
      final sweep = math.pi * 2 * progress;
      // The gradient spans the arc drawn so far; its far end turns toward the heart as the ring fills. Started a
      // cap's width early, so the round start cap doesn't wrap around to the far end's colour.
      final cap = QuizTheme.ringStroke / 2 / (rect.width / 2);
      // Opaque: a shader takes on the paint colour's opacity, and this paint still has the faint track colour.
      base
        ..color = const Color(0xFF000000)
        ..shader = SweepGradient(
          endAngle: sweep + 2 * cap,
          colors: [color, Color.lerp(color, heart, progress)!],
          transform: GradientRotation(-math.pi / 2 - cap),
        ).createShader(rect);
      canvas.drawArc(rect, -math.pi / 2, sweep, false, base);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.track != track ||
      old.color != color ||
      old.heart != heart;
}
