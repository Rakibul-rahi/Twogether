import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/quiz.dart';
import 'quiz_option_tile.dart';

/// One question: its text and either the answer options or a box for a few written words.
class QuizQuestionPage extends StatefulWidget {
  const QuizQuestionPage({
    super.key,
    required this.question,
    required this.answer,
    required this.onChoose,
    required this.onWrite,
  });

  final QuizQuestion question;

  /// The current answer: option position (int), written text (String) or null.
  final Object? answer;
  final ValueChanged<int> onChoose;
  final ValueChanged<String> onWrite;

  /// The most a written answer can hold.
  static const maxWritten = 300;

  @override
  State<QuizQuestionPage> createState() => _QuizQuestionPageState();
}

class _QuizQuestionPageState extends State<QuizQuestionPage> {
  late final TextEditingController _text = TextEditingController(
    text: widget.answer is String ? widget.answer as String : '',
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = widget.question;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(q.text, style: theme.textTheme.headlineSmall),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (q.type == QuizQuestionType.mcq)
          for (final (i, option) in q.options.indexed) ...[
            QuizOptionTile(
              label: option,
              selected: widget.answer == i,
              onTap: () => widget.onChoose(i),
            ),
            const SizedBox(height: AppSpacing.sm),
          ]
        else ...[
          TextField(
            controller: _text,
            maxLength: QuizQuestionPage.maxWritten,
            maxLines: 4,
            minLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Write a few words (optional)',
            ),
            onChanged: widget.onWrite,
          ),
          Text(
            'Only your partner will see this, after you both finish.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
