// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'app_user.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$AppUser {

 String get id; String get displayName; String? get photoUrl; String? get coupleId;/// Offset from UTC in minutes, refreshed on every app open (drives "their local time").
 int get utcOffsetMinutes;/// Sleep window in local minutes since midnight, e.g. 23:00 → 1380.
 int? get sleepStartMinutes; int? get sleepEndMinutes;@TimestampConverter() DateTime? get lastActiveAt;/// The user's live invite code, if they made one and haven't paired yet (server-set).
 String? get inviteCode;@TimestampConverter() DateTime? get inviteExpiresAt; bool get inviteHasLetter;/// How they feel (a `Mood.key`) and when they set it. Visible to the partner.
 String? get mood;@TimestampConverter() DateTime? get moodUpdatedAt;
/// Create a copy of AppUser
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppUserCopyWith<AppUser> get copyWith => _$AppUserCopyWithImpl<AppUser>(this as AppUser, _$identity);

  /// Serializes this AppUser to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as AppUser;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppUser&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.photoUrl, _this.photoUrl) || other.photoUrl == _this.photoUrl)&&(identical(other.coupleId, _this.coupleId) || other.coupleId == _this.coupleId)&&(identical(other.utcOffsetMinutes, _this.utcOffsetMinutes) || other.utcOffsetMinutes == _this.utcOffsetMinutes)&&(identical(other.sleepStartMinutes, _this.sleepStartMinutes) || other.sleepStartMinutes == _this.sleepStartMinutes)&&(identical(other.sleepEndMinutes, _this.sleepEndMinutes) || other.sleepEndMinutes == _this.sleepEndMinutes)&&(identical(other.lastActiveAt, _this.lastActiveAt) || other.lastActiveAt == _this.lastActiveAt)&&(identical(other.inviteCode, _this.inviteCode) || other.inviteCode == _this.inviteCode)&&(identical(other.inviteExpiresAt, _this.inviteExpiresAt) || other.inviteExpiresAt == _this.inviteExpiresAt)&&(identical(other.inviteHasLetter, _this.inviteHasLetter) || other.inviteHasLetter == _this.inviteHasLetter)&&(identical(other.mood, _this.mood) || other.mood == _this.mood)&&(identical(other.moodUpdatedAt, _this.moodUpdatedAt) || other.moodUpdatedAt == _this.moodUpdatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as AppUser;
  return Object.hash(runtimeType,_this.id,_this.displayName,_this.photoUrl,_this.coupleId,_this.utcOffsetMinutes,_this.sleepStartMinutes,_this.sleepEndMinutes,_this.lastActiveAt,_this.inviteCode,_this.inviteExpiresAt,_this.inviteHasLetter,_this.mood,_this.moodUpdatedAt);
}

@override
String toString() {
  final _this = this as AppUser;
  return 'AppUser(id: ${_this.id}, displayName: ${_this.displayName}, photoUrl: ${_this.photoUrl}, coupleId: ${_this.coupleId}, utcOffsetMinutes: ${_this.utcOffsetMinutes}, sleepStartMinutes: ${_this.sleepStartMinutes}, sleepEndMinutes: ${_this.sleepEndMinutes}, lastActiveAt: ${_this.lastActiveAt}, inviteCode: ${_this.inviteCode}, inviteExpiresAt: ${_this.inviteExpiresAt}, inviteHasLetter: ${_this.inviteHasLetter}, mood: ${_this.mood}, moodUpdatedAt: ${_this.moodUpdatedAt})';
}


}

