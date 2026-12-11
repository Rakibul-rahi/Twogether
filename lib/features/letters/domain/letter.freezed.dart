// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'letter.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Letter {

 String get id; String get authorId; String get recipientId; String get title; UnlockType get unlockType; LetterStatus get status;@TimestampConverter() DateTime? get unlockAt;@TimestampConverter() DateTime? get createdAt;@TimestampConverter() DateTime? get openedAt;/// The sealed message the partner left with their invite code.
 bool get fromInvite;
/// Create a copy of Letter
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LetterCopyWith<Letter> get copyWith => _$LetterCopyWithImpl<Letter>(this as Letter, _$identity);

  /// Serializes this Letter to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Letter;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Letter&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.authorId, _this.authorId) || other.authorId == _this.authorId)&&(identical(other.recipientId, _this.recipientId) || other.recipientId == _this.recipientId)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.unlockType, _this.unlockType) || other.unlockType == _this.unlockType)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.unlockAt, _this.unlockAt) || other.unlockAt == _this.unlockAt)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.openedAt, _this.openedAt) || other.openedAt == _this.openedAt)&&(identical(other.fromInvite, _this.fromInvite) || other.fromInvite == _this.fromInvite));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Letter;
  return Object.hash(runtimeType,_this.id,_this.authorId,_this.recipientId,_this.title,_this.unlockType,_this.status,_this.unlockAt,_this.createdAt,_this.openedAt,_this.fromInvite);
}

@override
String toString() {
  final _this = this as Letter;
  return 'Letter(id: ${_this.id}, authorId: ${_this.authorId}, recipientId: ${_this.recipientId}, title: ${_this.title}, unlockType: ${_this.unlockType}, status: ${_this.status}, unlockAt: ${_this.unlockAt}, createdAt: ${_this.createdAt}, openedAt: ${_this.openedAt}, fromInvite: ${_this.fromInvite})';
}


}

