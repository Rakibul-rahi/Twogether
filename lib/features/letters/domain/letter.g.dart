// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'letter.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Letter _$LetterFromJson(Map<String, dynamic> json) => _Letter(
  id: json['id'] as String,
  authorId: json['authorId'] as String,
  recipientId: json['recipientId'] as String,
  title: json['title'] as String,
  unlockType: $enumDecode(_$UnlockTypeEnumMap, json['unlockType']),
  status:
      $enumDecodeNullable(_$LetterStatusEnumMap, json['status']) ??
      LetterStatus.sealed,
  unlockAt: const TimestampConverter().fromJson(json['unlockAt']),
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
  openedAt: const TimestampConverter().fromJson(json['openedAt']),
  fromInvite: json['fromInvite'] as bool? ?? false,
);

Map<String, dynamic> _$LetterToJson(_Letter instance) => <String, dynamic>{
  'id': instance.id,
  'authorId': instance.authorId,
  'recipientId': instance.recipientId,
  'title': instance.title,
  'unlockType': _$UnlockTypeEnumMap[instance.unlockType]!,
  'status': _$LetterStatusEnumMap[instance.status]!,
  'unlockAt': const TimestampConverter().toJson(instance.unlockAt),
  'createdAt': const TimestampConverter().toJson(instance.createdAt),
  'openedAt': const TimestampConverter().toJson(instance.openedAt),
  'fromInvite': instance.fromInvite,
};

const _$UnlockTypeEnumMap = {UnlockType.date: 'date', UnlockType.mood: 'mood'};

const _$LetterStatusEnumMap = {
  LetterStatus.sealed: 'sealed',
  LetterStatus.unlocked: 'unlocked',
  LetterStatus.opened: 'opened',
};

_LetterContent _$LetterContentFromJson(Map<String, dynamic> json) =>
    _LetterContent(
      id: json['id'] as String,
      authorId: json['authorId'] as String,
      body: json['body'] as String,
    );

Map<String, dynamic> _$LetterContentToJson(_LetterContent instance) =>
    <String, dynamic>{
      'id': instance.id,
      'authorId': instance.authorId,
      'body': instance.body,
    };
