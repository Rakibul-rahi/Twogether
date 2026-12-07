// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'moment.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Moment {

 String get id; String get authorId; MomentType get type; String get storagePath; String get mediaUrl; String? get caption;/// Author's local day (yyyy-MM-dd) and minute of day, so "Our Day" can line both days up.
 String get localDateKey; int get localMinutes; Map<String, String> get reactions;@TimestampConverter() DateTime? get createdAt;
/// Create a copy of Moment
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MomentCopyWith<Moment> get copyWith => _$MomentCopyWithImpl<Moment>(this as Moment, _$identity);

  /// Serializes this Moment to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Moment;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Moment&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.authorId, _this.authorId) || other.authorId == _this.authorId)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.storagePath, _this.storagePath) || other.storagePath == _this.storagePath)&&(identical(other.mediaUrl, _this.mediaUrl) || other.mediaUrl == _this.mediaUrl)&&(identical(other.caption, _this.caption) || other.caption == _this.caption)&&(identical(other.localDateKey, _this.localDateKey) || other.localDateKey == _this.localDateKey)&&(identical(other.localMinutes, _this.localMinutes) || other.localMinutes == _this.localMinutes)&&const DeepCollectionEquality().equals(other.reactions, _this.reactions)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Moment;
  return Object.hash(runtimeType,_this.id,_this.authorId,_this.type,_this.storagePath,_this.mediaUrl,_this.caption,_this.localDateKey,_this.localMinutes,const DeepCollectionEquality().hash(_this.reactions),_this.createdAt);
}

