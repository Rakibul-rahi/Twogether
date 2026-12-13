// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_user.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_AppUser _$AppUserFromJson(Map<String, dynamic> json) => _AppUser(
  id: json['id'] as String,
  displayName: json['displayName'] as String? ?? '',
  photoUrl: json['photoUrl'] as String?,
  coupleId: json['coupleId'] as String?,
  utcOffsetMinutes: (json['utcOffsetMinutes'] as num?)?.toInt() ?? 0,
  sleepStartMinutes: (json['sleepStartMinutes'] as num?)?.toInt(),
  sleepEndMinutes: (json['sleepEndMinutes'] as num?)?.toInt(),
  lastActiveAt: const TimestampConverter().fromJson(json['lastActiveAt']),
  inviteCode: json['inviteCode'] as String?,
  inviteExpiresAt: const TimestampConverter().fromJson(json['inviteExpiresAt']),
  inviteHasLetter: json['inviteHasLetter'] as bool? ?? false,
  mood: json['mood'] as String?,
  moodUpdatedAt: const TimestampConverter().fromJson(json['moodUpdatedAt']),
);

Map<String, dynamic> _$AppUserToJson(_AppUser instance) => <String, dynamic>{
  'id': instance.id,
  'displayName': instance.displayName,
  'photoUrl': instance.photoUrl,
  'coupleId': instance.coupleId,
  'utcOffsetMinutes': instance.utcOffsetMinutes,
  'sleepStartMinutes': instance.sleepStartMinutes,
  'sleepEndMinutes': instance.sleepEndMinutes,
  'lastActiveAt': const TimestampConverter().toJson(instance.lastActiveAt),
  'inviteCode': instance.inviteCode,
  'inviteExpiresAt': const TimestampConverter().toJson(
    instance.inviteExpiresAt,
  ),
  'inviteHasLetter': instance.inviteHasLetter,
  'mood': instance.mood,
  'moodUpdatedAt': const TimestampConverter().toJson(instance.moodUpdatedAt),
};
