// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'bucket_item.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$BucketItem {

 String get id; String get title;@JsonKey(unknownEnumValue: BucketCategory.unknown) BucketCategory get category; String? get note; bool get done;/// When and by whom it was ticked off (only while [done]).
@TimestampConverter() DateTime? get doneAt; String? get doneBy;/// Cloudinary URLs of album photos (at most [bucketMaxPhotos]).
 List<String> get photoUrls; String get createdBy;@TimestampConverter() DateTime? get createdAt;
/// Create a copy of BucketItem
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BucketItemCopyWith<BucketItem> get copyWith => _$BucketItemCopyWithImpl<BucketItem>(this as BucketItem, _$identity);

  /// Serializes this BucketItem to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BucketItem;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BucketItem&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.category, _this.category) || other.category == _this.category)&&(identical(other.note, _this.note) || other.note == _this.note)&&(identical(other.done, _this.done) || other.done == _this.done)&&(identical(other.doneAt, _this.doneAt) || other.doneAt == _this.doneAt)&&(identical(other.doneBy, _this.doneBy) || other.doneBy == _this.doneBy)&&const DeepCollectionEquality().equals(other.photoUrls, _this.photoUrls)&&(identical(other.createdBy, _this.createdBy) || other.createdBy == _this.createdBy)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BucketItem;
  return Object.hash(runtimeType,_this.id,_this.title,_this.category,_this.note,_this.done,_this.doneAt,_this.doneBy,const DeepCollectionEquality().hash(_this.photoUrls),_this.createdBy,_this.createdAt);
}

