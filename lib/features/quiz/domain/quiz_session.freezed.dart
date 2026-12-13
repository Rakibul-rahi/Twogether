// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'quiz_session.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$QuizSession {

 String get id; String get quizId; String get quizTitle; int get questionCount; String get invitedBy; List<String> get answeredBy;/// True once both have answered (set by the second answer).
 bool get revealed;@TimestampConverter() DateTime? get createdAt;/// When the inviter last sent a reminder.
@TimestampConverter() DateTime? get remindedAt;
/// Create a copy of QuizSession
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$QuizSessionCopyWith<QuizSession> get copyWith => _$QuizSessionCopyWithImpl<QuizSession>(this as QuizSession, _$identity);

  /// Serializes this QuizSession to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as QuizSession;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is QuizSession&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.quizId, _this.quizId) || other.quizId == _this.quizId)&&(identical(other.quizTitle, _this.quizTitle) || other.quizTitle == _this.quizTitle)&&(identical(other.questionCount, _this.questionCount) || other.questionCount == _this.questionCount)&&(identical(other.invitedBy, _this.invitedBy) || other.invitedBy == _this.invitedBy)&&const DeepCollectionEquality().equals(other.answeredBy, _this.answeredBy)&&(identical(other.revealed, _this.revealed) || other.revealed == _this.revealed)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.remindedAt, _this.remindedAt) || other.remindedAt == _this.remindedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as QuizSession;
  return Object.hash(runtimeType,_this.id,_this.quizId,_this.quizTitle,_this.questionCount,_this.invitedBy,const DeepCollectionEquality().hash(_this.answeredBy),_this.revealed,_this.createdAt,_this.remindedAt);
}

@override
String toString() {
  final _this = this as QuizSession;
  return 'QuizSession(id: ${_this.id}, quizId: ${_this.quizId}, quizTitle: ${_this.quizTitle}, questionCount: ${_this.questionCount}, invitedBy: ${_this.invitedBy}, answeredBy: ${_this.answeredBy}, revealed: ${_this.revealed}, createdAt: ${_this.createdAt}, remindedAt: ${_this.remindedAt})';
}


}

