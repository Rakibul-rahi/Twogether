// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'game_session.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$GameSession {

 String get id;@JsonKey(unknownEnumValue: GameKind.unknown) GameKind get kind; String get packId; List<String> get promptIds; int get roundCount; String get invitedBy; Map<String, int> get progress;@JsonKey(unknownEnumValue: GameStatus.unknown) GameStatus get status;@TimestampConverter() DateTime? get createdAt;@TimestampConverter() DateTime? get endedAt; String? get endedBy;/// Draw & Guess: when each of us was last in the game (about every 15 seconds while it's on screen).
@PresenceConverter() Map<String, DateTime> get presence;/// Draw & Guess: set once the last round is over. A date night: set once the last step is done.
@TimestampConverter() DateTime? get finishedAt;/// A date night: the step we're on (0-based; equal to [roundCount] once finished).
 int get step;/// A date night: the game played for each game step, by step number ("0", "1", …).
 Map<String, String> get children;/// A game played as a step of a date night: that date's id. Kept out of the games list and banners.
 String? get partOf;
/// Create a copy of GameSession
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GameSessionCopyWith<GameSession> get copyWith => _$GameSessionCopyWithImpl<GameSession>(this as GameSession, _$identity);

  /// Serializes this GameSession to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as GameSession;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GameSession&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.packId, _this.packId) || other.packId == _this.packId)&&const DeepCollectionEquality().equals(other.promptIds, _this.promptIds)&&(identical(other.roundCount, _this.roundCount) || other.roundCount == _this.roundCount)&&(identical(other.invitedBy, _this.invitedBy) || other.invitedBy == _this.invitedBy)&&const DeepCollectionEquality().equals(other.progress, _this.progress)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.endedAt, _this.endedAt) || other.endedAt == _this.endedAt)&&(identical(other.endedBy, _this.endedBy) || other.endedBy == _this.endedBy)&&const DeepCollectionEquality().equals(other.presence, _this.presence)&&(identical(other.finishedAt, _this.finishedAt) || other.finishedAt == _this.finishedAt)&&(identical(other.step, _this.step) || other.step == _this.step)&&const DeepCollectionEquality().equals(other.children, _this.children)&&(identical(other.partOf, _this.partOf) || other.partOf == _this.partOf));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as GameSession;
  return Object.hash(runtimeType,_this.id,_this.kind,_this.packId,const DeepCollectionEquality().hash(_this.promptIds),_this.roundCount,_this.invitedBy,const DeepCollectionEquality().hash(_this.progress),_this.status,_this.createdAt,_this.endedAt,_this.endedBy,const DeepCollectionEquality().hash(_this.presence),_this.finishedAt,_this.step,const DeepCollectionEquality().hash(_this.children),_this.partOf);
}

@override
String toString() {
  final _this = this as GameSession;
  return 'GameSession(id: ${_this.id}, kind: ${_this.kind}, packId: ${_this.packId}, promptIds: ${_this.promptIds}, roundCount: ${_this.roundCount}, invitedBy: ${_this.invitedBy}, progress: ${_this.progress}, status: ${_this.status}, createdAt: ${_this.createdAt}, endedAt: ${_this.endedAt}, endedBy: ${_this.endedBy}, presence: ${_this.presence}, finishedAt: ${_this.finishedAt}, step: ${_this.step}, children: ${_this.children}, partOf: ${_this.partOf})';
}


}

