import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/quiz_theme.dart';
import '../../domain/quiz_scoring.dart';
import 'compatibility_ring.dart';
import 'quiz_copy.dart';

/// The playful result card: the score ring, a warm title and line, how many answers matched. It eases in.
class QuizResultCard extends StatelessWidget {
  const QuizResultCard({
    super.key,
    required this.result,
    required this.quizTitle,
    this.footer,
  });

  final QuizResult result;
  final String quizTitle;

  /// Extra content under the summary (e.g. the "Set your mood to Loved?" button).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = QuizTheme.of(context);
    final band = result.band;
    final copy = band == null ? writtenOnlyCopy : bandCopy(band);
    final style = band == null ? null : q.band(band);
    final card = Semantics(
      container: true,
      label: '${copy.title}. ${copy.summary}',
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: q.resultGradient,
          borderRadius: BorderRadius.circular(AppRadius.hero),
          boxShadow: AppShadows.soft(
            q.brightness,
            tint: style?.accent ?? q.accent,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              Text(
                quizTitle.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.4,
                  color: theme.colorScheme.onSurface, // the card's tint is strong here
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              if (result.score != null)
                CompatibilityRing(score: result.score!, color: style!.accent)
              else
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 56,
                  color: q.accent,
                ),
              const SizedBox(height: AppSpacing.md),
              if (style != null) Icon(style.icon, color: style.accent),
              const SizedBox(height: AppSpacing.xs),
              Text(
                copy.title,
                style: theme.textTheme.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                copy.summary,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              if (result.scorable > 0) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  matchedLine(result.matched, result.scorable),
                  style: theme.textTheme.labelLarge,
                  textAlign: TextAlign.center,
                ),
              ],
              if (footer != null) ...[
                const SizedBox(height: AppSpacing.md),
                footer!,
              ],
            ],
          ),
        ),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return card;
    return card
        .animate()
        .fadeIn(duration: QuizTheme.revealCardDuration, curve: QuizTheme.curve)
        .scale(
          begin: const Offset(0.94, 0.94),
          end: const Offset(1, 1),
          duration: QuizTheme.revealCardDuration,
          curve: QuizTheme.curve,
        );
  }
}
