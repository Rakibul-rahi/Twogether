// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'doodle.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Doodle {

 String get id; String get authorId; String get mediaUrl; String get mediaPath; String? get caption;@TimestampConverter() DateTime? get createdAt;
/// Create a copy of Doodle
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DoodleCopyWith<Doodle> get copyWith => _$DoodleCopyWithImpl<Doodle>(this as Doodle, _$identity);

  /// Serializes this Doodle to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Doodle;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Doodle&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.authorId, _this.authorId) || other.authorId == _this.authorId)&&(identical(other.mediaUrl, _this.mediaUrl) || other.mediaUrl == _this.mediaUrl)&&(identical(other.mediaPath, _this.mediaPath) || other.mediaPath == _this.mediaPath)&&(identical(other.caption, _this.caption) || other.caption == _this.caption)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Doodle;
  return Object.hash(runtimeType,_this.id,_this.authorId,_this.mediaUrl,_this.mediaPath,_this.caption,_this.createdAt);
}

@override
String toString() {
  final _this = this as Doodle;
  return 'Doodle(id: ${_this.id}, authorId: ${_this.authorId}, mediaUrl: ${_this.mediaUrl}, mediaPath: ${_this.mediaPath}, caption: ${_this.caption}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $DoodleCopyWith<$Res>  {
  factory $DoodleCopyWith(Doodle value, $Res Function(Doodle) _then) = _$DoodleCopyWithImpl;
@useResult
$Res call({
 String id, String authorId, String mediaUrl, String mediaPath, String? caption,@TimestampConverter() DateTime? createdAt
});




}
/// @nodoc
class _$DoodleCopyWithImpl<$Res>
    implements $DoodleCopyWith<$Res> {
  _$DoodleCopyWithImpl(this._self, this._then);

  final Doodle _self;
  final $Res Function(Doodle) _then;

/// Create a copy of Doodle
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? authorId = null,Object? mediaUrl = null,Object? mediaPath = null,Object? caption = freezed,Object? createdAt = freezed,}) {
  return _then(Doodle(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorId: null == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: null == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String,mediaPath: null == mediaPath ? _self.mediaPath : mediaPath // ignore: cast_nullable_to_non_nullable
as String,caption: freezed == caption ? _self.caption : caption // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [Doodle].
extension DoodlePatterns on Doodle {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Doodle value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Doodle() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Doodle value)  $default,){
final _that = this;
switch (_that) {
case _Doodle():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Doodle value)?  $default,){
final _that = this;
switch (_that) {
case _Doodle() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String authorId,  String mediaUrl,  String mediaPath,  String? caption, @TimestampConverter()  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Doodle() when $default != null:
return $default(_that.id,_that.authorId,_that.mediaUrl,_that.mediaPath,_that.caption,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String authorId,  String mediaUrl,  String mediaPath,  String? caption, @TimestampConverter()  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _Doodle():
return $default(_that.id,_that.authorId,_that.mediaUrl,_that.mediaPath,_that.caption,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String authorId,  String mediaUrl,  String mediaPath,  String? caption, @TimestampConverter()  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _Doodle() when $default != null:
return $default(_that.id,_that.authorId,_that.mediaUrl,_that.mediaPath,_that.caption,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Doodle implements Doodle {
  const _Doodle({required this.id, required this.authorId, required this.mediaUrl, this.mediaPath = '', this.caption, @TimestampConverter() this.createdAt});
  factory _Doodle.fromJson(Map<String, dynamic> json) => _$DoodleFromJson(json);

@override final  String id;
@override final  String authorId;
@override final  String mediaUrl;
@override@JsonKey() final  String mediaPath;
@override final  String? caption;
@override@TimestampConverter() final  DateTime? createdAt;

/// Create a copy of Doodle
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DoodleCopyWith<_Doodle> get copyWith => __$DoodleCopyWithImpl<_Doodle>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DoodleToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Doodle&&(identical(other.id, id) || other.id == id)&&(identical(other.authorId, authorId) || other.authorId == authorId)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl)&&(identical(other.mediaPath, mediaPath) || other.mediaPath == mediaPath)&&(identical(other.caption, caption) || other.caption == caption)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,authorId,mediaUrl,mediaPath,caption,createdAt);
}

@override
String toString() {
    return 'Doodle(id: $id, authorId: $authorId, mediaUrl: $mediaUrl, mediaPath: $mediaPath, caption: $caption, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$DoodleCopyWith<$Res> implements $DoodleCopyWith<$Res> {
  factory _$DoodleCopyWith(_Doodle value, $Res Function(_Doodle) _then) = __$DoodleCopyWithImpl;
@override @useResult
$Res call({
 String id, String authorId, String mediaUrl, String mediaPath, String? caption,@TimestampConverter() DateTime? createdAt
});




}
/// @nodoc
class __$DoodleCopyWithImpl<$Res>
    implements _$DoodleCopyWith<$Res> {
  __$DoodleCopyWithImpl(this._self, this._then);

  final _Doodle _self;
  final $Res Function(_Doodle) _then;

/// Create a copy of Doodle
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? authorId = null,Object? mediaUrl = null,Object? mediaPath = null,Object? caption = freezed,Object? createdAt = freezed,}) {
  return _then(_Doodle(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorId: null == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: null == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String,mediaPath: null == mediaPath ? _self.mediaPath : mediaPath // ignore: cast_nullable_to_non_nullable
as String,caption: freezed == caption ? _self.caption : caption // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
