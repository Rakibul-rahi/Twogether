import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/game_theme.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/theme/mood_theme.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../../core/widgets/premium_card.dart';
import '../../../couple/application/couple_providers.dart';
import '../../../letters/application/letters_providers.dart';
import '../../../letters/domain/letter.dart';
import '../../../play/application/game_providers.dart';
import '../../../profile/application/profile_providers.dart';
import '../../../quiz/application/quiz_providers.dart';
import '../../../together/application/together_providers.dart';
import '../../../together/presentation/widgets/daily_question_card.dart';
import '../../domain/home_logic.dart';

/// "Good evening, Rakib" and today's date, at the top of Home.
class HomeGreeting extends ConsumerWidget {
  const HomeGreeting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final me = ref.watch(currentUserProfileProvider).value;
    final name = (me?.displayName.trim().isNotEmpty ?? false)
        ? me!.firstName
        : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(greetingFor(now, name), style: theme.textTheme.headlineMedium),
          Text(
            dateLine(now),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens today's question to answer, right where you are (a sheet over Home).
Future<void> showQuestionSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md + MediaQuery.viewInsetsOf(ctx).bottom,
        ),
        child: const DailyQuestionCard(),
      ),
    );

/// Today's question, once, as the one featured daily activity. Tapping it opens the question to answer.
class HomeQuestionCard extends ConsumerWidget {
  const HomeQuestionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final partnerId = ref.watch(partnerIdProvider);
    final question = ref.watch(todayQuestionProvider).value;
    final String text = question?.text ?? ref.watch(todayQuestionTextProvider);
    final state = homeQuestionState(
      iAnswered: ref.watch(myAnswerProvider).value != null,
      partnerAnswered:
          partnerId != null &&
          (question?.answeredBy.contains(partnerId) ?? false),
      revealed: question?.revealed ?? false,
    );
    final (status, action) = switch (state) {
      HomeQuestionState.open => (
        'Answer, and see $partner\'s once you both have.',
        'Answer',
      ),
      HomeQuestionState.partnerAnswered => (
        '$partner answered. Your turn.',
        'Answer',
      ),
      HomeQuestionState.waiting => ('Waiting for $partner to answer.', 'Open'),
      HomeQuestionState.revealed => (
        'You both answered. See each other\'s.',
        'See answers',
      ),
    };
    return PremiumCard(
      onTap: () => showQuestionSheet(context),
      semanticLabel: 'Today\'s question: $text. $status',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "TODAY'S QUESTION",
            style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.4),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(text, style: theme.textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          const SizedBox(height: AppSpacing.xs),
          // The button goes under a status that needs the whole line.
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                Text(
                  status,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: state == HomeQuestionState.partnerAnswered
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                _PillButton(
                  label: action,
                  onTap: () => showQuestionSheet(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A few rows about what needs me, each opening it. Empty when nothing does.
class HomeActivityList extends ConsumerWidget {
  const HomeActivityList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final uid = ref.watch(currentUidProvider) ?? '';
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'Your partner';
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final letters = ref.watch(lettersProvider).value ?? const <Letter>[];
    final items = recentActivity(
      partner: partner,
      invites: ref.watch(incomingGameInvitesProvider),
      dateInProgress: dateInProgress(
        ref.watch(gameSessionsProvider).value ?? const [],
        uid,
        now,
      ),
      quizzesWaiting: ref.watch(quizHubSessionsProvider).forMe.length,
      lettersWaiting: letters
          .where((l) => l.recipientId == uid && l.status != LetterStatus.opened)
          .length,
    );
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Semantics(
            header: true,
            child: Text(
              'RECENT ACTIVITY',
              style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.4),
            ),
          ),
        ),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _ActivityCard(
              game:
                  item.kind == ActivityKind.game ||
                  item.kind == ActivityKind.date,
              icon: _icon(item.kind),
              text: item.text,
              onTap: () => switch (item.kind) {
                ActivityKind.game ||
                ActivityKind.date => context.push(Routes.playGame(item.id!)),
                ActivityKind.quiz => context.push(Routes.quizzes),
                ActivityKind.letter => context.push(Routes.letters),
              },
            ),
          ),
      ],
    );
  }

  IconData _icon(ActivityKind k) => switch (k) {
    ActivityKind.date => Icons.nightlife_rounded,
    ActivityKind.game => Icons.sports_esports_rounded,
    ActivityKind.quiz => Icons.quiz_rounded,
    ActivityKind.letter => Icons.mail_outline_rounded,
  };
}

/// One row of the activity list. A row about a game keeps the games' look.
class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.game,
    required this.icon,
    required this.text,
    required this.onTap,
  });

  final bool game;
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final card = Builder(builder: _card);
    return game ? GameTheme(child: card) : card;
  }

  Widget _card(BuildContext context) {
    final theme = Theme.of(context);
    return PremiumCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      onTap: onTap,
      semanticLabel: text,
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
          Icon(
            Icons.chevron_right_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

/// A small filled pill in the accent gradient ("Answer"), for a card's one action.
class _PillButton extends StatelessWidget {
  const _PillButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = theme.brightness;
    final m = MoodTheme.of(context);
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          gradient: m.palette(b).accentGradient,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: m.onAccent(b),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
