// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'couple.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Couple _$CoupleFromJson(Map<String, dynamic> json) => _Couple(
  id: json['id'] as String,
  members:
      (json['members'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  status: json['status'] as String? ?? 'active',
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
  relationshipStart: const TimestampConverter().fromJson(
    json['relationshipStart'],
  ),
  nextVisitAt: const TimestampConverter().fromJson(json['nextVisitAt']),
);

Map<String, dynamic> _$CoupleToJson(_Couple instance) => <String, dynamic>{
  'id': instance.id,
  'members': instance.members,
  'status': instance.status,
  'createdAt': const TimestampConverter().toJson(instance.createdAt),
  'relationshipStart': const TimestampConverter().toJson(
    instance.relationshipStart,
  ),
  'nextVisitAt': const TimestampConverter().toJson(instance.nextVisitAt),
};
