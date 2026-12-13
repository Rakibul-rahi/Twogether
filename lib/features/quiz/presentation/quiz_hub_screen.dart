import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/clock.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/screen_body.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../application/quiz_providers.dart';
import '../domain/quiz_session.dart';
import 'quiz_format.dart';
import 'quiz_invite_sheet.dart';
import 'widgets/quiz_cards.dart';
import 'widgets/quiz_status_chip.dart';

/// The Quizzes screen: quizzes waiting for you, ones waiting on your partner, past results, and quizzes to send.
class QuizHubScreen extends ConsumerWidget {
  const QuizHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final sessions = ref.watch(quizSessionsProvider);
    final hub = ref.watch(quizHubSessionsProvider);
    final pickable = ref.watch(pickableQuizzesProvider);
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final uid = ref.watch(currentUidProvider);

    QuizSessionCard card(
      QuizSession s, {
      required String subtitle,
      required QuizStatusChip chip,
      required bool play,
      int i = 0,
    }) => QuizSessionCard(
      title: s.quizTitle,
      subtitle: subtitle,
      chip: chip,
      delay: Duration(milliseconds: 60 * i),
      onTap: () =>
          context.push(play ? Routes.quizPlay(s.id) : Routes.quizResult(s.id)),
    );

    final children = <Widget>[
      Text(
        'Answer on your own, then see how alike you are.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: AppSpacing.md),
    ];

    if (sessions.hasError && !sessions.hasValue) {
      children.add(
        _LoadError(
          error: sessions.error!,
          onRetry: () => ref.invalidate(quizSessionsProvider),
        ),
      );
    } else if (sessions.isLoading && !sessions.hasValue) {
      children.add(
        const Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    } else {
      void section(
        String title,
        List<QuizSession> list,
        QuizSessionCard Function(QuizSession s, int i) build,
      ) {
        if (list.isEmpty) return;
        children
          ..add(_Heading(title))
          ..addAll([
            for (final (i, s) in list.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: build(s, i),
              ),
          ])
          ..add(const SizedBox(height: AppSpacing.xs));
      }

      section(
        'Your turn',
        hub.forMe,
        (s, i) => card(
          s,
          i: i,
          play: true,
          subtitle: s.invitedBy == uid
              ? 'You sent this. Answer first.'
              : '$partner invited you · ${quizWhen(s.createdAt, now)}',
          chip: const QuizStatusChip(
            label: 'Your turn',
            icon: Icons.edit_rounded,
            highlight: true,
          ),
        ),
      );
      section(
        'Waiting for $partner',
        hub.waitingOnPartner,
        (s, i) => card(
          s,
          i: i,
          play: false,
          subtitle: 'You answered · ${quizWhen(s.createdAt, now)}',
          chip: QuizStatusChip(
            label: 'Waiting for $partner',
            icon: Icons.hourglass_top_rounded,
          ),
        ),
      );
      section(
        'Results',
        hub.revealed,
        (s, i) => card(
          s,
          i: i,
          play: false,
          subtitle: quizWhen(s.createdAt, now),
          chip: const QuizStatusChip(
            label: 'See results',
            icon: Icons.favorite_rounded,
            highlight: true,
          ),
        ),
      );
      section(
        'Expired',
        hub.expired,
        (s, i) => card(
          s,
          i: i,
          play: false,
          subtitle: 'Sent ${quizWhen(s.createdAt, now)}',
          chip: const QuizStatusChip(
            label: 'Expired',
            icon: Icons.schedule_rounded,
          ),
        ),
      );
    }

    children.add(const _Heading('Send a quiz'));
    if (pickable.isEmpty) {
      children.add(
        const SizedBox(
          height: 280,
          child: EmptyState(
            icon: Icons.quiz_outlined,
            title: 'No quizzes yet',
            text: 'New quizzes will appear here.',
          ),
        ),
      );
    } else {
      for (final (i, quiz) in pickable.indexed) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: QuizPickCard(
              quiz: quiz,
              delay: Duration(milliseconds: 60 * i),
              onTap: () => QuizInviteSheet.show(context, quiz),
            ),
          ),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Quizzes')),
      body: ScreenBody(children: children),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xs, top: AppSpacing.xs),
    child: Semantics(
      header: true,
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(letterSpacing: 1.4),
      ),
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Column(
      children: [
        Text(
          friendlyError(error, action: 'load your quizzes'),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xs),
        TextButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    ),
  );
}
