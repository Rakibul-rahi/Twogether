import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/clock.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/screen_body.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../application/quiz_providers.dart';
import '../domain/quiz_session.dart';
import 'quiz_format.dart';
import 'quiz_invite_sheet.dart';
import 'widgets/answer_pair_row.dart';
import 'widgets/mood_nudge.dart';
import 'widgets/quiz_notice.dart';
import 'widgets/quiz_result_card.dart';

/// Where a quiz ends up: the animated result when you've both answered, otherwise what it is waiting for.
class QuizResultScreen extends ConsumerWidget {
  const QuizResultScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(quizSessionProvider(sessionId));
    final title = session.value?.quizTitle ?? 'Quiz';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: session.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => QuizNotice(
          icon: Icons.cloud_off_rounded,
          title: 'Couldn\'t open the quiz',
          text: friendlyError(e, action: 'open this quiz'),
          actions: [
            GradientButton(
              label: 'Try again',
              expanded: false,
              onPressed: () => ref.invalidate(quizSessionProvider(sessionId)),
            ),
          ],
        ),
        data: (s) => s == null
            ? QuizNotice(
                icon: Icons.undo_rounded,
                title: 'This quiz was withdrawn',
                text: 'The invite is no longer there.',
                actions: [
                  GradientButton(
                    label: 'Back to quizzes',
                    expanded: false,
                    onPressed: () => context.pop(),
                  ),
                ],
              )
            : s.revealed || s.answeredBy.length >= 2
            ? _Revealed(sessionId: sessionId)
            : _Pending(session: s),
      ),
    );
  }
}

class _Revealed extends ConsumerWidget {
  const _Revealed({required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'Your partner';
    return ref
        .watch(quizRevealProvider(sessionId))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => QuizNotice(
            icon: Icons.cloud_off_rounded,
            title: 'Couldn\'t load the results',
            text: friendlyError(e, action: 'load the results'),
            actions: [
              GradientButton(
                label: 'Try again',
                expanded: false,
                onPressed: () {
                  ref.invalidate(myQuizAnswersProvider(sessionId));
                  ref.invalidate(partnerQuizAnswersProvider(sessionId));
                },
              ),
            ],
          ),
          data: (reveal) {
            final result = reveal?.result;
            if (reveal == null || result == null) {
              return const QuizNotice(
                icon: Icons.system_update_rounded,
                title: 'Update to see the results',
                text: 'This quiz isn\'t available in this version of the app yet.',
              );
            }
            return ScreenBody(
              children: [
                QuizResultCard(
                  result: result,
                  quizTitle: reveal.session.quizTitle,
                  footer: result.isPerfect ? const MoodNudge() : null,
                ),
                const SizedBox(height: AppSpacing.lg),
                Semantics(
                  header: true,
                  child: Text(
                    'YOU SAID · ${partner.toUpperCase()} SAID',
                    style: theme.textTheme.labelSmall?.copyWith(
                      letterSpacing: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                for (final (i, pair) in result.pairs.indexed) ...[
                  AnswerPairRow(pair: pair, partnerName: partner, index: i),
                  const SizedBox(height: AppSpacing.sm),
                ],
                const SizedBox(height: AppSpacing.sm),
                GradientButton(
                  label: 'Try another quiz',
                  tonal: true,
                  icon: Icons.quiz_outlined,
                  onPressed: () => context.pushReplacement(Routes.quizzes),
                ),
              ],
            );
          },
        );
  }
}

class _Pending extends ConsumerStatefulWidget {
  const _Pending({required this.session});

  final QuizSession session;

  @override
  ConsumerState<_Pending> createState() => _PendingState();
}

class _PendingState extends ConsumerState<_Pending> {
  bool _busy = false;

  Future<void> _run(Future<bool> Function() task) async {
    setState(() => _busy = true);
    await task();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _remind() => _run(() async {
    final ok = await guarded(
      context,
      () => ref.read(quizInviteActionsProvider).remind(widget.session.id),
      action: 'send the reminder',
    );
    if (ok) ref.read(analyticsProvider).quizReminded();
    return ok;
  });

  Future<void> _sendAgain() => _run(() async {
    final router = GoRouter.of(context);
    final quiz = ref.read(quizCatalogProvider)[widget.session.quizId];
    if (quiz == null) return false;
    final id = await sendQuizInvite(context, ref, quiz);
    if (id != null && mounted) router.pushReplacement(Routes.quizPlay(id));
    return id != null;
  });

  Future<void> _withdraw() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Withdraw this invite?'),
        content: const Text('It will disappear for both of you.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Withdraw'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    final router = GoRouter.of(context);
    await _run(() async {
      final ok = await guarded(
        context,
        () => ref.read(quizInviteActionsProvider).cancel(widget.session.id),
        action: 'withdraw the invite',
      );
      if (ok && router.canPop()) router.pop();
      return ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final uid = ref.watch(currentUidProvider);
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final status = s.statusAt(now);
    final mine = uid != null && s.invitedBy == uid;
    final answered = uid != null && s.answeredByUser(uid);

    if (status == QuizStatus.expired) {
      final known = ref.watch(quizCatalogProvider).containsKey(s.quizId);
      return QuizNotice(
        icon: Icons.schedule_rounded,
        title: 'This quiz expired',
        text: answered
            ? '$partner didn\'t get to it in time. Want to send it again?'
            : 'It wasn\'t finished in time. Want to send it again?',
        actions: [
          if (known)
            GradientButton(
              label: 'Send again',
              icon: Icons.send_rounded,
              expanded: false,
              loading: _busy,
              onPressed: _sendAgain,
            ),
        ],
      );
    }

    if (!answered) {
      return QuizNotice(
        icon: Icons.edit_rounded,
        title: 'Your turn',
        text: mine
            ? 'You sent this to $partner. Answer first, then they\'ll get theirs.'
            : '$partner is waiting for your answers.',
        actions: [
          GradientButton(
            label: 'Start the quiz',
            icon: Icons.play_arrow_rounded,
            expanded: false,
            onPressed: () => context.pushReplacement(Routes.quizPlay(s.id)),
          ),
          if (mine && s.answeredBy.isEmpty)
            GradientButton(
              label: 'Withdraw invite',
              tonal: true,
              expanded: false,
              loading: _busy,
              onPressed: _withdraw,
            ),
        ],
      );
    }

    final end = s.expiresAt;
    final remindedAt = s.remindedAt;
    return QuizNotice(
      icon: Icons.hourglass_top_rounded,
      title: 'Waiting for $partner',
      text: [
        'We\'ll show you both side by side as soon as $partner answers.',
        if (end != null) quizOpenUntil(end),
      ].join(' '),
      actions: [
        if (mine && s.canRemind(uid, now))
          GradientButton(
            label: 'Remind $partner',
            icon: Icons.notifications_none_rounded,
            expanded: false,
            tonal: true,
            loading: _busy,
            onPressed: _remind,
          ),
        if (mine && remindedAt != null && !s.canRemind(uid, now))
          Text(
            'Reminder sent ${quizWhen(remindedAt, now).toLowerCase()}',
            style: Theme.of(context).textTheme.labelMedium,
          ),
      ],
    );
  }
}
