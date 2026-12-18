// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'game_session.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_GameSession _$GameSessionFromJson(Map<String, dynamic> json) => _GameSession(
  id: json['id'] as String,
  kind: $enumDecode(
    _$GameKindEnumMap,
    json['kind'],
    unknownValue: GameKind.unknown,
  ),
  packId: json['packId'] as String,
  promptIds:
      (json['promptIds'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  roundCount: (json['roundCount'] as num).toInt(),
  invitedBy: json['invitedBy'] as String,
  progress:
      (json['progress'] as Map<String, dynamic>?)?.map(
        (k, e) => MapEntry(k, (e as num).toInt()),
      ) ??
      const <String, int>{},
  status:
      $enumDecodeNullable(
        _$GameStatusEnumMap,
        json['status'],
        unknownValue: GameStatus.unknown,
      ) ??
      GameStatus.open,
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
  endedAt: const TimestampConverter().fromJson(json['endedAt']),
  endedBy: json['endedBy'] as String?,
  presence: json['presence'] == null
      ? const <String, DateTime>{}
      : const PresenceConverter().fromJson(json['presence']),
  finishedAt: const TimestampConverter().fromJson(json['finishedAt']),
  step: (json['step'] as num?)?.toInt() ?? 0,
  children:
      (json['children'] as Map<String, dynamic>?)?.map(
        (k, e) => MapEntry(k, e as String),
      ) ??
      const <String, String>{},
  partOf: json['partOf'] as String?,
);

Map<String, dynamic> _$GameSessionToJson(_GameSession instance) =>
    <String, dynamic>{
      'id': instance.id,
      'kind': _$GameKindEnumMap[instance.kind]!,
      'packId': instance.packId,
      'promptIds': instance.promptIds,
      'roundCount': instance.roundCount,
      'invitedBy': instance.invitedBy,
      'progress': instance.progress,
      'status': _$GameStatusEnumMap[instance.status]!,
      'createdAt': const TimestampConverter().toJson(instance.createdAt),
      'endedAt': const TimestampConverter().toJson(instance.endedAt),
      'endedBy': instance.endedBy,
      'presence': const PresenceConverter().toJson(instance.presence),
      'finishedAt': const TimestampConverter().toJson(instance.finishedAt),
      'step': instance.step,
      'children': instance.children,
      'partOf': instance.partOf,
    };

const _$GameKindEnumMap = {
  GameKind.wyr: 'wyr',
  GameKind.likely: 'likely',
  GameKind.sentence: 'sentence',
  GameKind.trivia: 'trivia',
  GameKind.draw: 'draw',
  GameKind.date: 'date',
  GameKind.unknown: 'unknown',
};

const _$GameStatusEnumMap = {
  GameStatus.open: 'open',
  GameStatus.ended: 'ended',
  GameStatus.unknown: 'unknown',
};

_GamePick _$GamePickFromJson(Map<String, dynamic> json) => _GamePick(
  id: json['id'] as String,
  value: (json['value'] as num?)?.toInt(),
  text: json['text'] as String?,
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
);

Map<String, dynamic> _$GamePickToJson(_GamePick instance) => <String, dynamic>{
  'id': instance.id,
  'value': instance.value,
  'text': instance.text,
  'createdAt': const TimestampConverter().toJson(instance.createdAt),
};
