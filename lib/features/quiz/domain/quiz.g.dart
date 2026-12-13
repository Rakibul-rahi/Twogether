// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'quiz.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_QuizQuestion _$QuizQuestionFromJson(Map<String, dynamic> json) =>
    _QuizQuestion(
      id: json['id'] as String,
      text: json['text'] as String,
      type:
          $enumDecodeNullable(_$QuizQuestionTypeEnumMap, json['type']) ??
          QuizQuestionType.mcq,
      options:
          (json['options'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const <String>[],
    );

Map<String, dynamic> _$QuizQuestionToJson(_QuizQuestion instance) =>
    <String, dynamic>{
      'id': instance.id,
      'text': instance.text,
      'type': _$QuizQuestionTypeEnumMap[instance.type]!,
      'options': instance.options,
    };

const _$QuizQuestionTypeEnumMap = {
  QuizQuestionType.mcq: 'mcq',
  QuizQuestionType.text: 'text',
};

_QuizDefinition _$QuizDefinitionFromJson(Map<String, dynamic> json) =>
    _QuizDefinition(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      category: json['category'] as String? ?? '',
      version: (json['version'] as num?)?.toInt() ?? 1,
      supersedes: json['supersedes'] as String?,
      active: json['active'] as bool? ?? true,
      order: (json['order'] as num?)?.toInt() ?? 0,
      questions:
          (json['questions'] as List<dynamic>?)
              ?.map((e) => QuizQuestion.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <QuizQuestion>[],
    );

Map<String, dynamic> _$QuizDefinitionToJson(_QuizDefinition instance) =>
    <String, dynamic>{
      'id': instance.id,
      'title': instance.title,
      'description': instance.description,
      'category': instance.category,
      'version': instance.version,
      'supersedes': instance.supersedes,
      'active': instance.active,
      'order': instance.order,
      'questions': instance.questions,
    };
