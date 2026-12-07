// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'daily_question.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_DailyQuestion _$DailyQuestionFromJson(Map<String, dynamic> json) =>
    _DailyQuestion(
      id: json['id'] as String,
      text: json['text'] as String,
      revealed: json['revealed'] as bool? ?? false,
      answeredBy:
          (json['answeredBy'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const <String>[],
    );

Map<String, dynamic> _$DailyQuestionToJson(_DailyQuestion instance) =>
    <String, dynamic>{
      'id': instance.id,
      'text': instance.text,
      'revealed': instance.revealed,
      'answeredBy': instance.answeredBy,
    };

_Answer _$AnswerFromJson(Map<String, dynamic> json) => _Answer(
  id: json['id'] as String,
  text: json['text'] as String,
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
);

Map<String, dynamic> _$AnswerToJson(_Answer instance) => <String, dynamic>{
  'id': instance.id,
  'text': instance.text,
  'createdAt': const TimestampConverter().toJson(instance.createdAt),
};
