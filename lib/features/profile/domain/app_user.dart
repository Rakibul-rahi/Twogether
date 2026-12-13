import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/firebase/timestamp_converter.dart';

part 'app_user.freezed.dart';
part 'app_user.g.dart';

@freezed
abstract class AppUser with _$AppUser {
  const AppUser._();

  const factory AppUser({
    required String id,
    @Default('') String displayName,
    String? photoUrl,
    String? coupleId,
    /// Offset from UTC in minutes, refreshed on every app open (drives "their local time").
    @Default(0) int utcOffsetMinutes,
    /// Sleep window in local minutes since midnight, e.g. 23:00 → 1380.
    int? sleepStartMinutes,
    int? sleepEndMinutes,
    @TimestampConverter() DateTime? lastActiveAt,
    /// The user's live invite code, if they made one and haven't paired yet (server-set).
    String? inviteCode,
    @TimestampConverter() DateTime? inviteExpiresAt,
    @Default(false) bool inviteHasLetter,
    /// How they feel (a `Mood.key`) and when they set it. Visible to the partner.
    String? mood,
    @TimestampConverter() DateTime? moodUpdatedAt,
  }) = _AppUser;

  factory AppUser.fromJson(Map<String, dynamic> json) => _$AppUserFromJson(json);

  String get firstName => displayName.trim().isEmpty ? 'Your partner' : displayName.trim().split(' ').first;
}
