// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'album.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Album _$AlbumFromJson(Map<String, dynamic> json) => _Album(
  id: json['id'] as String,
  name: json['name'] as String,
  createdBy: json['createdBy'] as String? ?? '',
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
);

Map<String, dynamic> _$AlbumToJson(_Album instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'createdBy': instance.createdBy,
  'createdAt': const TimestampConverter().toJson(instance.createdAt),
};

_AlbumPhoto _$AlbumPhotoFromJson(Map<String, dynamic> json) => _AlbumPhoto(
  id: json['id'] as String,
  authorId: json['authorId'] as String,
  mediaUrl: json['mediaUrl'] as String,
  mediaPath: json['mediaPath'] as String? ?? '',
  caption: json['caption'] as String?,
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
);

Map<String, dynamic> _$AlbumPhotoToJson(_AlbumPhoto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'authorId': instance.authorId,
      'mediaUrl': instance.mediaUrl,
      'mediaPath': instance.mediaPath,
      'caption': instance.caption,
      'createdAt': const TimestampConverter().toJson(instance.createdAt),
    };