/// @nodoc
abstract mixin class $GameSessionCopyWith<$Res>  {
  factory $GameSessionCopyWith(GameSession value, $Res Function(GameSession) _then) = _$GameSessionCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(unknownEnumValue: GameKind.unknown) GameKind kind, String packId, List<String> promptIds, int roundCount, String invitedBy, Map<String, int> progress,@JsonKey(unknownEnumValue: GameStatus.unknown) GameStatus status,@TimestampConverter() DateTime? createdAt,@TimestampConverter() DateTime? endedAt, String? endedBy,@PresenceConverter() Map<String, DateTime> presence,@TimestampConverter() DateTime? finishedAt, int step, Map<String, String> children, String? partOf
});




}
/// @nodoc
class _$GameSessionCopyWithImpl<$Res>
    implements $GameSessionCopyWith<$Res> {
  _$GameSessionCopyWithImpl(this._self, this._then);

  final GameSession _self;
  final $Res Function(GameSession) _then;

/// Create a copy of GameSession
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? kind = null,Object? packId = null,Object? promptIds = null,Object? roundCount = null,Object? invitedBy = null,Object? progress = null,Object? status = null,Object? createdAt = freezed,Object? endedAt = freezed,Object? endedBy = freezed,Object? presence = null,Object? finishedAt = freezed,Object? step = null,Object? children = null,Object? partOf = freezed,}) {
  return _then(GameSession(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as GameKind,packId: null == packId ? _self.packId : packId // ignore: cast_nullable_to_non_nullable
as String,promptIds: null == promptIds ? _self.promptIds : promptIds // ignore: cast_nullable_to_non_nullable
as List<String>,roundCount: null == roundCount ? _self.roundCount : roundCount // ignore: cast_nullable_to_non_nullable
as int,invitedBy: null == invitedBy ? _self.invitedBy : invitedBy // ignore: cast_nullable_to_non_nullable
as String,progress: null == progress ? _self.progress : progress // ignore: cast_nullable_to_non_nullable
as Map<String, int>,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as GameStatus,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,endedAt: freezed == endedAt ? _self.endedAt : endedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,endedBy: freezed == endedBy ? _self.endedBy : endedBy // ignore: cast_nullable_to_non_nullable
as String?,presence: null == presence ? _self.presence : presence // ignore: cast_nullable_to_non_nullable
as Map<String, DateTime>,finishedAt: freezed == finishedAt ? _self.finishedAt : finishedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as int,children: null == children ? _self.children : children // ignore: cast_nullable_to_non_nullable
as Map<String, String>,partOf: freezed == partOf ? _self.partOf : partOf // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [GameSession].
extension GameSessionPatterns on GameSession {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GameSession value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GameSession() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GameSession value)  $default,){
final _that = this;
switch (_that) {
case _GameSession():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GameSession value)?  $default,){
final _that = this;
switch (_that) {
case _GameSession() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(unknownEnumValue: GameKind.unknown)  GameKind kind,  String packId,  List<String> promptIds,  int roundCount,  String invitedBy,  Map<String, int> progress, @JsonKey(unknownEnumValue: GameStatus.unknown)  GameStatus status, @TimestampConverter()  DateTime? createdAt, @TimestampConverter()  DateTime? endedAt,  String? endedBy, @PresenceConverter()  Map<String, DateTime> presence, @TimestampConverter()  DateTime? finishedAt,  int step,  Map<String, String> children,  String? partOf)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GameSession() when $default != null:
return $default(_that.id,_that.kind,_that.packId,_that.promptIds,_that.roundCount,_that.invitedBy,_that.progress,_that.status,_that.createdAt,_that.endedAt,_that.endedBy,_that.presence,_that.finishedAt,_that.step,_that.children,_that.partOf);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(unknownEnumValue: GameKind.unknown)  GameKind kind,  String packId,  List<String> promptIds,  int roundCount,  String invitedBy,  Map<String, int> progress, @JsonKey(unknownEnumValue: GameStatus.unknown)  GameStatus status, @TimestampConverter()  DateTime? createdAt, @TimestampConverter()  DateTime? endedAt,  String? endedBy, @PresenceConverter()  Map<String, DateTime> presence, @TimestampConverter()  DateTime? finishedAt,  int step,  Map<String, String> children,  String? partOf)  $default,) {final _that = this;
switch (_that) {
case _GameSession():
return $default(_that.id,_that.kind,_that.packId,_that.promptIds,_that.roundCount,_that.invitedBy,_that.progress,_that.status,_that.createdAt,_that.endedAt,_that.endedBy,_that.presence,_that.finishedAt,_that.step,_that.children,_that.partOf);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(unknownEnumValue: GameKind.unknown)  GameKind kind,  String packId,  List<String> promptIds,  int roundCount,  String invitedBy,  Map<String, int> progress, @JsonKey(unknownEnumValue: GameStatus.unknown)  GameStatus status, @TimestampConverter()  DateTime? createdAt, @TimestampConverter()  DateTime? endedAt,  String? endedBy, @PresenceConverter()  Map<String, DateTime> presence, @TimestampConverter()  DateTime? finishedAt,  int step,  Map<String, String> children,  String? partOf)?  $default,) {final _that = this;
switch (_that) {
case _GameSession() when $default != null:
return $default(_that.id,_that.kind,_that.packId,_that.promptIds,_that.roundCount,_that.invitedBy,_that.progress,_that.status,_that.createdAt,_that.endedAt,_that.endedBy,_that.presence,_that.finishedAt,_that.step,_that.children,_that.partOf);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GameSession extends GameSession {
  const _GameSession({required this.id, @JsonKey(unknownEnumValue: GameKind.unknown) required this.kind, required this.packId,  List<String> promptIds = const <String>[], required this.roundCount, required this.invitedBy,  Map<String, int> progress = const <String, int>{}, @JsonKey(unknownEnumValue: GameStatus.unknown) this.status = GameStatus.open, @TimestampConverter() this.createdAt, @TimestampConverter() this.endedAt, this.endedBy, @PresenceConverter()  Map<String, DateTime> presence = const <String, DateTime>{}, @TimestampConverter() this.finishedAt, this.step = 0,  Map<String, String> children = const <String, String>{}, this.partOf}): _promptIds = promptIds,_progress = progress,_presence = presence,_children = children,super._();
  factory _GameSession.fromJson(Map<String, dynamic> json) => _$GameSessionFromJson(json);

@override final  String id;
@override@JsonKey(unknownEnumValue: GameKind.unknown) final  GameKind kind;
@override final  String packId;
 final  List<String> _promptIds;
@override@JsonKey() List<String> get promptIds {
  if (_promptIds is EqualUnmodifiableListView) return _promptIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_promptIds);
}

@override final  int roundCount;
@override final  String invitedBy;
 final  Map<String, int> _progress;
@override@JsonKey() Map<String, int> get progress {
  if (_progress is EqualUnmodifiableMapView) return _progress;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_progress);
}

@override@JsonKey(unknownEnumValue: GameStatus.unknown) final  GameStatus status;
@override@TimestampConverter() final  DateTime? createdAt;
@override@TimestampConverter() final  DateTime? endedAt;
@override final  String? endedBy;
/// Draw & Guess: when each of us was last in the game (about every 15 seconds while it's on screen).
 final  Map<String, DateTime> _presence;
/// Draw & Guess: when each of us was last in the game (about every 15 seconds while it's on screen).
@override@JsonKey()@PresenceConverter() Map<String, DateTime> get presence {
  if (_presence is EqualUnmodifiableMapView) return _presence;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_presence);
}

/// Draw & Guess: set once the last round is over. A date night: set once the last step is done.
@override@TimestampConverter() final  DateTime? finishedAt;
/// A date night: the step we're on (0-based; equal to [roundCount] once finished).
@override@JsonKey() final  int step;
/// A date night: the game played for each game step, by step number ("0", "1", …).
 final  Map<String, String> _children;
/// A date night: the game played for each game step, by step number ("0", "1", …).
@override@JsonKey() Map<String, String> get children {
  if (_children is EqualUnmodifiableMapView) return _children;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_children);
}