@override
String toString() {
  final _this = this as BucketItem;
  return 'BucketItem(id: ${_this.id}, title: ${_this.title}, category: ${_this.category}, note: ${_this.note}, done: ${_this.done}, doneAt: ${_this.doneAt}, doneBy: ${_this.doneBy}, photoUrls: ${_this.photoUrls}, createdBy: ${_this.createdBy}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $BucketItemCopyWith<$Res>  {
  factory $BucketItemCopyWith(BucketItem value, $Res Function(BucketItem) _then) = _$BucketItemCopyWithImpl;
@useResult
$Res call({
 String id, String title,@JsonKey(unknownEnumValue: BucketCategory.unknown) BucketCategory category, String? note, bool done,@TimestampConverter() DateTime? doneAt, String? doneBy, List<String> photoUrls, String createdBy,@TimestampConverter() DateTime? createdAt
});




}
/// @nodoc
class _$BucketItemCopyWithImpl<$Res>
    implements $BucketItemCopyWith<$Res> {
  _$BucketItemCopyWithImpl(this._self, this._then);

  final BucketItem _self;
  final $Res Function(BucketItem) _then;

/// Create a copy of BucketItem
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? title = null,Object? category = null,Object? note = freezed,Object? done = null,Object? doneAt = freezed,Object? doneBy = freezed,Object? photoUrls = null,Object? createdBy = null,Object? createdAt = freezed,}) {
  return _then(BucketItem(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as BucketCategory,note: freezed == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String?,done: null == done ? _self.done : done // ignore: cast_nullable_to_non_nullable
as bool,doneAt: freezed == doneAt ? _self.doneAt : doneAt // ignore: cast_nullable_to_non_nullable
as DateTime?,doneBy: freezed == doneBy ? _self.doneBy : doneBy // ignore: cast_nullable_to_non_nullable
as String?,photoUrls: null == photoUrls ? _self.photoUrls : photoUrls // ignore: cast_nullable_to_non_nullable
as List<String>,createdBy: null == createdBy ? _self.createdBy : createdBy // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [BucketItem].
extension BucketItemPatterns on BucketItem {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BucketItem value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BucketItem() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BucketItem value)  $default,){
final _that = this;
switch (_that) {
case _BucketItem():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BucketItem value)?  $default,){
final _that = this;
switch (_that) {
case _BucketItem() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String title, @JsonKey(unknownEnumValue: BucketCategory.unknown)  BucketCategory category,  String? note,  bool done, @TimestampConverter()  DateTime? doneAt,  String? doneBy,  List<String> photoUrls,  String createdBy, @TimestampConverter()  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BucketItem() when $default != null:
return $default(_that.id,_that.title,_that.category,_that.note,_that.done,_that.doneAt,_that.doneBy,_that.photoUrls,_that.createdBy,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String title, @JsonKey(unknownEnumValue: BucketCategory.unknown)  BucketCategory category,  String? note,  bool done, @TimestampConverter()  DateTime? doneAt,  String? doneBy,  List<String> photoUrls,  String createdBy, @TimestampConverter()  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _BucketItem():
return $default(_that.id,_that.title,_that.category,_that.note,_that.done,_that.doneAt,_that.doneBy,_that.photoUrls,_that.createdBy,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String title, @JsonKey(unknownEnumValue: BucketCategory.unknown)  BucketCategory category,  String? note,  bool done, @TimestampConverter()  DateTime? doneAt,  String? doneBy,  List<String> photoUrls,  String createdBy, @TimestampConverter()  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _BucketItem() when $default != null:
return $default(_that.id,_that.title,_that.category,_that.note,_that.done,_that.doneAt,_that.doneBy,_that.photoUrls,_that.createdBy,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BucketItem implements BucketItem {
  const _BucketItem({required this.id, required this.title, @JsonKey(unknownEnumValue: BucketCategory.unknown) this.category = BucketCategory.places, this.note, this.done = false, @TimestampConverter() this.doneAt, this.doneBy,  List<String> photoUrls = const <String>[], this.createdBy = '', @TimestampConverter() this.createdAt}): _photoUrls = photoUrls;
  factory _BucketItem.fromJson(Map<String, dynamic> json) => _$BucketItemFromJson(json);

@override final  String id;
@override final  String title;
@override@JsonKey(unknownEnumValue: BucketCategory.unknown) final  BucketCategory category;
@override final  String? note;
@override@JsonKey() final  bool done;
/// When and by whom it was ticked off (only while [done]).
@override@TimestampConverter() final  DateTime? doneAt;
@override final  String? doneBy;
/// Cloudinary URLs of album photos (at most [bucketMaxPhotos]).
 final  List<String> _photoUrls;
/// Cloudinary URLs of album photos (at most [bucketMaxPhotos]).
@override@JsonKey() List<String> get photoUrls {
  if (_photoUrls is EqualUnmodifiableListView) return _photoUrls;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_photoUrls);
}

@override@JsonKey() final  String createdBy;
@override@TimestampConverter() final  DateTime? createdAt;

/// Create a copy of BucketItem
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BucketItemCopyWith<_BucketItem> get copyWith => __$BucketItemCopyWithImpl<_BucketItem>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BucketItemToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BucketItem&&(identical(other.id, id) || other.id == id)&&(identical(other.title, title) || other.title == title)&&(identical(other.category, category) || other.category == category)&&(identical(other.note, note) || other.note == note)&&(identical(other.done, done) || other.done == done)&&(identical(other.doneAt, doneAt) || other.doneAt == doneAt)&&(identical(other.doneBy, doneBy) || other.doneBy == doneBy)&&const DeepCollectionEquality().equals(other.photoUrls, _photoUrls)&&(identical(other.createdBy, createdBy) || other.createdBy == createdBy)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,title,category,note,done,doneAt,doneBy,const DeepCollectionEquality().hash(_photoUrls),createdBy,createdAt);
}

@override
String toString() {
    return 'BucketItem(id: $id, title: $title, category: $category, note: $note, done: $done, doneAt: $doneAt, doneBy: $doneBy, photoUrls: $photoUrls, createdBy: $createdBy, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$BucketItemCopyWith<$Res> implements $BucketItemCopyWith<$Res> {
  factory _$BucketItemCopyWith(_BucketItem value, $Res Function(_BucketItem) _then) = __$BucketItemCopyWithImpl;
@override @useResult
$Res call({
 String id, String title,@JsonKey(unknownEnumValue: BucketCategory.unknown) BucketCategory category, String? note, bool done,@TimestampConverter() DateTime? doneAt, String? doneBy, List<String> photoUrls, String createdBy,@TimestampConverter() DateTime? createdAt
});




}
/// @nodoc
class __$BucketItemCopyWithImpl<$Res>
    implements _$BucketItemCopyWith<$Res> {
  __$BucketItemCopyWithImpl(this._self, this._then);

  final _BucketItem _self;
  final $Res Function(_BucketItem) _then;

/// Create a copy of BucketItem
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? title = null,Object? category = null,Object? note = freezed,Object? done = null,Object? doneAt = freezed,Object? doneBy = freezed,Object? photoUrls = null,Object? createdBy = null,Object? createdAt = freezed,}) {
  return _then(_BucketItem(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as BucketCategory,note: freezed == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String?,done: null == done ? _self.done : done // ignore: cast_nullable_to_non_nullable
as bool,doneAt: freezed == doneAt ? _self.doneAt : doneAt // ignore: cast_nullable_to_non_nullable
as DateTime?,doneBy: freezed == doneBy ? _self.doneBy : doneBy // ignore: cast_nullable_to_non_nullable
as String?,photoUrls: null == photoUrls ? _self._photoUrls : photoUrls // ignore: cast_nullable_to_non_nullable
as List<String>,createdBy: null == createdBy ? _self.createdBy : createdBy // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
