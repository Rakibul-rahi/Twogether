import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/access_gate.dart';
import '../../../core/widgets/premium_card.dart';
import '../../../core/widgets/screen_body.dart';
import '../../couple/application/couple_providers.dart';
import '../../bucket/presentation/widgets/bucket_entry_card.dart';
import '../../play/presentation/widgets/date_night_card.dart';
import '../../play/presentation/widgets/play_section.dart';
import '../../wrapped/presentation/widgets/wrapped_entry_card.dart';
import '../../quiz/application/quiz_providers.dart';
import 'widgets/daily_question_card.dart';
import 'widgets/together_cards.dart';

class TogetherScreen extends ConsumerWidget {
  const TogetherScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Together'),
        // A main tab: the big serif title of the design.
        titleTextStyle: Theme.of(context).textTheme.headlineMedium,
      ),
      body: ScreenBody(
        children: [
          // What can we do together right now? Games first, then the quieter ways to connect.
          const PlaySection(),
          const TogetherHeading('Connect'),
          const DailyQuestionCard(),
          const SizedBox(height: AppSpacing.md),
          const _QuizzesCard(),
          const SizedBox(height: AppSpacing.md),
          DoodleCard(
            partner:
                ref.watch(partnerProfileProvider).value?.firstName ??
                'your partner',
          ),
          const TogetherHeading('Spend time together'),
          DateNightCard(
            partner:
                ref.watch(partnerProfileProvider).value?.firstName ??
                'your partner',
          ),
          const SizedBox(height: AppSpacing.md),
          const CallPlayCard(),
          const SizedBox(height: AppSpacing.md),
          const NextVisitCard(),
          const TogetherHeading('Grow together'),
          const BucketEntryCard(),
          const SizedBox(height: AppSpacing.md),
          const WrappedEntryCard(),
        ],
      ),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: Theme.of(context).textTheme.labelSmall?.copyWith(letterSpacing: 1.4),
  );
}

class _QuizzesCard extends ConsumerWidget {
  const _QuizzesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final waiting = ref.watch(quizHubSessionsProvider).forMe.length;
    return PremiumCard(
      delay: const Duration(milliseconds: 240),
      onTap: () {
        if (ensurePaired(context, ref)) context.push(Routes.quizzes);
      },
      semanticLabel: waiting == 0
          ? 'Couple quizzes'
          : 'Couple quizzes, $waiting waiting for you',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: _Eyebrow('Quizzes')),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text('How alike are you?', style: theme.textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            waiting == 0
                ? 'Answer on your own, then see your answers side by side.'
                : '$waiting waiting for you',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: waiting == 0
                  ? theme.colorScheme.onSurfaceVariant
                  : theme.colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}
