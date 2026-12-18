// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bucket_item.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_BucketItem _$BucketItemFromJson(Map<String, dynamic> json) => _BucketItem(
  id: json['id'] as String,
  title: json['title'] as String,
  category:
      $enumDecodeNullable(
        _$BucketCategoryEnumMap,
        json['category'],
        unknownValue: BucketCategory.unknown,
      ) ??
      BucketCategory.places,
  note: json['note'] as String?,
  done: json['done'] as bool? ?? false,
  doneAt: const TimestampConverter().fromJson(json['doneAt']),
  doneBy: json['doneBy'] as String?,
  photoUrls:
      (json['photoUrls'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  createdBy: json['createdBy'] as String? ?? '',
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
);

Map<String, dynamic> _$BucketItemToJson(_BucketItem instance) =>
    <String, dynamic>{
      'id': instance.id,
      'title': instance.title,
      'category': _$BucketCategoryEnumMap[instance.category]!,
      'note': instance.note,
      'done': instance.done,
      'doneAt': const TimestampConverter().toJson(instance.doneAt),
      'doneBy': instance.doneBy,
      'photoUrls': instance.photoUrls,
      'createdBy': instance.createdBy,
      'createdAt': const TimestampConverter().toJson(instance.createdAt),
    };

const _$BucketCategoryEnumMap = {
  BucketCategory.places: 'places',
  BucketCategory.food: 'food',
  BucketCategory.experiences: 'experiences',
  BucketCategory.dreams: 'dreams',
  BucketCategory.unknown: 'unknown',
};
