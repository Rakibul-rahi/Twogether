import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/quiz_theme.dart';

/// A thin mood-coloured line showing how far through the quiz you are ("Question 3 of 8" for screen readers).
class QuizProgressBar extends StatelessWidget {
  const QuizProgressBar({
    super.key,
    required this.current,
    required this.total,
  });

  /// 1-based number of the question being answered.
  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final q = QuizTheme.of(context);
    final fraction = total <= 0 ? 0.0 : (current / total).clamp(0.0, 1.0);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : QuizTheme.pageDuration;
    return Semantics(
      label: 'Question $current of $total',
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(QuizTheme.progressHeight),
        child: SizedBox(
          height: QuizTheme.progressHeight,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: q.progressTrack),
              LayoutBuilder(
                builder: (context, box) => Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AnimatedContainer(
                    duration: duration,
                    curve: QuizTheme.curve,
                    width: box.maxWidth * fraction,
                    decoration: BoxDecoration(gradient: q.progressGradient),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
