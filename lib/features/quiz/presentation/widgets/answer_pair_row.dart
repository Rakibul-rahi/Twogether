import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/quiz_theme.dart';
import '../../domain/quiz_scoring.dart';
import '../../../../core/widgets/adaptive.dart';

/// One question with "You said X, they said Y" side by side, and a quiet mark when you picked the same.
class AnswerPairRow extends StatelessWidget {
  const AnswerPairRow({
    super.key,
    required this.pair,
    required this.partnerName,
    required this.index,
  });

  final QuizPair pair;
  final String partnerName;

  /// Position in the list: staggers the entrance.
  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = QuizTheme.of(context);
    final matched = pair.matched;
    final stacked = isBigText(context);
    final question = Text(
      pair.question.text,
      style: theme.textTheme.titleSmall,
    );
    // A word as well as the icon and colour: colour is never the only signal.
    final markColor = matched == true ? q.matchColor : q.differColor;
    final mark = matched == null
        ? null
        : Semantics(
            label: matched
                ? 'You picked the same'
                : 'You picked different answers',
            excludeSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  matched ? QuizTheme.matchIcon : QuizTheme.differIcon,
                  size: 18,
                  color: markColor,
                ),
                const SizedBox(width: AppSpacing.xxs),
                Text(
                  matched ? 'Matched' : 'Different',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: markColor,
                  ),
                ),
              ],
            ),
          );
    final row = DecoratedBox(
      decoration: BoxDecoration(
        color: q.pairFill,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Big text: the mark goes under the question, which needs the whole line.
            if (stacked) ...[
              question,
              if (mark != null) ...[
                const SizedBox(height: AppSpacing.xxs),
                mark,
              ],
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: question),
                  if (mark != null) ...[
                    const SizedBox(width: AppSpacing.xs),
                    mark,
                  ],
                ],
              ),
            const SizedBox(height: AppSpacing.xs),
            _Said(who: 'You', text: pair.mineLabel),
            const SizedBox(height: AppSpacing.xxs),
            _Said(who: partnerName, text: pair.theirsLabel),
          ],
        ),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return row;
    return row
        .animate(delay: QuizTheme.revealRowStagger * index)
        .fadeIn(duration: QuizTheme.pageDuration, curve: QuizTheme.curve)
        .slideY(
          begin: 0.06,
          end: 0,
          duration: QuizTheme.pageDuration,
          curve: QuizTheme.curve,
        );
  }
}

class _Said extends StatelessWidget {
  const _Said({required this.who, required this.text});

  final String who;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = Text(
      who,
      style: theme.textTheme.labelMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final answer = Text(text, style: theme.textTheme.bodyMedium);
    if (isBigText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [name, answer],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        SizedBox(
          width: MediaQuery.textScalerOf(context).scale(88),
          child: name,
        ),
        Expanded(child: answer),
      ],
    );
  }
}
