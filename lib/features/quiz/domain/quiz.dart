import 'package:freezed_annotation/freezed_annotation.dart';

part 'quiz.freezed.dart';
part 'quiz.g.dart';

/// How a question is answered: pick one option (scored) or write a few words (shown, never scored).
enum QuizQuestionType { mcq, text }

@freezed
abstract class QuizQuestion with _$QuizQuestion {
  const factory QuizQuestion({
    /// Stable within a quiz ("q1", "q2" …): answers are stored under it.
    required String id,
    required String text,
    @Default(QuizQuestionType.mcq) QuizQuestionType type,
    @Default(<String>[]) List<String> options,
  }) = _QuizQuestion;

  factory QuizQuestion.fromJson(Map<String, dynamic> json) =>
      _$QuizQuestionFromJson(json);
}

/// A quiz as authored: bundled in the app (`quiz_bank.dart`) and/or published in Firestore `quizzes/{id}`.
///
/// A published quiz is never edited: sessions store the id and answers refer to question ids and option
/// positions. To change one, publish a new id (e.g. `deep_talk_v2`) with [supersedes] set to the old id;
/// the old one stays so past results still open.
@freezed
abstract class QuizDefinition with _$QuizDefinition {
  const QuizDefinition._();

  const factory QuizDefinition({
    required String id,
    required String title,
    @Default('') String description,
    @Default('') String category,
    @Default(1) int version,

    /// Id of the older quiz this one replaces (hidden from the picker once this exists).
    String? supersedes,

    /// False hides it from the picker without removing it.
    @Default(true) bool active,

    /// Picker order, ascending.
    @Default(0) int order,
    @Default(<QuizQuestion>[]) List<QuizQuestion> questions,
  }) = _QuizDefinition;

  factory QuizDefinition.fromJson(Map<String, dynamic> json) =>
      _$QuizDefinitionFromJson(json);

  /// Questions that count towards the compatibility score.
  int get scorableCount =>
      questions.where((q) => q.type == QuizQuestionType.mcq).length;

  /// Structurally usable: every question has an id and text, and a choice question has 2+ options.
  /// Quizzes from Firestore that fail this are ignored instead of crashing a screen.
  bool get isValid =>
      id.isNotEmpty &&
      title.isNotEmpty &&
      questions.isNotEmpty &&
      questions.length <= 30 &&
      questions.map((q) => q.id).toSet().length == questions.length &&
      questions.every(
        (q) =>
            q.id.isNotEmpty &&
            q.text.isNotEmpty &&
            (q.type == QuizQuestionType.text || q.options.length >= 2),
      );
}
