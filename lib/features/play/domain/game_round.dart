/// One round as the screens show it, whatever the game: a question, optional detail under it, and the
/// options (two or more) or, for written answers, none. A pick is stored as the option position; how that
/// maps to a label is the game's business.
class GameRound {
  const GameRound({
    required this.question,
    this.detail,
    required this.options,
    this.nameOptions = false,
    this.headline,
    this.myLabel,
    this.theirLabel,
    this.matchedText,
    this.missedText,
  }) : freeText = false;

  /// A round answered with written words: [detail] is the start of the sentence.
  const GameRound.text({required this.question, required String this.detail})
    : options = const [],
      nameOptions = false,
      headline = null,
      myLabel = null,
      theirLabel = null,
      matchedText = null,
      missedText = null,
      freeText = true;

  /// The heading, e.g. "Would you rather…" or "Who is more likely to…".
  final String question;

  /// The part that changes each round when it isn't in the options (Who Is More Likely To).
  final String? detail;
  final List<String> options;

  /// The options are people: their badge shows the first letter of the name instead of A, B, C… (unless two
  /// names start with the same letter).
  final bool nameOptions;

  /// Answered with written words: there are no options, [detail] is the start of the sentence.
  final bool freeText;

  /// A one-line name for the round in the results list, when it isn't built from the options.
  final String? headline;

  /// Wording for the two answers when "You" / the partner's name don't say enough (e.g. "Your guess").
  final String? myLabel;
  final String? theirLabel;

  /// What to say when both picks are the same / differ (default: "You matched!" / "Different picks").
  final String? matchedText;
  final String? missedText;

  String optionText(int pick) => options[pick];

  String letterFor(int i) {
    // By rune, so a name that starts with an emoji isn't cut in half.
    String initial(String s) =>
        s.isEmpty ? '' : String.fromCharCode(s.runes.first).toUpperCase();
    final distinct = options.map(initial).toSet().length == options.length;
    return nameOptions && distinct
        ? initial(options[i])
        : String.fromCharCode(65 + i);
  }

  /// One line that identifies the round in the results list.
  String get summary =>
      headline ??
      (freeText
          ? detail!
          : detail != null
          ? '$question $detail'
          : options.join('  or  '));
}
