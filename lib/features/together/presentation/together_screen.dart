import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/widgets/access_gate.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../application/together_providers.dart';

class TogetherScreen extends ConsumerWidget {
  const TogetherScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Together')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _DailyQuestionCard(),
          SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: Icon(Icons.quiz_outlined),
              title: Text('Couple quizzes'),
              subtitle: Text('Coming soon'),
            ),
          ),
          Card(
            child: ListTile(
              leading: Icon(Icons.flight_takeoff),
              title: Text('Plan our next visit'),
              subtitle: Text('Coming soon'),
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyQuestionCard extends ConsumerStatefulWidget {
  const _DailyQuestionCard();

  @override
  ConsumerState<_DailyQuestionCard> createState() => _DailyQuestionCardState();
}

class _DailyQuestionCardState extends ConsumerState<_DailyQuestionCard> {
  final _answer = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final coupleId = ref.read(currentCoupleIdProvider);
    final uid = ref.read(currentUidProvider);
    if (coupleId == null || uid == null || _answer.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      await ref.read(questionsRepositoryProvider).submitAnswer(
            coupleId: coupleId,
            dateKey: ref.read(todayKeyProvider),
            questionText: ref.read(todayQuestionProvider).value?.text ?? ref.read(todayQuestionTextProvider),
            uid: uid,
            text: _answer.text.trim(),
          );
      ref.read(analyticsProvider).answerSubmitted();
    } catch (e, st) {
      logHandledError(e, st);
      if (mounted) showSnack(context, friendlyError(e, action: 'send your answer'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final question = ref.watch(todayQuestionProvider).value;
    final String questionText = question?.text ?? ref.watch(todayQuestionTextProvider);
    final mine = ref.watch(myAnswerProvider).value;
    final theirs = ref.watch(partnerAnswerProvider).value;
    final partner = ref.watch(partnerProfileProvider).value;
    final partnerId = ref.watch(partnerIdProvider);
    final partnerAnswered = partnerId != null && (question?.answeredBy.contains(partnerId) ?? false);

    return Card(
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Today\'s question', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Text(questionText, style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            if (ref.watch(accessProvider) != Access.paired) ...[
              const Text('Answer together: your answers stay hidden until you have both replied.'),
              const SizedBox(height: 12),
              const AccessActions(),
            ] else if (mine == null) ...[
              if (partnerAnswered) Text('${partner?.firstName ?? 'Your partner'} answered. Your turn! 👀'),
              TextField(
                controller: _answer,
                minLines: 2,
                maxLines: 5,
                maxLength: 2000,
                decoration: const InputDecoration(hintText: 'Your answer stays hidden until you both answer'),
              ),
              FilledButton(onPressed: _busy ? null : _submit, child: const Text('Answer')),
            ] else ...[
              _AnswerBubble(label: 'You', text: mine.text),
              const SizedBox(height: 8),
              if (question?.revealed == true && theirs != null)
                _AnswerBubble(label: partner?.firstName ?? 'Partner', text: theirs.text)
              else
                Text('Waiting for ${partner?.firstName ?? 'your partner'} to answer… 🔒'),
            ],
          ],
        ),
      ),
    );
  }
}

class _AnswerBubble extends StatelessWidget {
  const _AnswerBubble({required this.label, required this.text});

  final String label;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            Text(text),
          ],
        ),
      );
}