/// @nodoc
abstract mixin class $LetterCopyWith<$Res>  {
  factory $LetterCopyWith(Letter value, $Res Function(Letter) _then) = _$LetterCopyWithImpl;
@useResult
$Res call({
 String id, String authorId, String recipientId, String title, UnlockType unlockType, LetterStatus status,@TimestampConverter() DateTime? unlockAt,@TimestampConverter() DateTime? createdAt,@TimestampConverter() DateTime? openedAt, bool fromInvite
});




}
/// @nodoc
class _$LetterCopyWithImpl<$Res>
    implements $LetterCopyWith<$Res> {
  _$LetterCopyWithImpl(this._self, this._then);

  final Letter _self;
  final $Res Function(Letter) _then;

/// Create a copy of Letter
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? authorId = null,Object? recipientId = null,Object? title = null,Object? unlockType = null,Object? status = null,Object? unlockAt = freezed,Object? createdAt = freezed,Object? openedAt = freezed,Object? fromInvite = null,}) {
  return _then(Letter(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorId: null == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String,recipientId: null == recipientId ? _self.recipientId : recipientId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,unlockType: null == unlockType ? _self.unlockType : unlockType // ignore: cast_nullable_to_non_nullable
as UnlockType,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as LetterStatus,unlockAt: freezed == unlockAt ? _self.unlockAt : unlockAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,openedAt: freezed == openedAt ? _self.openedAt : openedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,fromInvite: null == fromInvite ? _self.fromInvite : fromInvite // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [Letter].
extension LetterPatterns on Letter {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Letter value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Letter() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Letter value)  $default,){
final _that = this;
switch (_that) {
case _Letter():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Letter value)?  $default,){
final _that = this;
switch (_that) {
case _Letter() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String authorId,  String recipientId,  String title,  UnlockType unlockType,  LetterStatus status, @TimestampConverter()  DateTime? unlockAt, @TimestampConverter()  DateTime? createdAt, @TimestampConverter()  DateTime? openedAt,  bool fromInvite)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Letter() when $default != null:
return $default(_that.id,_that.authorId,_that.recipientId,_that.title,_that.unlockType,_that.status,_that.unlockAt,_that.createdAt,_that.openedAt,_that.fromInvite);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String authorId,  String recipientId,  String title,  UnlockType unlockType,  LetterStatus status, @TimestampConverter()  DateTime? unlockAt, @TimestampConverter()  DateTime? createdAt, @TimestampConverter()  DateTime? openedAt,  bool fromInvite)  $default,) {final _that = this;
switch (_that) {
case _Letter():
return $default(_that.id,_that.authorId,_that.recipientId,_that.title,_that.unlockType,_that.status,_that.unlockAt,_that.createdAt,_that.openedAt,_that.fromInvite);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String authorId,  String recipientId,  String title,  UnlockType unlockType,  LetterStatus status, @TimestampConverter()  DateTime? unlockAt, @TimestampConverter()  DateTime? createdAt, @TimestampConverter()  DateTime? openedAt,  bool fromInvite)?  $default,) {final _that = this;
switch (_that) {
case _Letter() when $default != null:
return $default(_that.id,_that.authorId,_that.recipientId,_that.title,_that.unlockType,_that.status,_that.unlockAt,_that.createdAt,_that.openedAt,_that.fromInvite);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Letter implements Letter {
  const _Letter({required this.id, required this.authorId, required this.recipientId, required this.title, required this.unlockType, this.status = LetterStatus.sealed, @TimestampConverter() this.unlockAt, @TimestampConverter() this.createdAt, @TimestampConverter() this.openedAt, this.fromInvite = false});
  factory _Letter.fromJson(Map<String, dynamic> json) => _$LetterFromJson(json);

@override final  String id;
@override final  String authorId;
@override final  String recipientId;
@override final  String title;
@override final  UnlockType unlockType;
@override@JsonKey() final  LetterStatus status;
@override@TimestampConverter() final  DateTime? unlockAt;
@override@TimestampConverter() final  DateTime? createdAt;
@override@TimestampConverter() final  DateTime? openedAt;
/// The sealed message the partner left with their invite code.
@override@JsonKey() final  bool fromInvite;

/// Create a copy of Letter
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LetterCopyWith<_Letter> get copyWith => __$LetterCopyWithImpl<_Letter>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LetterToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Letter&&(identical(other.id, id) || other.id == id)&&(identical(other.authorId, authorId) || other.authorId == authorId)&&(identical(other.recipientId, recipientId) || other.recipientId == recipientId)&&(identical(other.title, title) || other.title == title)&&(identical(other.unlockType, unlockType) || other.unlockType == unlockType)&&(identical(other.status, status) || other.status == status)&&(identical(other.unlockAt, unlockAt) || other.unlockAt == unlockAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.openedAt, openedAt) || other.openedAt == openedAt)&&(identical(other.fromInvite, fromInvite) || other.fromInvite == fromInvite));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,authorId,recipientId,title,unlockType,status,unlockAt,createdAt,openedAt,fromInvite);
}

@override
String toString() {
    return 'Letter(id: $id, authorId: $authorId, recipientId: $recipientId, title: $title, unlockType: $unlockType, status: $status, unlockAt: $unlockAt, createdAt: $createdAt, openedAt: $openedAt, fromInvite: $fromInvite)';
}


}

