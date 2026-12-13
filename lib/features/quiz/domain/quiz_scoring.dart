import 'quiz.dart';

/// How close two people are, from the share of matching choice answers.
enum QuizBand {
  /// 90% or more.
  perfect(90),

  /// 70–89%.
  close(70),

  /// 40–69%.
  growing(40),

  /// Below 40%.
  different(0);

  const QuizBand(this.minScore);

  final int minScore;

  static QuizBand forScore(int score) =>
      values.firstWhere((b) => score >= b.minScore);
}

/// One question with both answers side by side.
class QuizPair {
  const QuizPair({
    required this.question,
    required this.mine,
    required this.theirs,
  });

  final QuizQuestion question;

  /// Option position (int) or text (String); null when missing or unreadable.
  final Object? mine;
  final Object? theirs;

  bool get isChoice => question.type == QuizQuestionType.mcq;

  /// Same option picked. Null for text questions (never scored).
  bool? get matched =>
      isChoice ? (mine is int && mine == theirs && _valid(mine as int)) : null;

  bool _valid(int i) => i >= 0 && i < question.options.length;

  /// The text to show for [value]: the option's words, or the typed text.
  String label(Object? value) {
    if (value is int &&
        isChoice &&
        value >= 0 &&
        value < question.options.length) {
      return question.options[value];
    }
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return '—';
  }

  String get mineLabel => label(mine);
  String get theirsLabel => label(theirs);
}

/// The outcome of comparing two people's answers to the same quiz.
class QuizResult {
  const QuizResult({
    required this.pairs,
    required this.matched,
    required this.scorable,
  });

  final List<QuizPair> pairs;
  final int matched;

  /// How many choice questions there were.
  final int scorable;

  /// 0–100, or null for a quiz with only written questions.
  int? get score => scorable == 0 ? null : (matched * 100 / scorable).round();

  QuizBand? get band => score == null ? null : QuizBand.forScore(score!);

  bool get isPerfect => band == QuizBand.perfect;
}

/// Compares [mine] and [theirs] (answer maps keyed by question id). Pure: both phones get the same result.
QuizResult computeResult(
  QuizDefinition quiz,
  Map<String, dynamic> mine,
  Map<String, dynamic> theirs,
) {
  final pairs = [
    for (final q in quiz.questions)
      QuizPair(question: q, mine: mine[q.id], theirs: theirs[q.id]),
  ];
  return QuizResult(
    pairs: pairs,
    matched: pairs.where((p) => p.matched == true).length,
    scorable: pairs.where((p) => p.isChoice).length,
  );
}
