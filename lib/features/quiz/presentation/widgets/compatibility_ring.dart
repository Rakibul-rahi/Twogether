import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/quiz_theme.dart';

/// A ring that fills to the compatibility score while its number counts up (instant with reduced motion).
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
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => CustomPaint(
            painter: _RingPainter(
              progress: score / 100 * t,
              track: q.ringTrack,
              color: color,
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
  });

  final double progress;
  final Color track;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(QuizTheme.ringStroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = QuizTheme.ringStroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, base..color = track);
    if (progress > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        base..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.track != track || old.color != color;
}