/// A game played as a step of a date night: that date's id. Kept out of the games list and banners.
@override final  String? partOf;

/// Create a copy of GameSession
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GameSessionCopyWith<_GameSession> get copyWith => __$GameSessionCopyWithImpl<_GameSession>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GameSessionToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _GameSession&&(identical(other.id, id) || other.id == id)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.packId, packId) || other.packId == packId)&&const DeepCollectionEquality().equals(other.promptIds, _promptIds)&&(identical(other.roundCount, roundCount) || other.roundCount == roundCount)&&(identical(other.invitedBy, invitedBy) || other.invitedBy == invitedBy)&&const DeepCollectionEquality().equals(other.progress, _progress)&&(identical(other.status, status) || other.status == status)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.endedAt, endedAt) || other.endedAt == endedAt)&&(identical(other.endedBy, endedBy) || other.endedBy == endedBy)&&const DeepCollectionEquality().equals(other.presence, _presence)&&(identical(other.finishedAt, finishedAt) || other.finishedAt == finishedAt)&&(identical(other.step, step) || other.step == step)&&const DeepCollectionEquality().equals(other.children, _children)&&(identical(other.partOf, partOf) || other.partOf == partOf));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,kind,packId,const DeepCollectionEquality().hash(_promptIds),roundCount,invitedBy,const DeepCollectionEquality().hash(_progress),status,createdAt,endedAt,endedBy,const DeepCollectionEquality().hash(_presence),finishedAt,step,const DeepCollectionEquality().hash(_children),partOf);
}

