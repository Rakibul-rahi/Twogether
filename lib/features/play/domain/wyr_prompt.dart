/// One "Would You Rather" question with its two options (picks are stored as 0 = [a], 1 = [b]).
class WyrPrompt {
  const WyrPrompt({required this.id, required this.a, required this.b});

  final String id;
  final String a;
  final String b;

  String optionText(int pick) => pick == 0 ? a : b;
}
