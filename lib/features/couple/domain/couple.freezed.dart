// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'couple.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Couple {

 String get id; List<String> get members; String get status;@TimestampConverter() DateTime? get createdAt;@TimestampConverter() DateTime? get relationshipStart;@TimestampConverter() DateTime? get nextVisitAt;
/// Create a copy of Couple
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CoupleCopyWith<Couple> get copyWith => _$CoupleCopyWithImpl<Couple>(this as Couple, _$identity);

  /// Serializes this Couple to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Couple;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Couple&&(identical(other.id, _this.id) || other.id == _this.id)&&const DeepCollectionEquality().equals(other.members, _this.members)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.relationshipStart, _this.relationshipStart) || other.relationshipStart == _this.relationshipStart)&&(identical(other.nextVisitAt, _this.nextVisitAt) || other.nextVisitAt == _this.nextVisitAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Couple;
  return Object.hash(runtimeType,_this.id,const DeepCollectionEquality().hash(_this.members),_this.status,_this.createdAt,_this.relationshipStart,_this.nextVisitAt);
}

@override
String toString() {
  final _this = this as Couple;
  return 'Couple(id: ${_this.id}, members: ${_this.members}, status: ${_this.status}, createdAt: ${_this.createdAt}, relationshipStart: ${_this.relationshipStart}, nextVisitAt: ${_this.nextVisitAt})';
}


}

/// @nodoc
abstract mixin class $CoupleCopyWith<$Res>  {
  factory $CoupleCopyWith(Couple value, $Res Function(Couple) _then) = _$CoupleCopyWithImpl;
@useResult
$Res call({
 String id, List<String> members, String status,@TimestampConverter() DateTime? createdAt,@TimestampConverter() DateTime? relationshipStart,@TimestampConverter() DateTime? nextVisitAt
});




}
/// @nodoc
class _$CoupleCopyWithImpl<$Res>
    implements $CoupleCopyWith<$Res> {
  _$CoupleCopyWithImpl(this._self, this._then);

  final Couple _self;
  final $Res Function(Couple) _then;

/// Create a copy of Couple
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? members = null,Object? status = null,Object? createdAt = freezed,Object? relationshipStart = freezed,Object? nextVisitAt = freezed,}) {
  return _then(Couple(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,members: null == members ? _self.members : members // ignore: cast_nullable_to_non_nullable
as List<String>,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,relationshipStart: freezed == relationshipStart ? _self.relationshipStart : relationshipStart // ignore: cast_nullable_to_non_nullable
as DateTime?,nextVisitAt: freezed == nextVisitAt ? _self.nextVisitAt : nextVisitAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [Couple].
extension CouplePatterns on Couple {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Couple value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Couple() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Couple value)  $default,){
final _that = this;
switch (_that) {
case _Couple():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Couple value)?  $default,){
final _that = this;
switch (_that) {
case _Couple() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  List<String> members,  String status, @TimestampConverter()  DateTime? createdAt, @TimestampConverter()  DateTime? relationshipStart, @TimestampConverter()  DateTime? nextVisitAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Couple() when $default != null:
return $default(_that.id,_that.members,_that.status,_that.createdAt,_that.relationshipStart,_that.nextVisitAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  List<String> members,  String status, @TimestampConverter()  DateTime? createdAt, @TimestampConverter()  DateTime? relationshipStart, @TimestampConverter()  DateTime? nextVisitAt)  $default,) {final _that = this;
switch (_that) {
case _Couple():
return $default(_that.id,_that.members,_that.status,_that.createdAt,_that.relationshipStart,_that.nextVisitAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  List<String> members,  String status, @TimestampConverter()  DateTime? createdAt, @TimestampConverter()  DateTime? relationshipStart, @TimestampConverter()  DateTime? nextVisitAt)?  $default,) {final _that = this;
switch (_that) {
case _Couple() when $default != null:
return $default(_that.id,_that.members,_that.status,_that.createdAt,_that.relationshipStart,_that.nextVisitAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Couple extends Couple {
  const _Couple({required this.id,  List<String> members = const <String>[], this.status = 'active', @TimestampConverter() this.createdAt, @TimestampConverter() this.relationshipStart, @TimestampConverter() this.nextVisitAt}): _members = members,super._();
  factory _Couple.fromJson(Map<String, dynamic> json) => _$CoupleFromJson(json);

@override final  String id;
 final  List<String> _members;
@override@JsonKey() List<String> get members {
  if (_members is EqualUnmodifiableListView) return _members;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_members);
}

@override@JsonKey() final  String status;
@override@TimestampConverter() final  DateTime? createdAt;
@override@TimestampConverter() final  DateTime? relationshipStart;
@override@TimestampConverter() final  DateTime? nextVisitAt;

/// Create a copy of Couple
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CoupleCopyWith<_Couple> get copyWith => __$CoupleCopyWithImpl<_Couple>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CoupleToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Couple&&(identical(other.id, id) || other.id == id)&&const DeepCollectionEquality().equals(other.members, _members)&&(identical(other.status, status) || other.status == status)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.relationshipStart, relationshipStart) || other.relationshipStart == relationshipStart)&&(identical(other.nextVisitAt, nextVisitAt) || other.nextVisitAt == nextVisitAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,const DeepCollectionEquality().hash(_members),status,createdAt,relationshipStart,nextVisitAt);
}

@override
String toString() {
    return 'Couple(id: $id, members: $members, status: $status, createdAt: $createdAt, relationshipStart: $relationshipStart, nextVisitAt: $nextVisitAt)';
}


}

/// @nodoc
abstract mixin class _$CoupleCopyWith<$Res> implements $CoupleCopyWith<$Res> {
  factory _$CoupleCopyWith(_Couple value, $Res Function(_Couple) _then) = __$CoupleCopyWithImpl;
@override @useResult
$Res call({
 String id, List<String> members, String status,@TimestampConverter() DateTime? createdAt,@TimestampConverter() DateTime? relationshipStart,@TimestampConverter() DateTime? nextVisitAt
});




}
/// @nodoc
class __$CoupleCopyWithImpl<$Res>
    implements _$CoupleCopyWith<$Res> {
  __$CoupleCopyWithImpl(this._self, this._then);

  final _Couple _self;
  final $Res Function(_Couple) _then;

/// Create a copy of Couple
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? members = null,Object? status = null,Object? createdAt = freezed,Object? relationshipStart = freezed,Object? nextVisitAt = freezed,}) {
  return _then(_Couple(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,members: null == members ? _self._members : members // ignore: cast_nullable_to_non_nullable
as List<String>,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,relationshipStart: freezed == relationshipStart ? _self.relationshipStart : relationshipStart // ignore: cast_nullable_to_non_nullable
as DateTime?,nextVisitAt: freezed == nextVisitAt ? _self.nextVisitAt : nextVisitAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
