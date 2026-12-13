import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/quiz_theme.dart';
import '../../../core/utils/clock.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/screen_body.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../application/quiz_providers.dart';
import '../domain/quiz.dart';
import '../domain/quiz_session.dart';
import 'widgets/quiz_notice.dart';
import 'widgets/quiz_progress_bar.dart';
import 'widgets/quiz_question_page.dart';

/// Answering a quiz, one question at a time. Answers are kept on this phone until you send them.
class QuizPlayScreen extends ConsumerStatefulWidget {
  const QuizPlayScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<QuizPlayScreen> createState() => _QuizPlayScreenState();
}

class _QuizPlayScreenState extends ConsumerState<QuizPlayScreen> {
  bool _sending = false;
  bool _redirected = false;

  Future<void> _send(QuizDefinition quiz) async {
    final router = GoRouter.of(context);
    final id = widget.sessionId;
    setState(() => _sending = true);
    final ok = await guarded(
      context,
      () => ref.read(quizAnswerControllerProvider(id).notifier).submit(quiz),
      action: 'send your answers',
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (!ok) return;
    ref.read(analyticsProvider).quizAnswered();
    _redirected = true;
    router.pushReplacement(Routes.quizResult(id));
  }

  void _toResult() {
    if (_redirected) return;
    _redirected = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.pushReplacement(Routes.quizResult(widget.sessionId));
    });
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.sessionId;
    final session = ref.watch(quizSessionProvider(id));
    final uid = ref.watch(currentUidProvider);
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final catalog = ref.watch(quizCatalogProvider);
    final now = ref.watch(clockProvider).value ?? DateTime.now();

    Widget scaffold(String title, Widget body) => Scaffold(
      appBar: AppBar(title: Text(title)),
      body: body,
    );

    return session.when(
      loading: () =>
          scaffold('Quiz', const Center(child: CircularProgressIndicator())),
      error: (e, _) => scaffold(
        'Quiz',
        QuizNotice(
          icon: Icons.cloud_off_rounded,
          title: 'Couldn\'t open the quiz',
          text: friendlyError(e, action: 'open this quiz'),
          actions: [
            GradientButton(
              label: 'Try again',
              expanded: false,
              onPressed: () => ref.invalidate(quizSessionProvider(id)),
            ),
          ],
        ),
      ),
      data: (s) {
        if (s == null) {
          return scaffold('Quiz', _gone(context));
        }
        if (uid != null && s.answeredByUser(uid)) {
          _toResult();
          return scaffold(
            s.quizTitle,
            const Center(child: CircularProgressIndicator()),
          );
        }
        if (s.statusAt(now) == QuizStatus.expired) {
          return scaffold(
            s.quizTitle,
            QuizNotice(
              icon: Icons.schedule_rounded,
              title: 'This quiz expired',
              text: 'Nobody finished it in 3 days. You can send it again from Quizzes.',
              actions: [
                GradientButton(
                  label: 'Back to quizzes',
                  expanded: false,
                  onPressed: () => context.pop(),
                ),
              ],
            ),
          );
        }
        final quiz = catalog[s.quizId];
        if (quiz == null || quiz.questions.length != s.questionCount) {
          return scaffold(
            s.quizTitle,
            QuizNotice(
              icon: Icons.system_update_rounded,
              title: 'Update to open this quiz',
              text:
                  'This quiz isn\'t available in this version of the app yet.',
              actions: [
                GradientButton(
                  label: 'Back',
                  expanded: false,
                  onPressed: () => context.pop(),
                ),
              ],
            ),
          );
        }
        return _Player(
          quiz: quiz,
          sessionId: id,
          partner: partner,
          sending: _sending,
          onSend: () => _send(quiz),
        );
      },
    );
  }

  Widget _gone(BuildContext context) => QuizNotice(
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
  );
}

class _Player extends ConsumerWidget {
  const _Player({
    required this.quiz,
    required this.sessionId,
    required this.partner,
    required this.sending,
    required this.onSend,
  });

  final QuizDefinition quiz;
  final String sessionId;
  final String partner;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(quizAnswerControllerProvider(sessionId));
    final ctl = ref.read(quizAnswerControllerProvider(sessionId).notifier);
    final total = quiz.questions.length;
    final index = draft.index.clamp(0, total - 1);
    final question = quiz.questions[index];
    final answer = draft.answers[question.id];
    final last = index == total - 1;
    final canContinue = question.type == QuizQuestionType.text || answer is int;
    final reduce = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      appBar: AppBar(title: Text(quiz.title)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: QuizProgressBar(current: index + 1, total: total),
          ),
          Expanded(
            child: ScreenBody(
              children: [
                AnimatedSwitcher(
                  duration: reduce ? Duration.zero : QuizTheme.pageDuration,
                  switchInCurve: QuizTheme.curve,
                  child: KeyedSubtree(
                    key: ValueKey(question.id),
                    child: QuizQuestionPage(
                      question: question,
                      answer: answer,
                      onChoose: (i) => ctl.choose(question, i),
                      onWrite: (t) => ctl.write(question, t),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xs,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Row(
                children: [
                  if (index > 0) ...[
                    TextButton.icon(
                      onPressed: sending ? null : ctl.back,
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: const Text('Back'),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Expanded(
                    child: GradientButton(
                      label: last ? 'Send to $partner' : 'Next',
                      icon: last ? Icons.send_rounded : null,
                      loading: sending,
                      onPressed:
                          canContinue && (!last || draft.isComplete(quiz))
                          ? (last ? onSend : () => ctl.next(quiz))
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
