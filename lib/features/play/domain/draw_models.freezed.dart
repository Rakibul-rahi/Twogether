// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'draw_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$DrawRound {

 String get id; String get drawerId;@JsonKey(unknownEnumValue: DrawRoundStatus.unknown) DrawRoundStatus get status;/// Server time the round began; null for a moment on the phone that just created it.
@TimestampConverter() DateTime? get startedAt;@TimestampConverter() DateTime? get solvedAt;@TimestampConverter() DateTime? get endedAt;
/// Create a copy of DrawRound
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DrawRoundCopyWith<DrawRound> get copyWith => _$DrawRoundCopyWithImpl<DrawRound>(this as DrawRound, _$identity);

  /// Serializes this DrawRound to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as DrawRound;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DrawRound&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.drawerId, _this.drawerId) || other.drawerId == _this.drawerId)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.startedAt, _this.startedAt) || other.startedAt == _this.startedAt)&&(identical(other.solvedAt, _this.solvedAt) || other.solvedAt == _this.solvedAt)&&(identical(other.endedAt, _this.endedAt) || other.endedAt == _this.endedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as DrawRound;
  return Object.hash(runtimeType,_this.id,_this.drawerId,_this.status,_this.startedAt,_this.solvedAt,_this.endedAt);
}

@override
String toString() {
  final _this = this as DrawRound;
  return 'DrawRound(id: ${_this.id}, drawerId: ${_this.drawerId}, status: ${_this.status}, startedAt: ${_this.startedAt}, solvedAt: ${_this.solvedAt}, endedAt: ${_this.endedAt})';
}


}