@override
String toString() {
    return 'GameSession(id: $id, kind: $kind, packId: $packId, promptIds: $promptIds, roundCount: $roundCount, invitedBy: $invitedBy, progress: $progress, status: $status, createdAt: $createdAt, endedAt: $endedAt, endedBy: $endedBy, presence: $presence, finishedAt: $finishedAt, step: $step, children: $children, partOf: $partOf)';
}


}

/// @nodoc
abstract mixin class _$GameSessionCopyWith<$Res> implements $GameSessionCopyWith<$Res> {
  factory _$GameSessionCopyWith(_GameSession value, $Res Function(_GameSession) _then) = __$GameSessionCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(unknownEnumValue: GameKind.unknown) GameKind kind, String packId, List<String> promptIds, int roundCount, String invitedBy, Map<String, int> progress,@JsonKey(unknownEnumValue: GameStatus.unknown) GameStatus status,@TimestampConverter() DateTime? createdAt,@TimestampConverter() DateTime? endedAt, String? endedBy,@PresenceConverter() Map<String, DateTime> presence,@TimestampConverter() DateTime? finishedAt, int step, Map<String, String> children, String? partOf
});




}
/// @nodoc
class __$GameSessionCopyWithImpl<$Res>
    implements _$GameSessionCopyWith<$Res> {
  __$GameSessionCopyWithImpl(this._self, this._then);

  final _GameSession _self;
  final $Res Function(_GameSession) _then;

/// Create a copy of GameSession
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? kind = null,Object? packId = null,Object? promptIds = null,Object? roundCount = null,Object? invitedBy = null,Object? progress = null,Object? status = null,Object? createdAt = freezed,Object? endedAt = freezed,Object? endedBy = freezed,Object? presence = null,Object? finishedAt = freezed,Object? step = null,Object? children = null,Object? partOf = freezed,}) {
  return _then(_GameSession(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as GameKind,packId: null == packId ? _self.packId : packId // ignore: cast_nullable_to_non_nullable
as String,promptIds: null == promptIds ? _self._promptIds : promptIds // ignore: cast_nullable_to_non_nullable
as List<String>,roundCount: null == roundCount ? _self.roundCount : roundCount // ignore: cast_nullable_to_non_nullable
as int,invitedBy: null == invitedBy ? _self.invitedBy : invitedBy // ignore: cast_nullable_to_non_nullable
as String,progress: null == progress ? _self._progress : progress // ignore: cast_nullable_to_non_nullable
as Map<String, int>,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as GameStatus,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,endedAt: freezed == endedAt ? _self.endedAt : endedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,endedBy: freezed == endedBy ? _self.endedBy : endedBy // ignore: cast_nullable_to_non_nullable
as String?,presence: null == presence ? _self._presence : presence // ignore: cast_nullable_to_non_nullable
as Map<String, DateTime>,finishedAt: freezed == finishedAt ? _self.finishedAt : finishedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as int,children: null == children ? _self._children : children // ignore: cast_nullable_to_non_nullable
as Map<String, String>,partOf: freezed == partOf ? _self.partOf : partOf // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$GamePick {

 String get id; int? get value; String? get text;@TimestampConverter() DateTime? get createdAt;
/// Create a copy of GamePick
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GamePickCopyWith<GamePick> get copyWith => _$GamePickCopyWithImpl<GamePick>(this as GamePick, _$identity);

  /// Serializes this GamePick to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as GamePick;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GamePick&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.value, _this.value) || other.value == _this.value)&&(identical(other.text, _this.text) || other.text == _this.text)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as GamePick;
  return Object.hash(runtimeType,_this.id,_this.value,_this.text,_this.createdAt);
}

@override
String toString() {
  final _this = this as GamePick;
  return 'GamePick(id: ${_this.id}, value: ${_this.value}, text: ${_this.text}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $GamePickCopyWith<$Res>  {
  factory $GamePickCopyWith(GamePick value, $Res Function(GamePick) _then) = _$GamePickCopyWithImpl;
@useResult
$Res call({
 String id, int? value, String? text,@TimestampConverter() DateTime? createdAt
});




}
/// @nodoc
class _$GamePickCopyWithImpl<$Res>
    implements $GamePickCopyWith<$Res> {
  _$GamePickCopyWithImpl(this._self, this._then);

  final GamePick _self;
  final $Res Function(GamePick) _then;

/// Create a copy of GamePick
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? value = freezed,Object? text = freezed,Object? createdAt = freezed,}) {
  return _then(GamePick(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,value: freezed == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as int?,text: freezed == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [GamePick].
extension GamePickPatterns on GamePick {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GamePick value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GamePick() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GamePick value)  $default,){
final _that = this;
switch (_that) {
case _GamePick():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GamePick value)?  $default,){
final _that = this;
switch (_that) {
case _GamePick() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  int? value,  String? text, @TimestampConverter()  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GamePick() when $default != null:
return $default(_that.id,_that.value,_that.text,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  int? value,  String? text, @TimestampConverter()  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _GamePick():
return $default(_that.id,_that.value,_that.text,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  int? value,  String? text, @TimestampConverter()  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _GamePick() when $default != null:
return $default(_that.id,_that.value,_that.text,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GamePick implements GamePick {
  const _GamePick({required this.id, this.value, this.text, @TimestampConverter() this.createdAt});
  factory _GamePick.fromJson(Map<String, dynamic> json) => _$GamePickFromJson(json);

@override final  String id;
@override final  int? value;
@override final  String? text;
@override@TimestampConverter() final  DateTime? createdAt;

/// Create a copy of GamePick
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GamePickCopyWith<_GamePick> get copyWith => __$GamePickCopyWithImpl<_GamePick>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GamePickToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _GamePick&&(identical(other.id, id) || other.id == id)&&(identical(other.value, value) || other.value == value)&&(identical(other.text, text) || other.text == text)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,value,text,createdAt);
}

@override
String toString() {
    return 'GamePick(id: $id, value: $value, text: $text, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$GamePickCopyWith<$Res> implements $GamePickCopyWith<$Res> {
  factory _$GamePickCopyWith(_GamePick value, $Res Function(_GamePick) _then) = __$GamePickCopyWithImpl;
@override @useResult
$Res call({
 String id, int? value, String? text,@TimestampConverter() DateTime? createdAt
});




}
/// @nodoc
class __$GamePickCopyWithImpl<$Res>
    implements _$GamePickCopyWith<$Res> {
  __$GamePickCopyWithImpl(this._self, this._then);

  final _GamePick _self;
  final $Res Function(_GamePick) _then;

/// Create a copy of GamePick
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? value = freezed,Object? text = freezed,Object? createdAt = freezed,}) {
  return _then(_GamePick(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,value: freezed == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as int?,text: freezed == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
