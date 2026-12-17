/// One round as the screens show it, whatever the game: a question, optional detail under it, and two
/// options. A pick is stored as the option position (0 or 1); how that maps to a label is the game's business.
class GameRound {
  const GameRound({
    required this.question,
    this.detail,
    required this.a,
    required this.b,
  }) : freeText = false;

  const GameRound.text({required this.question, required String this.detail})
    : a = '',
      b = '',
      freeText = true;

  /// The heading, e.g. "Would you rather…" or "Who is more likely to…".
  final String question;

  /// The part that changes each round when it isn't in the options (Who Is More Likely To).
  final String? detail;
  final String a;
  final String b;

  /// Answered with written words: there are no options, [detail] is the start of the sentence.
  final bool freeText;

  String optionText(int pick) => pick == 0 ? a : b;

  /// One line that identifies the round in the results list.
  String get summary => freeText
      ? detail!
      : detail != null
      ? '$question $detail'
      : '$a  or  $b';
}