/// @nodoc
abstract mixin class $DrawRoundCopyWith<$Res>  {
  factory $DrawRoundCopyWith(DrawRound value, $Res Function(DrawRound) _then) = _$DrawRoundCopyWithImpl;
@useResult
$Res call({
 String id, String drawerId,@JsonKey(unknownEnumValue: DrawRoundStatus.unknown) DrawRoundStatus status,@TimestampConverter() DateTime? startedAt,@TimestampConverter() DateTime? solvedAt,@TimestampConverter() DateTime? endedAt
});




}
/// @nodoc
class _$DrawRoundCopyWithImpl<$Res>
    implements $DrawRoundCopyWith<$Res> {
  _$DrawRoundCopyWithImpl(this._self, this._then);

  final DrawRound _self;
  final $Res Function(DrawRound) _then;

/// Create a copy of DrawRound
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? drawerId = null,Object? status = null,Object? startedAt = freezed,Object? solvedAt = freezed,Object? endedAt = freezed,}) {
  return _then(DrawRound(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,drawerId: null == drawerId ? _self.drawerId : drawerId // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as DrawRoundStatus,startedAt: freezed == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,solvedAt: freezed == solvedAt ? _self.solvedAt : solvedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,endedAt: freezed == endedAt ? _self.endedAt : endedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [DrawRound].
extension DrawRoundPatterns on DrawRound {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DrawRound value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DrawRound() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DrawRound value)  $default,){
final _that = this;
switch (_that) {
case _DrawRound():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DrawRound value)?  $default,){
final _that = this;
switch (_that) {
case _DrawRound() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String drawerId, @JsonKey(unknownEnumValue: DrawRoundStatus.unknown)  DrawRoundStatus status, @TimestampConverter()  DateTime? startedAt, @TimestampConverter()  DateTime? solvedAt, @TimestampConverter()  DateTime? endedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DrawRound() when $default != null:
return $default(_that.id,_that.drawerId,_that.status,_that.startedAt,_that.solvedAt,_that.endedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String drawerId, @JsonKey(unknownEnumValue: DrawRoundStatus.unknown)  DrawRoundStatus status, @TimestampConverter()  DateTime? startedAt, @TimestampConverter()  DateTime? solvedAt, @TimestampConverter()  DateTime? endedAt)  $default,) {final _that = this;
switch (_that) {
case _DrawRound():
return $default(_that.id,_that.drawerId,_that.status,_that.startedAt,_that.solvedAt,_that.endedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String drawerId, @JsonKey(unknownEnumValue: DrawRoundStatus.unknown)  DrawRoundStatus status, @TimestampConverter()  DateTime? startedAt, @TimestampConverter()  DateTime? solvedAt, @TimestampConverter()  DateTime? endedAt)?  $default,) {final _that = this;
switch (_that) {
case _DrawRound() when $default != null:
return $default(_that.id,_that.drawerId,_that.status,_that.startedAt,_that.solvedAt,_that.endedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _DrawRound extends DrawRound {
  const _DrawRound({required this.id, required this.drawerId, @JsonKey(unknownEnumValue: DrawRoundStatus.unknown) this.status = DrawRoundStatus.drawing, @TimestampConverter() this.startedAt, @TimestampConverter() this.solvedAt, @TimestampConverter() this.endedAt}): super._();
  factory _DrawRound.fromJson(Map<String, dynamic> json) => _$DrawRoundFromJson(json);

@override final  String id;
@override final  String drawerId;
@override@JsonKey(unknownEnumValue: DrawRoundStatus.unknown) final  DrawRoundStatus status;
/// Server time the round began; null for a moment on the phone that just created it.
@override@TimestampConverter() final  DateTime? startedAt;
@override@TimestampConverter() final  DateTime? solvedAt;
@override@TimestampConverter() final  DateTime? endedAt;

/// Create a copy of DrawRound
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DrawRoundCopyWith<_DrawRound> get copyWith => __$DrawRoundCopyWithImpl<_DrawRound>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DrawRoundToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DrawRound&&(identical(other.id, id) || other.id == id)&&(identical(other.drawerId, drawerId) || other.drawerId == drawerId)&&(identical(other.status, status) || other.status == status)&&(identical(other.startedAt, startedAt) || other.startedAt == startedAt)&&(identical(other.solvedAt, solvedAt) || other.solvedAt == solvedAt)&&(identical(other.endedAt, endedAt) || other.endedAt == endedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,drawerId,status,startedAt,solvedAt,endedAt);
}

@override
String toString() {
    return 'DrawRound(id: $id, drawerId: $drawerId, status: $status, startedAt: $startedAt, solvedAt: $solvedAt, endedAt: $endedAt)';
}


}

/// @nodoc
abstract mixin class _$DrawRoundCopyWith<$Res> implements $DrawRoundCopyWith<$Res> {
  factory _$DrawRoundCopyWith(_DrawRound value, $Res Function(_DrawRound) _then) = __$DrawRoundCopyWithImpl;
@override @useResult
$Res call({
 String id, String drawerId,@JsonKey(unknownEnumValue: DrawRoundStatus.unknown) DrawRoundStatus status,@TimestampConverter() DateTime? startedAt,@TimestampConverter() DateTime? solvedAt,@TimestampConverter() DateTime? endedAt
});




}
/// @nodoc
class __$DrawRoundCopyWithImpl<$Res>
    implements _$DrawRoundCopyWith<$Res> {
  __$DrawRoundCopyWithImpl(this._self, this._then);

  final _DrawRound _self;
  final $Res Function(_DrawRound) _then;

/// Create a copy of DrawRound
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? drawerId = null,Object? status = null,Object? startedAt = freezed,Object? solvedAt = freezed,Object? endedAt = freezed,}) {
  return _then(_DrawRound(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,drawerId: null == drawerId ? _self.drawerId : drawerId // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as DrawRoundStatus,startedAt: freezed == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,solvedAt: freezed == solvedAt ? _self.solvedAt : solvedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,endedAt: freezed == endedAt ? _self.endedAt : endedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}


/// @nodoc
mixin _$DrawStroke {

 String get id; int get n; int get c; int get w; List<int> get pts;
/// Create a copy of DrawStroke
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DrawStrokeCopyWith<DrawStroke> get copyWith => _$DrawStrokeCopyWithImpl<DrawStroke>(this as DrawStroke, _$identity);

  /// Serializes this DrawStroke to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as DrawStroke;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DrawStroke&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.n, _this.n) || other.n == _this.n)&&(identical(other.c, _this.c) || other.c == _this.c)&&(identical(other.w, _this.w) || other.w == _this.w)&&const DeepCollectionEquality().equals(other.pts, _this.pts));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as DrawStroke;
  return Object.hash(runtimeType,_this.id,_this.n,_this.c,_this.w,const DeepCollectionEquality().hash(_this.pts));
}

@override
String toString() {
  final _this = this as DrawStroke;
  return 'DrawStroke(id: ${_this.id}, n: ${_this.n}, c: ${_this.c}, w: ${_this.w}, pts: ${_this.pts})';
}


}

/// @nodoc
abstract mixin class $DrawStrokeCopyWith<$Res>  {
  factory $DrawStrokeCopyWith(DrawStroke value, $Res Function(DrawStroke) _then) = _$DrawStrokeCopyWithImpl;
@useResult
$Res call({
 String id, int n, int c, int w, List<int> pts
});




}
/// @nodoc
class _$DrawStrokeCopyWithImpl<$Res>
    implements $DrawStrokeCopyWith<$Res> {
  _$DrawStrokeCopyWithImpl(this._self, this._then);

  final DrawStroke _self;
  final $Res Function(DrawStroke) _then;

/// Create a copy of DrawStroke
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? n = null,Object? c = null,Object? w = null,Object? pts = null,}) {
  return _then(DrawStroke(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,n: null == n ? _self.n : n // ignore: cast_nullable_to_non_nullable
as int,c: null == c ? _self.c : c // ignore: cast_nullable_to_non_nullable
as int,w: null == w ? _self.w : w // ignore: cast_nullable_to_non_nullable
as int,pts: null == pts ? _self.pts : pts // ignore: cast_nullable_to_non_nullable
as List<int>,
  ));
}

}


/// Adds pattern-matching-related methods to [DrawStroke].
extension DrawStrokePatterns on DrawStroke {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DrawStroke value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DrawStroke() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DrawStroke value)  $default,){
final _that = this;
switch (_that) {
case _DrawStroke():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DrawStroke value)?  $default,){
final _that = this;
switch (_that) {
case _DrawStroke() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  int n,  int c,  int w,  List<int> pts)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DrawStroke() when $default != null:
return $default(_that.id,_that.n,_that.c,_that.w,_that.pts);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  int n,  int c,  int w,  List<int> pts)  $default,) {final _that = this;
switch (_that) {
case _DrawStroke():
return $default(_that.id,_that.n,_that.c,_that.w,_that.pts);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  int n,  int c,  int w,  List<int> pts)?  $default,) {final _that = this;
switch (_that) {
case _DrawStroke() when $default != null:
return $default(_that.id,_that.n,_that.c,_that.w,_that.pts);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _DrawStroke implements DrawStroke {
  const _DrawStroke({required this.id, this.n = 0, this.c = 0, this.w = 1,  List<int> pts = const <int>[]}): _pts = pts;
  factory _DrawStroke.fromJson(Map<String, dynamic> json) => _$DrawStrokeFromJson(json);

@override final  String id;
@override@JsonKey() final  int n;
@override@JsonKey() final  int c;
@override@JsonKey() final  int w;
 final  List<int> _pts;
@override@JsonKey() List<int> get pts {
  if (_pts is EqualUnmodifiableListView) return _pts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_pts);
}


/// Create a copy of DrawStroke
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DrawStrokeCopyWith<_DrawStroke> get copyWith => __$DrawStrokeCopyWithImpl<_DrawStroke>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DrawStrokeToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DrawStroke&&(identical(other.id, id) || other.id == id)&&(identical(other.n, n) || other.n == n)&&(identical(other.c, c) || other.c == c)&&(identical(other.w, w) || other.w == w)&&const DeepCollectionEquality().equals(other.pts, _pts));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,n,c,w,const DeepCollectionEquality().hash(_pts));
}

@override
String toString() {
    return 'DrawStroke(id: $id, n: $n, c: $c, w: $w, pts: $pts)';
}


}

/// @nodoc
abstract mixin class _$DrawStrokeCopyWith<$Res> implements $DrawStrokeCopyWith<$Res> {
  factory _$DrawStrokeCopyWith(_DrawStroke value, $Res Function(_DrawStroke) _then) = __$DrawStrokeCopyWithImpl;
@override @useResult
$Res call({
 String id, int n, int c, int w, List<int> pts
});




}
/// @nodoc
class __$DrawStrokeCopyWithImpl<$Res>
    implements _$DrawStrokeCopyWith<$Res> {
  __$DrawStrokeCopyWithImpl(this._self, this._then);

  final _DrawStroke _self;
  final $Res Function(_DrawStroke) _then;

/// Create a copy of DrawStroke
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? n = null,Object? c = null,Object? w = null,Object? pts = null,}) {
  return _then(_DrawStroke(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,n: null == n ? _self.n : n // ignore: cast_nullable_to_non_nullable
as int,c: null == c ? _self.c : c // ignore: cast_nullable_to_non_nullable
as int,w: null == w ? _self.w : w // ignore: cast_nullable_to_non_nullable
as int,pts: null == pts ? _self._pts : pts // ignore: cast_nullable_to_non_nullable
as List<int>,
  ));
}


}


