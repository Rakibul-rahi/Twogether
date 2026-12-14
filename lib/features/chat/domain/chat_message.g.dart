// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat_message.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ChatMessage _$ChatMessageFromJson(Map<String, dynamic> json) => _ChatMessage(
  id: json['id'] as String,
  authorId: json['authorId'] as String,
  kind:
      $enumDecodeNullable(
        _$ChatMessageKindEnumMap,
        json['kind'],
        unknownValue: ChatMessageKind.unknown,
      ) ??
      ChatMessageKind.text,
  text: json['text'] as String?,
  mediaUrl: json['mediaUrl'] as String?,
  mediaPath: json['mediaPath'] as String?,
  width: (json['width'] as num?)?.toInt(),
  height: (json['height'] as num?)?.toInt(),
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
);

Map<String, dynamic> _$ChatMessageToJson(_ChatMessage instance) =>
    <String, dynamic>{
      'id': instance.id,
      'authorId': instance.authorId,
      'kind': _$ChatMessageKindEnumMap[instance.kind]!,
      'text': instance.text,
      'mediaUrl': instance.mediaUrl,
      'mediaPath': instance.mediaPath,
      'width': instance.width,
      'height': instance.height,
      'createdAt': const TimestampConverter().toJson(instance.createdAt),
    };

const _$ChatMessageKindEnumMap = {
  ChatMessageKind.text: 'text',
  ChatMessageKind.photo: 'photo',
  ChatMessageKind.unknown: 'unknown',
};

_ChatState _$ChatStateFromJson(Map<String, dynamic> json) => _ChatState(
  lastReadAt: const TimestampConverter().fromJson(json['lastReadAt']),
  muted: json['muted'] as bool? ?? false,
);

Map<String, dynamic> _$ChatStateToJson(_ChatState instance) =>
    <String, dynamic>{
      'lastReadAt': const TimestampConverter().toJson(instance.lastReadAt),
      'muted': instance.muted,
    };
