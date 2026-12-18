// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'draw_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_DrawRound _$DrawRoundFromJson(Map<String, dynamic> json) => _DrawRound(
  id: json['id'] as String,
  drawerId: json['drawerId'] as String,
  status:
      $enumDecodeNullable(
        _$DrawRoundStatusEnumMap,
        json['status'],
        unknownValue: DrawRoundStatus.unknown,
      ) ??
      DrawRoundStatus.drawing,
  startedAt: const TimestampConverter().fromJson(json['startedAt']),
  solvedAt: const TimestampConverter().fromJson(json['solvedAt']),
  endedAt: const TimestampConverter().fromJson(json['endedAt']),
);

Map<String, dynamic> _$DrawRoundToJson(_DrawRound instance) =>
    <String, dynamic>{
      'id': instance.id,
      'drawerId': instance.drawerId,
      'status': _$DrawRoundStatusEnumMap[instance.status]!,
      'startedAt': const TimestampConverter().toJson(instance.startedAt),
      'solvedAt': const TimestampConverter().toJson(instance.solvedAt),
      'endedAt': const TimestampConverter().toJson(instance.endedAt),
    };

const _$DrawRoundStatusEnumMap = {
  DrawRoundStatus.drawing: 'drawing',
  DrawRoundStatus.solved: 'solved',
  DrawRoundStatus.timeout: 'timeout',
  DrawRoundStatus.unknown: 'unknown',
};

_DrawStroke _$DrawStrokeFromJson(Map<String, dynamic> json) => _DrawStroke(
  id: json['id'] as String,
  n: (json['n'] as num?)?.toInt() ?? 0,
  c: (json['c'] as num?)?.toInt() ?? 0,
  w: (json['w'] as num?)?.toInt() ?? 1,
  pts:
      (json['pts'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList() ??
      const <int>[],
);

Map<String, dynamic> _$DrawStrokeToJson(_DrawStroke instance) =>
    <String, dynamic>{
      'id': instance.id,
      'n': instance.n,
      'c': instance.c,
      'w': instance.w,
      'pts': instance.pts,
    };

_DrawGuess _$DrawGuessFromJson(Map<String, dynamic> json) => _DrawGuess(
  id: json['id'] as String,
  authorId: json['authorId'] as String,
  text: json['text'] as String,
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
);

Map<String, dynamic> _$DrawGuessToJson(_DrawGuess instance) =>
    <String, dynamic>{
      'id': instance.id,
      'authorId': instance.authorId,
      'text': instance.text,
      'createdAt': const TimestampConverter().toJson(instance.createdAt),
    };
