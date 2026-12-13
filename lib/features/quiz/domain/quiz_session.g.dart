// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'quiz_session.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_QuizSession _$QuizSessionFromJson(Map<String, dynamic> json) => _QuizSession(
  id: json['id'] as String,
  quizId: json['quizId'] as String,
  quizTitle: json['quizTitle'] as String,
  questionCount: (json['questionCount'] as num).toInt(),
  invitedBy: json['invitedBy'] as String,
  answeredBy:
      (json['answeredBy'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const <String>[],
  revealed: json['revealed'] as bool? ?? false,
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
  remindedAt: const TimestampConverter().fromJson(json['remindedAt']),
);

Map<String, dynamic> _$QuizSessionToJson(_QuizSession instance) =>
    <String, dynamic>{
      'id': instance.id,
      'quizId': instance.quizId,
      'quizTitle': instance.quizTitle,
      'questionCount': instance.questionCount,
      'invitedBy': instance.invitedBy,
      'answeredBy': instance.answeredBy,
      'revealed': instance.revealed,
      'createdAt': const TimestampConverter().toJson(instance.createdAt),
      'remindedAt': const TimestampConverter().toJson(instance.remindedAt),
    };

_QuizAnswers _$QuizAnswersFromJson(Map<String, dynamic> json) => _QuizAnswers(
  id: json['id'] as String,
  choices:
      json['choices'] as Map<String, dynamic>? ?? const <String, dynamic>{},
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
);

Map<String, dynamic> _$QuizAnswersToJson(_QuizAnswers instance) =>
    <String, dynamic>{
      'id': instance.id,
      'choices': instance.choices,
      'createdAt': const TimestampConverter().toJson(instance.createdAt),
    };