@override
String toString() {
  final _this = this as Moment;
  return 'Moment(id: ${_this.id}, authorId: ${_this.authorId}, type: ${_this.type}, storagePath: ${_this.storagePath}, mediaUrl: ${_this.mediaUrl}, caption: ${_this.caption}, localDateKey: ${_this.localDateKey}, localMinutes: ${_this.localMinutes}, reactions: ${_this.reactions}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $MomentCopyWith<$Res>  {
  factory $MomentCopyWith(Moment value, $Res Function(Moment) _then) = _$MomentCopyWithImpl;
@useResult
$Res call({
 String id, String authorId, MomentType type, String storagePath, String mediaUrl, String? caption, String localDateKey, int localMinutes, Map<String, String> reactions,@TimestampConverter() DateTime? createdAt
});




}
/// @nodoc
class _$MomentCopyWithImpl<$Res>
    implements $MomentCopyWith<$Res> {
  _$MomentCopyWithImpl(this._self, this._then);

  final Moment _self;
  final $Res Function(Moment) _then;

/// Create a copy of Moment
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? authorId = null,Object? type = null,Object? storagePath = null,Object? mediaUrl = null,Object? caption = freezed,Object? localDateKey = null,Object? localMinutes = null,Object? reactions = null,Object? createdAt = freezed,}) {
  return _then(Moment(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorId: null == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as MomentType,storagePath: null == storagePath ? _self.storagePath : storagePath // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: null == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String,caption: freezed == caption ? _self.caption : caption // ignore: cast_nullable_to_non_nullable
as String?,localDateKey: null == localDateKey ? _self.localDateKey : localDateKey // ignore: cast_nullable_to_non_nullable
as String,localMinutes: null == localMinutes ? _self.localMinutes : localMinutes // ignore: cast_nullable_to_non_nullable
as int,reactions: null == reactions ? _self.reactions : reactions // ignore: cast_nullable_to_non_nullable
as Map<String, String>,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [Moment].
extension MomentPatterns on Moment {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Moment value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Moment() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Moment value)  $default,){
final _that = this;
switch (_that) {
case _Moment():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Moment value)?  $default,){
final _that = this;
switch (_that) {
case _Moment() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String authorId,  MomentType type,  String storagePath,  String mediaUrl,  String? caption,  String localDateKey,  int localMinutes,  Map<String, String> reactions, @TimestampConverter()  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Moment() when $default != null:
return $default(_that.id,_that.authorId,_that.type,_that.storagePath,_that.mediaUrl,_that.caption,_that.localDateKey,_that.localMinutes,_that.reactions,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String authorId,  MomentType type,  String storagePath,  String mediaUrl,  String? caption,  String localDateKey,  int localMinutes,  Map<String, String> reactions, @TimestampConverter()  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _Moment():
return $default(_that.id,_that.authorId,_that.type,_that.storagePath,_that.mediaUrl,_that.caption,_that.localDateKey,_that.localMinutes,_that.reactions,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String authorId,  MomentType type,  String storagePath,  String mediaUrl,  String? caption,  String localDateKey,  int localMinutes,  Map<String, String> reactions, @TimestampConverter()  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _Moment() when $default != null:
return $default(_that.id,_that.authorId,_that.type,_that.storagePath,_that.mediaUrl,_that.caption,_that.localDateKey,_that.localMinutes,_that.reactions,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Moment implements Moment {
  const _Moment({required this.id, required this.authorId, required this.type, required this.storagePath, required this.mediaUrl, this.caption, required this.localDateKey, required this.localMinutes,  Map<String, String> reactions = const <String, String>{}, @TimestampConverter() this.createdAt}): _reactions = reactions;
  factory _Moment.fromJson(Map<String, dynamic> json) => _$MomentFromJson(json);

@override final  String id;
@override final  String authorId;
@override final  MomentType type;
@override final  String storagePath;
@override final  String mediaUrl;
@override final  String? caption;
/// Author's local day (yyyy-MM-dd) and minute of day, so "Our Day" can line both days up.
@override final  String localDateKey;
@override final  int localMinutes;
 final  Map<String, String> _reactions;
@override@JsonKey() Map<String, String> get reactions {
  if (_reactions is EqualUnmodifiableMapView) return _reactions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_reactions);
}

@override@TimestampConverter() final  DateTime? createdAt;

/// Create a copy of Moment
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MomentCopyWith<_Moment> get copyWith => __$MomentCopyWithImpl<_Moment>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MomentToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Moment&&(identical(other.id, id) || other.id == id)&&(identical(other.authorId, authorId) || other.authorId == authorId)&&(identical(other.type, type) || other.type == type)&&(identical(other.storagePath, storagePath) || other.storagePath == storagePath)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl)&&(identical(other.caption, caption) || other.caption == caption)&&(identical(other.localDateKey, localDateKey) || other.localDateKey == localDateKey)&&(identical(other.localMinutes, localMinutes) || other.localMinutes == localMinutes)&&const DeepCollectionEquality().equals(other.reactions, _reactions)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,authorId,type,storagePath,mediaUrl,caption,localDateKey,localMinutes,const DeepCollectionEquality().hash(_reactions),createdAt);
}

@override
String toString() {
    return 'Moment(id: $id, authorId: $authorId, type: $type, storagePath: $storagePath, mediaUrl: $mediaUrl, caption: $caption, localDateKey: $localDateKey, localMinutes: $localMinutes, reactions: $reactions, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$MomentCopyWith<$Res> implements $MomentCopyWith<$Res> {
  factory _$MomentCopyWith(_Moment value, $Res Function(_Moment) _then) = __$MomentCopyWithImpl;
@override @useResult
$Res call({
 String id, String authorId, MomentType type, String storagePath, String mediaUrl, String? caption, String localDateKey, int localMinutes, Map<String, String> reactions,@TimestampConverter() DateTime? createdAt
});




}
/// @nodoc
class __$MomentCopyWithImpl<$Res>
    implements _$MomentCopyWith<$Res> {
  __$MomentCopyWithImpl(this._self, this._then);

  final _Moment _self;
  final $Res Function(_Moment) _then;

/// Create a copy of Moment
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? authorId = null,Object? type = null,Object? storagePath = null,Object? mediaUrl = null,Object? caption = freezed,Object? localDateKey = null,Object? localMinutes = null,Object? reactions = null,Object? createdAt = freezed,}) {
  return _then(_Moment(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorId: null == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as MomentType,storagePath: null == storagePath ? _self.storagePath : storagePath // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: null == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String,caption: freezed == caption ? _self.caption : caption // ignore: cast_nullable_to_non_nullable
as String?,localDateKey: null == localDateKey ? _self.localDateKey : localDateKey // ignore: cast_nullable_to_non_nullable
as String,localMinutes: null == localMinutes ? _self.localMinutes : localMinutes // ignore: cast_nullable_to_non_nullable
as int,reactions: null == reactions ? _self._reactions : reactions // ignore: cast_nullable_to_non_nullable
as Map<String, String>,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
