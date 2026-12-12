// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'doodle.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Doodle _$DoodleFromJson(Map<String, dynamic> json) => _Doodle(
  id: json['id'] as String,
  authorId: json['authorId'] as String,
  mediaUrl: json['mediaUrl'] as String,
  mediaPath: json['mediaPath'] as String? ?? '',
  caption: json['caption'] as String?,
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
);

Map<String, dynamic> _$DoodleToJson(_Doodle instance) => <String, dynamic>{
  'id': instance.id,
  'authorId': instance.authorId,
  'mediaUrl': instance.mediaUrl,
  'mediaPath': instance.mediaPath,
  'caption': instance.caption,
  'createdAt': const TimestampConverter().toJson(instance.createdAt),
};