/// @nodoc
abstract mixin class $AppUserCopyWith<$Res>  {
  factory $AppUserCopyWith(AppUser value, $Res Function(AppUser) _then) = _$AppUserCopyWithImpl;
@useResult
$Res call({
 String id, String displayName, String? photoUrl, String? coupleId, int utcOffsetMinutes, int? sleepStartMinutes, int? sleepEndMinutes,@TimestampConverter() DateTime? lastActiveAt, String? inviteCode,@TimestampConverter() DateTime? inviteExpiresAt, bool inviteHasLetter, String? mood,@TimestampConverter() DateTime? moodUpdatedAt
});




}
/// @nodoc
class _$AppUserCopyWithImpl<$Res>
    implements $AppUserCopyWith<$Res> {
  _$AppUserCopyWithImpl(this._self, this._then);

  final AppUser _self;
  final $Res Function(AppUser) _then;

/// Create a copy of AppUser
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? displayName = null,Object? photoUrl = freezed,Object? coupleId = freezed,Object? utcOffsetMinutes = null,Object? sleepStartMinutes = freezed,Object? sleepEndMinutes = freezed,Object? lastActiveAt = freezed,Object? inviteCode = freezed,Object? inviteExpiresAt = freezed,Object? inviteHasLetter = null,Object? mood = freezed,Object? moodUpdatedAt = freezed,}) {
  return _then(AppUser(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,photoUrl: freezed == photoUrl ? _self.photoUrl : photoUrl // ignore: cast_nullable_to_non_nullable
as String?,coupleId: freezed == coupleId ? _self.coupleId : coupleId // ignore: cast_nullable_to_non_nullable
as String?,utcOffsetMinutes: null == utcOffsetMinutes ? _self.utcOffsetMinutes : utcOffsetMinutes // ignore: cast_nullable_to_non_nullable
as int,sleepStartMinutes: freezed == sleepStartMinutes ? _self.sleepStartMinutes : sleepStartMinutes // ignore: cast_nullable_to_non_nullable
as int?,sleepEndMinutes: freezed == sleepEndMinutes ? _self.sleepEndMinutes : sleepEndMinutes // ignore: cast_nullable_to_non_nullable
as int?,lastActiveAt: freezed == lastActiveAt ? _self.lastActiveAt : lastActiveAt // ignore: cast_nullable_to_non_nullable
as DateTime?,inviteCode: freezed == inviteCode ? _self.inviteCode : inviteCode // ignore: cast_nullable_to_non_nullable
as String?,inviteExpiresAt: freezed == inviteExpiresAt ? _self.inviteExpiresAt : inviteExpiresAt // ignore: cast_nullable_to_non_nullable
as DateTime?,inviteHasLetter: null == inviteHasLetter ? _self.inviteHasLetter : inviteHasLetter // ignore: cast_nullable_to_non_nullable
as bool,mood: freezed == mood ? _self.mood : mood // ignore: cast_nullable_to_non_nullable
as String?,moodUpdatedAt: freezed == moodUpdatedAt ? _self.moodUpdatedAt : moodUpdatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [AppUser].
extension AppUserPatterns on AppUser {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AppUser value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AppUser() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AppUser value)  $default,){
final _that = this;
switch (_that) {
case _AppUser():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AppUser value)?  $default,){
final _that = this;
switch (_that) {
case _AppUser() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String displayName,  String? photoUrl,  String? coupleId,  int utcOffsetMinutes,  int? sleepStartMinutes,  int? sleepEndMinutes, @TimestampConverter()  DateTime? lastActiveAt,  String? inviteCode, @TimestampConverter()  DateTime? inviteExpiresAt,  bool inviteHasLetter,  String? mood, @TimestampConverter()  DateTime? moodUpdatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AppUser() when $default != null:
return $default(_that.id,_that.displayName,_that.photoUrl,_that.coupleId,_that.utcOffsetMinutes,_that.sleepStartMinutes,_that.sleepEndMinutes,_that.lastActiveAt,_that.inviteCode,_that.inviteExpiresAt,_that.inviteHasLetter,_that.mood,_that.moodUpdatedAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String displayName,  String? photoUrl,  String? coupleId,  int utcOffsetMinutes,  int? sleepStartMinutes,  int? sleepEndMinutes, @TimestampConverter()  DateTime? lastActiveAt,  String? inviteCode, @TimestampConverter()  DateTime? inviteExpiresAt,  bool inviteHasLetter,  String? mood, @TimestampConverter()  DateTime? moodUpdatedAt)  $default,) {final _that = this;
switch (_that) {
case _AppUser():
return $default(_that.id,_that.displayName,_that.photoUrl,_that.coupleId,_that.utcOffsetMinutes,_that.sleepStartMinutes,_that.sleepEndMinutes,_that.lastActiveAt,_that.inviteCode,_that.inviteExpiresAt,_that.inviteHasLetter,_that.mood,_that.moodUpdatedAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String displayName,  String? photoUrl,  String? coupleId,  int utcOffsetMinutes,  int? sleepStartMinutes,  int? sleepEndMinutes, @TimestampConverter()  DateTime? lastActiveAt,  String? inviteCode, @TimestampConverter()  DateTime? inviteExpiresAt,  bool inviteHasLetter,  String? mood, @TimestampConverter()  DateTime? moodUpdatedAt)?  $default,) {final _that = this;
switch (_that) {
case _AppUser() when $default != null:
return $default(_that.id,_that.displayName,_that.photoUrl,_that.coupleId,_that.utcOffsetMinutes,_that.sleepStartMinutes,_that.sleepEndMinutes,_that.lastActiveAt,_that.inviteCode,_that.inviteExpiresAt,_that.inviteHasLetter,_that.mood,_that.moodUpdatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AppUser extends AppUser {
  const _AppUser({required this.id, this.displayName = '', this.photoUrl, this.coupleId, this.utcOffsetMinutes = 0, this.sleepStartMinutes, this.sleepEndMinutes, @TimestampConverter() this.lastActiveAt, this.inviteCode, @TimestampConverter() this.inviteExpiresAt, this.inviteHasLetter = false, this.mood, @TimestampConverter() this.moodUpdatedAt}): super._();
  factory _AppUser.fromJson(Map<String, dynamic> json) => _$AppUserFromJson(json);

@override final  String id;
@override@JsonKey() final  String displayName;
@override final  String? photoUrl;
@override final  String? coupleId;
/// Offset from UTC in minutes, refreshed on every app open (drives "their local time").
@override@JsonKey() final  int utcOffsetMinutes;
/// Sleep window in local minutes since midnight, e.g. 23:00 → 1380.
@override final  int? sleepStartMinutes;
@override final  int? sleepEndMinutes;
@override@TimestampConverter() final  DateTime? lastActiveAt;
/// The user's live invite code, if they made one and haven't paired yet (server-set).
@override final  String? inviteCode;
@override@TimestampConverter() final  DateTime? inviteExpiresAt;
@override@JsonKey() final  bool inviteHasLetter;
/// How they feel (a `Mood.key`) and when they set it. Visible to the partner.
@override final  String? mood;
@override@TimestampConverter() final  DateTime? moodUpdatedAt;

/// Create a copy of AppUser
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AppUserCopyWith<_AppUser> get copyWith => __$AppUserCopyWithImpl<_AppUser>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AppUserToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AppUser&&(identical(other.id, id) || other.id == id)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.photoUrl, photoUrl) || other.photoUrl == photoUrl)&&(identical(other.coupleId, coupleId) || other.coupleId == coupleId)&&(identical(other.utcOffsetMinutes, utcOffsetMinutes) || other.utcOffsetMinutes == utcOffsetMinutes)&&(identical(other.sleepStartMinutes, sleepStartMinutes) || other.sleepStartMinutes == sleepStartMinutes)&&(identical(other.sleepEndMinutes, sleepEndMinutes) || other.sleepEndMinutes == sleepEndMinutes)&&(identical(other.lastActiveAt, lastActiveAt) || other.lastActiveAt == lastActiveAt)&&(identical(other.inviteCode, inviteCode) || other.inviteCode == inviteCode)&&(identical(other.inviteExpiresAt, inviteExpiresAt) || other.inviteExpiresAt == inviteExpiresAt)&&(identical(other.inviteHasLetter, inviteHasLetter) || other.inviteHasLetter == inviteHasLetter)&&(identical(other.mood, mood) || other.mood == mood)&&(identical(other.moodUpdatedAt, moodUpdatedAt) || other.moodUpdatedAt == moodUpdatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,displayName,photoUrl,coupleId,utcOffsetMinutes,sleepStartMinutes,sleepEndMinutes,lastActiveAt,inviteCode,inviteExpiresAt,inviteHasLetter,mood,moodUpdatedAt);
}

@override
String toString() {
    return 'AppUser(id: $id, displayName: $displayName, photoUrl: $photoUrl, coupleId: $coupleId, utcOffsetMinutes: $utcOffsetMinutes, sleepStartMinutes: $sleepStartMinutes, sleepEndMinutes: $sleepEndMinutes, lastActiveAt: $lastActiveAt, inviteCode: $inviteCode, inviteExpiresAt: $inviteExpiresAt, inviteHasLetter: $inviteHasLetter, mood: $mood, moodUpdatedAt: $moodUpdatedAt)';
}


}

/// @nodoc
abstract mixin class _$AppUserCopyWith<$Res> implements $AppUserCopyWith<$Res> {
  factory _$AppUserCopyWith(_AppUser value, $Res Function(_AppUser) _then) = __$AppUserCopyWithImpl;
@override @useResult
$Res call({
 String id, String displayName, String? photoUrl, String? coupleId, int utcOffsetMinutes, int? sleepStartMinutes, int? sleepEndMinutes,@TimestampConverter() DateTime? lastActiveAt, String? inviteCode,@TimestampConverter() DateTime? inviteExpiresAt, bool inviteHasLetter, String? mood,@TimestampConverter() DateTime? moodUpdatedAt
});




}
/// @nodoc
class __$AppUserCopyWithImpl<$Res>
    implements _$AppUserCopyWith<$Res> {
  __$AppUserCopyWithImpl(this._self, this._then);

  final _AppUser _self;
  final $Res Function(_AppUser) _then;

/// Create a copy of AppUser
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? displayName = null,Object? photoUrl = freezed,Object? coupleId = freezed,Object? utcOffsetMinutes = null,Object? sleepStartMinutes = freezed,Object? sleepEndMinutes = freezed,Object? lastActiveAt = freezed,Object? inviteCode = freezed,Object? inviteExpiresAt = freezed,Object? inviteHasLetter = null,Object? mood = freezed,Object? moodUpdatedAt = freezed,}) {
  return _then(_AppUser(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,photoUrl: freezed == photoUrl ? _self.photoUrl : photoUrl // ignore: cast_nullable_to_non_nullable
as String?,coupleId: freezed == coupleId ? _self.coupleId : coupleId // ignore: cast_nullable_to_non_nullable
as String?,utcOffsetMinutes: null == utcOffsetMinutes ? _self.utcOffsetMinutes : utcOffsetMinutes // ignore: cast_nullable_to_non_nullable
as int,sleepStartMinutes: freezed == sleepStartMinutes ? _self.sleepStartMinutes : sleepStartMinutes // ignore: cast_nullable_to_non_nullable
as int?,sleepEndMinutes: freezed == sleepEndMinutes ? _self.sleepEndMinutes : sleepEndMinutes // ignore: cast_nullable_to_non_nullable
as int?,lastActiveAt: freezed == lastActiveAt ? _self.lastActiveAt : lastActiveAt // ignore: cast_nullable_to_non_nullable
as DateTime?,inviteCode: freezed == inviteCode ? _self.inviteCode : inviteCode // ignore: cast_nullable_to_non_nullable
as String?,inviteExpiresAt: freezed == inviteExpiresAt ? _self.inviteExpiresAt : inviteExpiresAt // ignore: cast_nullable_to_non_nullable
as DateTime?,inviteHasLetter: null == inviteHasLetter ? _self.inviteHasLetter : inviteHasLetter // ignore: cast_nullable_to_non_nullable
as bool,mood: freezed == mood ? _self.mood : mood // ignore: cast_nullable_to_non_nullable
as String?,moodUpdatedAt: freezed == moodUpdatedAt ? _self.moodUpdatedAt : moodUpdatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