/// @nodoc
mixin _$DrawGuess {

 String get id; String get authorId; String get text;@TimestampConverter() DateTime? get createdAt;
/// Create a copy of DrawGuess
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DrawGuessCopyWith<DrawGuess> get copyWith => _$DrawGuessCopyWithImpl<DrawGuess>(this as DrawGuess, _$identity);

  /// Serializes this DrawGuess to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as DrawGuess;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DrawGuess&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.authorId, _this.authorId) || other.authorId == _this.authorId)&&(identical(other.text, _this.text) || other.text == _this.text)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as DrawGuess;
  return Object.hash(runtimeType,_this.id,_this.authorId,_this.text,_this.createdAt);
}

@override
String toString() {
  final _this = this as DrawGuess;
  return 'DrawGuess(id: ${_this.id}, authorId: ${_this.authorId}, text: ${_this.text}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $DrawGuessCopyWith<$Res>  {
  factory $DrawGuessCopyWith(DrawGuess value, $Res Function(DrawGuess) _then) = _$DrawGuessCopyWithImpl;
@useResult
$Res call({
 String id, String authorId, String text,@TimestampConverter() DateTime? createdAt
});




}
/// @nodoc
class _$DrawGuessCopyWithImpl<$Res>
    implements $DrawGuessCopyWith<$Res> {
  _$DrawGuessCopyWithImpl(this._self, this._then);

  final DrawGuess _self;
  final $Res Function(DrawGuess) _then;

/// Create a copy of DrawGuess
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? authorId = null,Object? text = null,Object? createdAt = freezed,}) {
  return _then(DrawGuess(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorId: null == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [DrawGuess].
extension DrawGuessPatterns on DrawGuess {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DrawGuess value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DrawGuess() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DrawGuess value)  $default,){
final _that = this;
switch (_that) {
case _DrawGuess():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DrawGuess value)?  $default,){
final _that = this;
switch (_that) {
case _DrawGuess() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String authorId,  String text, @TimestampConverter()  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DrawGuess() when $default != null:
return $default(_that.id,_that.authorId,_that.text,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String authorId,  String text, @TimestampConverter()  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _DrawGuess():
return $default(_that.id,_that.authorId,_that.text,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String authorId,  String text, @TimestampConverter()  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _DrawGuess() when $default != null:
return $default(_that.id,_that.authorId,_that.text,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _DrawGuess implements DrawGuess {
  const _DrawGuess({required this.id, required this.authorId, required this.text, @TimestampConverter() this.createdAt});
  factory _DrawGuess.fromJson(Map<String, dynamic> json) => _$DrawGuessFromJson(json);

@override final  String id;
@override final  String authorId;
@override final  String text;
@override@TimestampConverter() final  DateTime? createdAt;

/// Create a copy of DrawGuess
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DrawGuessCopyWith<_DrawGuess> get copyWith => __$DrawGuessCopyWithImpl<_DrawGuess>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DrawGuessToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DrawGuess&&(identical(other.id, id) || other.id == id)&&(identical(other.authorId, authorId) || other.authorId == authorId)&&(identical(other.text, text) || other.text == text)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,authorId,text,createdAt);
}

@override
String toString() {
    return 'DrawGuess(id: $id, authorId: $authorId, text: $text, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$DrawGuessCopyWith<$Res> implements $DrawGuessCopyWith<$Res> {
  factory _$DrawGuessCopyWith(_DrawGuess value, $Res Function(_DrawGuess) _then) = __$DrawGuessCopyWithImpl;
@override @useResult
$Res call({
 String id, String authorId, String text,@TimestampConverter() DateTime? createdAt
});




}
/// @nodoc
class __$DrawGuessCopyWithImpl<$Res>
    implements _$DrawGuessCopyWith<$Res> {
  __$DrawGuessCopyWithImpl(this._self, this._then);

  final _DrawGuess _self;
  final $Res Function(_DrawGuess) _then;

/// Create a copy of DrawGuess
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? authorId = null,Object? text = null,Object? createdAt = freezed,}) {
  return _then(_DrawGuess(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorId: null == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
