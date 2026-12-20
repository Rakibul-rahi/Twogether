import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../couple/application/couple_providers.dart';
import '../application/quiz_providers.dart';
import '../domain/quiz.dart';

/// Sends [quiz] to the partner and opens it for you to answer. Returns the new session id, or null if it failed.
/// Used by the sheet below and by "Send again" on an expired quiz.
Future<String?> sendQuizInvite(
  BuildContext context,
  WidgetRef ref,
  QuizDefinition quiz,
) async {
  String? sessionId;
  final ok = await guarded(
    context,
    () async =>
        sessionId = await ref.read(quizInviteActionsProvider).invite(quiz),
    action: 'send the quiz',
  );
  if (!ok) return null;
  ref.read(analyticsProvider).quizInvited();
  return sessionId;
}

/// A bottom sheet describing a quiz with one button to send it to the partner.
class QuizInviteSheet extends ConsumerStatefulWidget {
  const QuizInviteSheet({super.key, required this.quiz});

  final QuizDefinition quiz;

  static Future<void> show(BuildContext context, QuizDefinition quiz) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (_) => QuizInviteSheet(quiz: quiz),
      );

  @override
  ConsumerState<QuizInviteSheet> createState() => _QuizInviteSheetState();
}

class _QuizInviteSheetState extends ConsumerState<QuizInviteSheet> {
  bool _busy = false;

  Future<void> _send() async {
    final nav = Navigator.of(context);
    final router = GoRouter.of(context);
    setState(() => _busy = true);
    final id = await sendQuizInvite(context, ref, widget.quiz);
    if (!mounted) return;
    setState(() => _busy = false);
    if (id == null) return;
    nav.pop();
    router.push(Routes.quizPlay(id));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final quiz = widget.quiz;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(quiz.title, style: theme.textTheme.headlineSmall),
          if (quiz.description.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              quiz.description,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${quiz.questions.length} questions. You each answer on your own, then you\'ll see your answers side by side. $partner has 3 days to join.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
          GradientButton(
            label: 'Send to $partner',
            icon: Icons.send_rounded,
            loading: _busy,
            onPressed: _send,
          ),
        ],
      ),
    );
  }
}
