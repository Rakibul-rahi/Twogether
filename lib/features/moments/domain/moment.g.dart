// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'moment.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Moment _$MomentFromJson(Map<String, dynamic> json) => _Moment(
  id: json['id'] as String,
  authorId: json['authorId'] as String,
  type: $enumDecode(_$MomentTypeEnumMap, json['type']),
  storagePath: json['storagePath'] as String,
  mediaUrl: json['mediaUrl'] as String,
  caption: json['caption'] as String?,
  localDateKey: json['localDateKey'] as String,
  localMinutes: (json['localMinutes'] as num).toInt(),
  reactions:
      (json['reactions'] as Map<String, dynamic>?)?.map(
        (k, e) => MapEntry(k, e as String),
      ) ??
      const <String, String>{},
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
);

Map<String, dynamic> _$MomentToJson(_Moment instance) => <String, dynamic>{
  'id': instance.id,
  'authorId': instance.authorId,
  'type': _$MomentTypeEnumMap[instance.type]!,
  'storagePath': instance.storagePath,
  'mediaUrl': instance.mediaUrl,
  'caption': instance.caption,
  'localDateKey': instance.localDateKey,
  'localMinutes': instance.localMinutes,
  'reactions': instance.reactions,
  'createdAt': const TimestampConverter().toJson(instance.createdAt),
};

const _$MomentTypeEnumMap = {
  MomentType.photo: 'photo',
  MomentType.video: 'video',
};
