import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/premium_card.dart';
import '../../domain/quiz.dart';
import 'quiz_status_chip.dart';

/// A quiz you can send: title, a line about it, how many questions.
class QuizPickCard extends StatelessWidget {
  const QuizPickCard({
    super.key,
    required this.quiz,
    required this.onTap,
    this.delay,
  });

  final QuizDefinition quiz;
  final VoidCallback onTap;
  final Duration? delay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PremiumCard(
      onTap: onTap,
      delay: delay,
      semanticLabel: '${quiz.title}, ${quiz.questions.length} questions',
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (quiz.category.isNotEmpty)
                  Text(
                    quiz.category.toUpperCase(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      letterSpacing: 1.4,
                    ),
                  ),
                if (quiz.category.isNotEmpty)
                  const SizedBox(height: AppSpacing.xxs),
                Text(quiz.title, style: theme.textTheme.titleLarge),
                if (quiz.description.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    quiz.description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${quiz.questions.length} questions',
                  style: theme.textTheme.labelMedium,
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

/// A quiz that was already sent: its title, a status chip and what happens when you open it.
class QuizSessionCard extends StatelessWidget {
  const QuizSessionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.chip,
    required this.onTap,
    this.delay,
  });

  final String title;
  final String subtitle;
  final QuizStatusChip chip;
  final VoidCallback onTap;
  final Duration? delay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PremiumCard(
      onTap: onTap,
      delay: delay,
      padding: const EdgeInsets.all(AppSpacing.md),
      semanticLabel: '$title. $subtitle',
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                chip,
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
