import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/firebase/timestamp_converter.dart';

part 'daily_question.freezed.dart';
part 'daily_question.g.dart';

@freezed
abstract class DailyQuestion with _$DailyQuestion {
  const factory DailyQuestion({
    /// The UTC date key, e.g. 2026-12-08.
    required String id,
    required String text,
    /// True once both partners have answered (set by the second answer).
    @Default(false) bool revealed,
    @Default(<String>[]) List<String> answeredBy,
  }) = _DailyQuestion;

  factory DailyQuestion.fromJson(Map<String, dynamic> json) => _$DailyQuestionFromJson(json);
}

@freezed
abstract class Answer with _$Answer {
  const factory Answer({
    /// The answering user's uid.
    required String id,
    required String text,
    @TimestampConverter() DateTime? createdAt,
  }) = _Answer;

  factory Answer.fromJson(Map<String, dynamic> json) => _$AnswerFromJson(json);
}