/// @nodoc
abstract mixin class $QuizSessionCopyWith<$Res>  {
  factory $QuizSessionCopyWith(QuizSession value, $Res Function(QuizSession) _then) = _$QuizSessionCopyWithImpl;
@useResult
$Res call({
 String id, String quizId, String quizTitle, int questionCount, String invitedBy, List<String> answeredBy, bool revealed,@TimestampConverter() DateTime? createdAt,@TimestampConverter() DateTime? remindedAt
});




}
/// @nodoc
class _$QuizSessionCopyWithImpl<$Res>
    implements $QuizSessionCopyWith<$Res> {
  _$QuizSessionCopyWithImpl(this._self, this._then);

  final QuizSession _self;
  final $Res Function(QuizSession) _then;

/// Create a copy of QuizSession
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? quizId = null,Object? quizTitle = null,Object? questionCount = null,Object? invitedBy = null,Object? answeredBy = null,Object? revealed = null,Object? createdAt = freezed,Object? remindedAt = freezed,}) {
  return _then(QuizSession(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,quizId: null == quizId ? _self.quizId : quizId // ignore: cast_nullable_to_non_nullable
as String,quizTitle: null == quizTitle ? _self.quizTitle : quizTitle // ignore: cast_nullable_to_non_nullable
as String,questionCount: null == questionCount ? _self.questionCount : questionCount // ignore: cast_nullable_to_non_nullable
as int,invitedBy: null == invitedBy ? _self.invitedBy : invitedBy // ignore: cast_nullable_to_non_nullable
as String,answeredBy: null == answeredBy ? _self.answeredBy : answeredBy // ignore: cast_nullable_to_non_nullable
as List<String>,revealed: null == revealed ? _self.revealed : revealed // ignore: cast_nullable_to_non_nullable
as bool,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,remindedAt: freezed == remindedAt ? _self.remindedAt : remindedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [QuizSession].
extension QuizSessionPatterns on QuizSession {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _QuizSession value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _QuizSession() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _QuizSession value)  $default,){
final _that = this;
switch (_that) {
case _QuizSession():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _QuizSession value)?  $default,){
final _that = this;
switch (_that) {
case _QuizSession() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String quizId,  String quizTitle,  int questionCount,  String invitedBy,  List<String> answeredBy,  bool revealed, @TimestampConverter()  DateTime? createdAt, @TimestampConverter()  DateTime? remindedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _QuizSession() when $default != null:
return $default(_that.id,_that.quizId,_that.quizTitle,_that.questionCount,_that.invitedBy,_that.answeredBy,_that.revealed,_that.createdAt,_that.remindedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String quizId,  String quizTitle,  int questionCount,  String invitedBy,  List<String> answeredBy,  bool revealed, @TimestampConverter()  DateTime? createdAt, @TimestampConverter()  DateTime? remindedAt)  $default,) {final _that = this;
switch (_that) {
case _QuizSession():
return $default(_that.id,_that.quizId,_that.quizTitle,_that.questionCount,_that.invitedBy,_that.answeredBy,_that.revealed,_that.createdAt,_that.remindedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String quizId,  String quizTitle,  int questionCount,  String invitedBy,  List<String> answeredBy,  bool revealed, @TimestampConverter()  DateTime? createdAt, @TimestampConverter()  DateTime? remindedAt)?  $default,) {final _that = this;
switch (_that) {
case _QuizSession() when $default != null:
return $default(_that.id,_that.quizId,_that.quizTitle,_that.questionCount,_that.invitedBy,_that.answeredBy,_that.revealed,_that.createdAt,_that.remindedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _QuizSession extends QuizSession {
  const _QuizSession({required this.id, required this.quizId, required this.quizTitle, required this.questionCount, required this.invitedBy,  List<String> answeredBy = const <String>[], this.revealed = false, @TimestampConverter() this.createdAt, @TimestampConverter() this.remindedAt}): _answeredBy = answeredBy,super._();
  factory _QuizSession.fromJson(Map<String, dynamic> json) => _$QuizSessionFromJson(json);

@override final  String id;
@override final  String quizId;
@override final  String quizTitle;
@override final  int questionCount;
@override final  String invitedBy;
 final  List<String> _answeredBy;
@override@JsonKey() List<String> get answeredBy {
  if (_answeredBy is EqualUnmodifiableListView) return _answeredBy;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_answeredBy);
}

/// True once both have answered (set by the second answer).
@override@JsonKey() final  bool revealed;
@override@TimestampConverter() final  DateTime? createdAt;
/// When the inviter last sent a reminder.
@override@TimestampConverter() final  DateTime? remindedAt;

/// Create a copy of QuizSession
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$QuizSessionCopyWith<_QuizSession> get copyWith => __$QuizSessionCopyWithImpl<_QuizSession>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$QuizSessionToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _QuizSession&&(identical(other.id, id) || other.id == id)&&(identical(other.quizId, quizId) || other.quizId == quizId)&&(identical(other.quizTitle, quizTitle) || other.quizTitle == quizTitle)&&(identical(other.questionCount, questionCount) || other.questionCount == questionCount)&&(identical(other.invitedBy, invitedBy) || other.invitedBy == invitedBy)&&const DeepCollectionEquality().equals(other.answeredBy, _answeredBy)&&(identical(other.revealed, revealed) || other.revealed == revealed)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.remindedAt, remindedAt) || other.remindedAt == remindedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,quizId,quizTitle,questionCount,invitedBy,const DeepCollectionEquality().hash(_answeredBy),revealed,createdAt,remindedAt);
}

@override
String toString() {
    return 'QuizSession(id: $id, quizId: $quizId, quizTitle: $quizTitle, questionCount: $questionCount, invitedBy: $invitedBy, answeredBy: $answeredBy, revealed: $revealed, createdAt: $createdAt, remindedAt: $remindedAt)';
}


}

/// @nodoc
abstract mixin class _$QuizSessionCopyWith<$Res> implements $QuizSessionCopyWith<$Res> {
  factory _$QuizSessionCopyWith(_QuizSession value, $Res Function(_QuizSession) _then) = __$QuizSessionCopyWithImpl;
@override @useResult
$Res call({
 String id, String quizId, String quizTitle, int questionCount, String invitedBy, List<String> answeredBy, bool revealed,@TimestampConverter() DateTime? createdAt,@TimestampConverter() DateTime? remindedAt
});




}
/// @nodoc
class __$QuizSessionCopyWithImpl<$Res>
    implements _$QuizSessionCopyWith<$Res> {
  __$QuizSessionCopyWithImpl(this._self, this._then);

  final _QuizSession _self;
  final $Res Function(_QuizSession) _then;

/// Create a copy of QuizSession
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? quizId = null,Object? quizTitle = null,Object? questionCount = null,Object? invitedBy = null,Object? answeredBy = null,Object? revealed = null,Object? createdAt = freezed,Object? remindedAt = freezed,}) {
  return _then(_QuizSession(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,quizId: null == quizId ? _self.quizId : quizId // ignore: cast_nullable_to_non_nullable
as String,quizTitle: null == quizTitle ? _self.quizTitle : quizTitle // ignore: cast_nullable_to_non_nullable
as String,questionCount: null == questionCount ? _self.questionCount : questionCount // ignore: cast_nullable_to_non_nullable
as int,invitedBy: null == invitedBy ? _self.invitedBy : invitedBy // ignore: cast_nullable_to_non_nullable
as String,answeredBy: null == answeredBy ? _self._answeredBy : answeredBy // ignore: cast_nullable_to_non_nullable
as List<String>,revealed: null == revealed ? _self.revealed : revealed // ignore: cast_nullable_to_non_nullable
as bool,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,remindedAt: freezed == remindedAt ? _self.remindedAt : remindedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}


/// @nodoc
mixin _$QuizAnswers {

/// The answering user's uid.
 String get id; Map<String, dynamic> get choices;@TimestampConverter() DateTime? get createdAt;
/// Create a copy of QuizAnswers
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$QuizAnswersCopyWith<QuizAnswers> get copyWith => _$QuizAnswersCopyWithImpl<QuizAnswers>(this as QuizAnswers, _$identity);

  /// Serializes this QuizAnswers to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as QuizAnswers;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is QuizAnswers&&(identical(other.id, _this.id) || other.id == _this.id)&&const DeepCollectionEquality().equals(other.choices, _this.choices)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as QuizAnswers;
  return Object.hash(runtimeType,_this.id,const DeepCollectionEquality().hash(_this.choices),_this.createdAt);
}

@override
String toString() {
  final _this = this as QuizAnswers;
  return 'QuizAnswers(id: ${_this.id}, choices: ${_this.choices}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $QuizAnswersCopyWith<$Res>  {
  factory $QuizAnswersCopyWith(QuizAnswers value, $Res Function(QuizAnswers) _then) = _$QuizAnswersCopyWithImpl;
@useResult
$Res call({
 String id, Map<String, dynamic> choices,@TimestampConverter() DateTime? createdAt
});




}
/// @nodoc
class _$QuizAnswersCopyWithImpl<$Res>
    implements $QuizAnswersCopyWith<$Res> {
  _$QuizAnswersCopyWithImpl(this._self, this._then);

  final QuizAnswers _self;
  final $Res Function(QuizAnswers) _then;

/// Create a copy of QuizAnswers
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? choices = null,Object? createdAt = freezed,}) {
  return _then(QuizAnswers(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,choices: null == choices ? _self.choices : choices // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [QuizAnswers].
extension QuizAnswersPatterns on QuizAnswers {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _QuizAnswers value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _QuizAnswers() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _QuizAnswers value)  $default,){
final _that = this;
switch (_that) {
case _QuizAnswers():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _QuizAnswers value)?  $default,){
final _that = this;
switch (_that) {
case _QuizAnswers() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  Map<String, dynamic> choices, @TimestampConverter()  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _QuizAnswers() when $default != null:
return $default(_that.id,_that.choices,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  Map<String, dynamic> choices, @TimestampConverter()  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _QuizAnswers():
return $default(_that.id,_that.choices,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  Map<String, dynamic> choices, @TimestampConverter()  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _QuizAnswers() when $default != null:
return $default(_that.id,_that.choices,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _QuizAnswers implements QuizAnswers {
  const _QuizAnswers({required this.id,  Map<String, dynamic> choices = const <String, dynamic>{}, @TimestampConverter() this.createdAt}): _choices = choices;
  factory _QuizAnswers.fromJson(Map<String, dynamic> json) => _$QuizAnswersFromJson(json);

/// The answering user's uid.
@override final  String id;
 final  Map<String, dynamic> _choices;
@override@JsonKey() Map<String, dynamic> get choices {
  if (_choices is EqualUnmodifiableMapView) return _choices;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_choices);
}

@override@TimestampConverter() final  DateTime? createdAt;

/// Create a copy of QuizAnswers
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$QuizAnswersCopyWith<_QuizAnswers> get copyWith => __$QuizAnswersCopyWithImpl<_QuizAnswers>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$QuizAnswersToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _QuizAnswers&&(identical(other.id, id) || other.id == id)&&const DeepCollectionEquality().equals(other.choices, _choices)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,const DeepCollectionEquality().hash(_choices),createdAt);
}

@override
String toString() {
    return 'QuizAnswers(id: $id, choices: $choices, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$QuizAnswersCopyWith<$Res> implements $QuizAnswersCopyWith<$Res> {
  factory _$QuizAnswersCopyWith(_QuizAnswers value, $Res Function(_QuizAnswers) _then) = __$QuizAnswersCopyWithImpl;
@override @useResult
$Res call({
 String id, Map<String, dynamic> choices,@TimestampConverter() DateTime? createdAt
});




}
/// @nodoc
class __$QuizAnswersCopyWithImpl<$Res>
    implements _$QuizAnswersCopyWith<$Res> {
  __$QuizAnswersCopyWithImpl(this._self, this._then);

  final _QuizAnswers _self;
  final $Res Function(_QuizAnswers) _then;

/// Create a copy of QuizAnswers
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? choices = null,Object? createdAt = freezed,}) {
  return _then(_QuizAnswers(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,choices: null == choices ? _self._choices : choices // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
