import '../../domain/quiz_scoring.dart';

/// The words on a result card for one band.
class QuizBandCopy {
  const QuizBandCopy(this.title, this.summary);

  final String title;
  final String summary;
}

/// Warm, playful copy for each result band. No exclamation marks, no scorekeeping tone.
QuizBandCopy bandCopy(QuizBand band) => switch (band) {
  QuizBand.perfect => const QuizBandCopy(
    'Perfect match',
    'You two are on exactly the same page.',
  ),
  QuizBand.close => const QuizBandCopy(
    'Beautifully in sync',
    'Almost the same heart, with a few lovely surprises.',
  ),
  QuizBand.growing => const QuizBandCopy(
    'Still discovering',
    'Plenty to talk about, and that\'s the fun part.',
  ),
  QuizBand.different => const QuizBandCopy(
    'Opposites attract',
    'You see things differently. Ask each other why.',
  ),
};

/// The card for a quiz that only had written answers.
const writtenOnlyCopy = QuizBandCopy(
  'Your words, side by side',
  'No score here. Just the two of you, in your own words.',
);

/// "7 of 8 answers matched".
String matchedLine(int matched, int scorable) =>
    '$matched of $scorable ${scorable == 1 ? 'answer' : 'answers'} matched';