/// @nodoc
abstract mixin class _$LetterCopyWith<$Res> implements $LetterCopyWith<$Res> {
  factory _$LetterCopyWith(_Letter value, $Res Function(_Letter) _then) = __$LetterCopyWithImpl;
@override @useResult
$Res call({
 String id, String authorId, String recipientId, String title, UnlockType unlockType, LetterStatus status,@TimestampConverter() DateTime? unlockAt,@TimestampConverter() DateTime? createdAt,@TimestampConverter() DateTime? openedAt, bool fromInvite
});




}
/// @nodoc
class __$LetterCopyWithImpl<$Res>
    implements _$LetterCopyWith<$Res> {
  __$LetterCopyWithImpl(this._self, this._then);

  final _Letter _self;
  final $Res Function(_Letter) _then;

/// Create a copy of Letter
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? authorId = null,Object? recipientId = null,Object? title = null,Object? unlockType = null,Object? status = null,Object? unlockAt = freezed,Object? createdAt = freezed,Object? openedAt = freezed,Object? fromInvite = null,}) {
  return _then(_Letter(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorId: null == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String,recipientId: null == recipientId ? _self.recipientId : recipientId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,unlockType: null == unlockType ? _self.unlockType : unlockType // ignore: cast_nullable_to_non_nullable
as UnlockType,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as LetterStatus,unlockAt: freezed == unlockAt ? _self.unlockAt : unlockAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,openedAt: freezed == openedAt ? _self.openedAt : openedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,fromInvite: null == fromInvite ? _self.fromInvite : fromInvite // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$LetterContent {

 String get id; String get authorId; String get body;
/// Create a copy of LetterContent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LetterContentCopyWith<LetterContent> get copyWith => _$LetterContentCopyWithImpl<LetterContent>(this as LetterContent, _$identity);

  /// Serializes this LetterContent to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as LetterContent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LetterContent&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.authorId, _this.authorId) || other.authorId == _this.authorId)&&(identical(other.body, _this.body) || other.body == _this.body));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LetterContent;
  return Object.hash(runtimeType,_this.id,_this.authorId,_this.body);
}

@override
String toString() {
  final _this = this as LetterContent;
  return 'LetterContent(id: ${_this.id}, authorId: ${_this.authorId}, body: ${_this.body})';
}


}

/// @nodoc
abstract mixin class $LetterContentCopyWith<$Res>  {
  factory $LetterContentCopyWith(LetterContent value, $Res Function(LetterContent) _then) = _$LetterContentCopyWithImpl;
@useResult
$Res call({
 String id, String authorId, String body
});




}
/// @nodoc
class _$LetterContentCopyWithImpl<$Res>
    implements $LetterContentCopyWith<$Res> {
  _$LetterContentCopyWithImpl(this._self, this._then);

  final LetterContent _self;
  final $Res Function(LetterContent) _then;

/// Create a copy of LetterContent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? authorId = null,Object? body = null,}) {
  return _then(LetterContent(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorId: null == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [LetterContent].
extension LetterContentPatterns on LetterContent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LetterContent value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LetterContent() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LetterContent value)  $default,){
final _that = this;
switch (_that) {
case _LetterContent():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LetterContent value)?  $default,){
final _that = this;
switch (_that) {
case _LetterContent() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String authorId,  String body)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LetterContent() when $default != null:
return $default(_that.id,_that.authorId,_that.body);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String authorId,  String body)  $default,) {final _that = this;
switch (_that) {
case _LetterContent():
return $default(_that.id,_that.authorId,_that.body);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String authorId,  String body)?  $default,) {final _that = this;
switch (_that) {
case _LetterContent() when $default != null:
return $default(_that.id,_that.authorId,_that.body);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LetterContent implements LetterContent {
  const _LetterContent({required this.id, required this.authorId, required this.body});
  factory _LetterContent.fromJson(Map<String, dynamic> json) => _$LetterContentFromJson(json);

@override final  String id;
@override final  String authorId;
@override final  String body;

/// Create a copy of LetterContent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LetterContentCopyWith<_LetterContent> get copyWith => __$LetterContentCopyWithImpl<_LetterContent>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LetterContentToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LetterContent&&(identical(other.id, id) || other.id == id)&&(identical(other.authorId, authorId) || other.authorId == authorId)&&(identical(other.body, body) || other.body == body));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,authorId,body);
}

@override
String toString() {
    return 'LetterContent(id: $id, authorId: $authorId, body: $body)';
}


}

/// @nodoc
abstract mixin class _$LetterContentCopyWith<$Res> implements $LetterContentCopyWith<$Res> {
  factory _$LetterContentCopyWith(_LetterContent value, $Res Function(_LetterContent) _then) = __$LetterContentCopyWithImpl;
@override @useResult
$Res call({
 String id, String authorId, String body
});




}
/// @nodoc
class __$LetterContentCopyWithImpl<$Res>
    implements _$LetterContentCopyWith<$Res> {
  __$LetterContentCopyWithImpl(this._self, this._then);

  final _LetterContent _self;
  final $Res Function(_LetterContent) _then;

/// Create a copy of LetterContent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? authorId = null,Object? body = null,}) {
  return _then(_LetterContent(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorId: null == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
