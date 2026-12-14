// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'call.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$CallCandidate {

 String get candidate; String? get sdpMid; int? get sdpMLineIndex;
/// Create a copy of CallCandidate
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CallCandidateCopyWith<CallCandidate> get copyWith => _$CallCandidateCopyWithImpl<CallCandidate>(this as CallCandidate, _$identity);

  /// Serializes this CallCandidate to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CallCandidate;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CallCandidate&&(identical(other.candidate, _this.candidate) || other.candidate == _this.candidate)&&(identical(other.sdpMid, _this.sdpMid) || other.sdpMid == _this.sdpMid)&&(identical(other.sdpMLineIndex, _this.sdpMLineIndex) || other.sdpMLineIndex == _this.sdpMLineIndex));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CallCandidate;
  return Object.hash(runtimeType,_this.candidate,_this.sdpMid,_this.sdpMLineIndex);
}

@override
String toString() {
  final _this = this as CallCandidate;
  return 'CallCandidate(candidate: ${_this.candidate}, sdpMid: ${_this.sdpMid}, sdpMLineIndex: ${_this.sdpMLineIndex})';
}


}

/// @nodoc
abstract mixin class $CallCandidateCopyWith<$Res>  {
  factory $CallCandidateCopyWith(CallCandidate value, $Res Function(CallCandidate) _then) = _$CallCandidateCopyWithImpl;
@useResult
$Res call({
 String candidate, String? sdpMid, int? sdpMLineIndex
});




}
/// @nodoc
class _$CallCandidateCopyWithImpl<$Res>
    implements $CallCandidateCopyWith<$Res> {
  _$CallCandidateCopyWithImpl(this._self, this._then);

  final CallCandidate _self;
  final $Res Function(CallCandidate) _then;

/// Create a copy of CallCandidate
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? candidate = null,Object? sdpMid = freezed,Object? sdpMLineIndex = freezed,}) {
  return _then(CallCandidate(
candidate: null == candidate ? _self.candidate : candidate // ignore: cast_nullable_to_non_nullable
as String,sdpMid: freezed == sdpMid ? _self.sdpMid : sdpMid // ignore: cast_nullable_to_non_nullable
as String?,sdpMLineIndex: freezed == sdpMLineIndex ? _self.sdpMLineIndex : sdpMLineIndex // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [CallCandidate].
extension CallCandidatePatterns on CallCandidate {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CallCandidate value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CallCandidate() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CallCandidate value)  $default,){
final _that = this;
switch (_that) {
case _CallCandidate():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CallCandidate value)?  $default,){
final _that = this;
switch (_that) {
case _CallCandidate() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String candidate,  String? sdpMid,  int? sdpMLineIndex)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CallCandidate() when $default != null:
return $default(_that.candidate,_that.sdpMid,_that.sdpMLineIndex);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String candidate,  String? sdpMid,  int? sdpMLineIndex)  $default,) {final _that = this;
switch (_that) {
case _CallCandidate():
return $default(_that.candidate,_that.sdpMid,_that.sdpMLineIndex);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String candidate,  String? sdpMid,  int? sdpMLineIndex)?  $default,) {final _that = this;
switch (_that) {
case _CallCandidate() when $default != null:
return $default(_that.candidate,_that.sdpMid,_that.sdpMLineIndex);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CallCandidate implements CallCandidate {
  const _CallCandidate({required this.candidate, this.sdpMid, this.sdpMLineIndex});
  factory _CallCandidate.fromJson(Map<String, dynamic> json) => _$CallCandidateFromJson(json);

@override final  String candidate;
@override final  String? sdpMid;
@override final  int? sdpMLineIndex;

/// Create a copy of CallCandidate
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CallCandidateCopyWith<_CallCandidate> get copyWith => __$CallCandidateCopyWithImpl<_CallCandidate>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CallCandidateToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CallCandidate&&(identical(other.candidate, candidate) || other.candidate == candidate)&&(identical(other.sdpMid, sdpMid) || other.sdpMid == sdpMid)&&(identical(other.sdpMLineIndex, sdpMLineIndex) || other.sdpMLineIndex == sdpMLineIndex));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,candidate,sdpMid,sdpMLineIndex);
}

@override
String toString() {
    return 'CallCandidate(candidate: $candidate, sdpMid: $sdpMid, sdpMLineIndex: $sdpMLineIndex)';
}


}

/// @nodoc
abstract mixin class _$CallCandidateCopyWith<$Res> implements $CallCandidateCopyWith<$Res> {
  factory _$CallCandidateCopyWith(_CallCandidate value, $Res Function(_CallCandidate) _then) = __$CallCandidateCopyWithImpl;
@override @useResult
$Res call({
 String candidate, String? sdpMid, int? sdpMLineIndex
});




}
/// @nodoc
class __$CallCandidateCopyWithImpl<$Res>
    implements _$CallCandidateCopyWith<$Res> {
  __$CallCandidateCopyWithImpl(this._self, this._then);

  final _CallCandidate _self;
  final $Res Function(_CallCandidate) _then;

/// Create a copy of CallCandidate
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? candidate = null,Object? sdpMid = freezed,Object? sdpMLineIndex = freezed,}) {
  return _then(_CallCandidate(
candidate: null == candidate ? _self.candidate : candidate // ignore: cast_nullable_to_non_nullable
as String,sdpMid: freezed == sdpMid ? _self.sdpMid : sdpMid // ignore: cast_nullable_to_non_nullable
as String?,sdpMLineIndex: freezed == sdpMLineIndex ? _self.sdpMLineIndex : sdpMLineIndex // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}


/// @nodoc
mixin _$Call {

 String get id; String get callerId; String get calleeId;@JsonKey(unknownEnumValue: CallType.audio) CallType get type;@JsonKey(unknownEnumValue: CallStatus.unknown) CallStatus get status;/// The caller's SDP offer, and the callee's SDP answer once they picked up.
 String? get offer; String? get answer; List<CallCandidate> get callerCandidates; List<CallCandidate> get calleeCandidates;/// Null only for a call I just started that the server hasn't stamped yet.
@TimestampConverter() DateTime? get createdAt;@TimestampConverter() DateTime? get answeredAt;@TimestampConverter() DateTime? get endedAt;/// Who ended it. Missing when the Worker closed it (busy, or abandoned while ringing).
 String? get endedBy;@JsonKey(unknownEnumValue: CallEndReason.error) CallEndReason? get endReason;
/// Create a copy of Call
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CallCopyWith<Call> get copyWith => _$CallCopyWithImpl<Call>(this as Call, _$identity);

  /// Serializes this Call to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Call;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Call&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.callerId, _this.callerId) || other.callerId == _this.callerId)&&(identical(other.calleeId, _this.calleeId) || other.calleeId == _this.calleeId)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.offer, _this.offer) || other.offer == _this.offer)&&(identical(other.answer, _this.answer) || other.answer == _this.answer)&&const DeepCollectionEquality().equals(other.callerCandidates, _this.callerCandidates)&&const DeepCollectionEquality().equals(other.calleeCandidates, _this.calleeCandidates)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.answeredAt, _this.answeredAt) || other.answeredAt == _this.answeredAt)&&(identical(other.endedAt, _this.endedAt) || other.endedAt == _this.endedAt)&&(identical(other.endedBy, _this.endedBy) || other.endedBy == _this.endedBy)&&(identical(other.endReason, _this.endReason) || other.endReason == _this.endReason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Call;
  return Object.hash(runtimeType,_this.id,_this.callerId,_this.calleeId,_this.type,_this.status,_this.offer,_this.answer,const DeepCollectionEquality().hash(_this.callerCandidates),const DeepCollectionEquality().hash(_this.calleeCandidates),_this.createdAt,_this.answeredAt,_this.endedAt,_this.endedBy,_this.endReason);
}

@override
String toString() {
  final _this = this as Call;
  return 'Call(id: ${_this.id}, callerId: ${_this.callerId}, calleeId: ${_this.calleeId}, type: ${_this.type}, status: ${_this.status}, offer: ${_this.offer}, answer: ${_this.answer}, callerCandidates: ${_this.callerCandidates}, calleeCandidates: ${_this.calleeCandidates}, createdAt: ${_this.createdAt}, answeredAt: ${_this.answeredAt}, endedAt: ${_this.endedAt}, endedBy: ${_this.endedBy}, endReason: ${_this.endReason})';
}


}

/// @nodoc
abstract mixin class $CallCopyWith<$Res>  {
  factory $CallCopyWith(Call value, $Res Function(Call) _then) = _$CallCopyWithImpl;
@useResult
$Res call({
 String id, String callerId, String calleeId,@JsonKey(unknownEnumValue: CallType.audio) CallType type,@JsonKey(unknownEnumValue: CallStatus.unknown) CallStatus status, String? offer, String? answer, List<CallCandidate> callerCandidates, List<CallCandidate> calleeCandidates,@TimestampConverter() DateTime? createdAt,@TimestampConverter() DateTime? answeredAt,@TimestampConverter() DateTime? endedAt, String? endedBy,@JsonKey(unknownEnumValue: CallEndReason.error) CallEndReason? endReason
});




}
/// @nodoc
class _$CallCopyWithImpl<$Res>
    implements $CallCopyWith<$Res> {
  _$CallCopyWithImpl(this._self, this._then);

  final Call _self;
  final $Res Function(Call) _then;

/// Create a copy of Call
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? callerId = null,Object? calleeId = null,Object? type = null,Object? status = null,Object? offer = freezed,Object? answer = freezed,Object? callerCandidates = null,Object? calleeCandidates = null,Object? createdAt = freezed,Object? answeredAt = freezed,Object? endedAt = freezed,Object? endedBy = freezed,Object? endReason = freezed,}) {
  return _then(Call(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,callerId: null == callerId ? _self.callerId : callerId // ignore: cast_nullable_to_non_nullable
as String,calleeId: null == calleeId ? _self.calleeId : calleeId // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as CallType,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as CallStatus,offer: freezed == offer ? _self.offer : offer // ignore: cast_nullable_to_non_nullable
as String?,answer: freezed == answer ? _self.answer : answer // ignore: cast_nullable_to_non_nullable
as String?,callerCandidates: null == callerCandidates ? _self.callerCandidates : callerCandidates // ignore: cast_nullable_to_non_nullable
as List<CallCandidate>,calleeCandidates: null == calleeCandidates ? _self.calleeCandidates : calleeCandidates // ignore: cast_nullable_to_non_nullable
as List<CallCandidate>,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,answeredAt: freezed == answeredAt ? _self.answeredAt : answeredAt // ignore: cast_nullable_to_non_nullable
as DateTime?,endedAt: freezed == endedAt ? _self.endedAt : endedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,endedBy: freezed == endedBy ? _self.endedBy : endedBy // ignore: cast_nullable_to_non_nullable
as String?,endReason: freezed == endReason ? _self.endReason : endReason // ignore: cast_nullable_to_non_nullable
as CallEndReason?,
  ));
}

}


/// Adds pattern-matching-related methods to [Call].
extension CallPatterns on Call {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Call value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Call() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Call value)  $default,){
final _that = this;
switch (_that) {
case _Call():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Call value)?  $default,){
final _that = this;
switch (_that) {
case _Call() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String callerId,  String calleeId, @JsonKey(unknownEnumValue: CallType.audio)  CallType type, @JsonKey(unknownEnumValue: CallStatus.unknown)  CallStatus status,  String? offer,  String? answer,  List<CallCandidate> callerCandidates,  List<CallCandidate> calleeCandidates, @TimestampConverter()  DateTime? createdAt, @TimestampConverter()  DateTime? answeredAt, @TimestampConverter()  DateTime? endedAt,  String? endedBy, @JsonKey(unknownEnumValue: CallEndReason.error)  CallEndReason? endReason)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Call() when $default != null:
return $default(_that.id,_that.callerId,_that.calleeId,_that.type,_that.status,_that.offer,_that.answer,_that.callerCandidates,_that.calleeCandidates,_that.createdAt,_that.answeredAt,_that.endedAt,_that.endedBy,_that.endReason);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String callerId,  String calleeId, @JsonKey(unknownEnumValue: CallType.audio)  CallType type, @JsonKey(unknownEnumValue: CallStatus.unknown)  CallStatus status,  String? offer,  String? answer,  List<CallCandidate> callerCandidates,  List<CallCandidate> calleeCandidates, @TimestampConverter()  DateTime? createdAt, @TimestampConverter()  DateTime? answeredAt, @TimestampConverter()  DateTime? endedAt,  String? endedBy, @JsonKey(unknownEnumValue: CallEndReason.error)  CallEndReason? endReason)  $default,) {final _that = this;
switch (_that) {
case _Call():
return $default(_that.id,_that.callerId,_that.calleeId,_that.type,_that.status,_that.offer,_that.answer,_that.callerCandidates,_that.calleeCandidates,_that.createdAt,_that.answeredAt,_that.endedAt,_that.endedBy,_that.endReason);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String callerId,  String calleeId, @JsonKey(unknownEnumValue: CallType.audio)  CallType type, @JsonKey(unknownEnumValue: CallStatus.unknown)  CallStatus status,  String? offer,  String? answer,  List<CallCandidate> callerCandidates,  List<CallCandidate> calleeCandidates, @TimestampConverter()  DateTime? createdAt, @TimestampConverter()  DateTime? answeredAt, @TimestampConverter()  DateTime? endedAt,  String? endedBy, @JsonKey(unknownEnumValue: CallEndReason.error)  CallEndReason? endReason)?  $default,) {final _that = this;
switch (_that) {
case _Call() when $default != null:
return $default(_that.id,_that.callerId,_that.calleeId,_that.type,_that.status,_that.offer,_that.answer,_that.callerCandidates,_that.calleeCandidates,_that.createdAt,_that.answeredAt,_that.endedAt,_that.endedBy,_that.endReason);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Call extends Call {
  const _Call({required this.id, required this.callerId, required this.calleeId, @JsonKey(unknownEnumValue: CallType.audio) this.type = CallType.audio, @JsonKey(unknownEnumValue: CallStatus.unknown) this.status = CallStatus.unknown, this.offer, this.answer,  List<CallCandidate> callerCandidates = const [],  List<CallCandidate> calleeCandidates = const [], @TimestampConverter() this.createdAt, @TimestampConverter() this.answeredAt, @TimestampConverter() this.endedAt, this.endedBy, @JsonKey(unknownEnumValue: CallEndReason.error) this.endReason}): _callerCandidates = callerCandidates,_calleeCandidates = calleeCandidates,super._();
  factory _Call.fromJson(Map<String, dynamic> json) => _$CallFromJson(json);

@override final  String id;
@override final  String callerId;
@override final  String calleeId;
@override@JsonKey(unknownEnumValue: CallType.audio) final  CallType type;
@override@JsonKey(unknownEnumValue: CallStatus.unknown) final  CallStatus status;
/// The caller's SDP offer, and the callee's SDP answer once they picked up.
@override final  String? offer;
@override final  String? answer;
 final  List<CallCandidate> _callerCandidates;
@override@JsonKey() List<CallCandidate> get callerCandidates {
  if (_callerCandidates is EqualUnmodifiableListView) return _callerCandidates;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_callerCandidates);
}

 final  List<CallCandidate> _calleeCandidates;
@override@JsonKey() List<CallCandidate> get calleeCandidates {
  if (_calleeCandidates is EqualUnmodifiableListView) return _calleeCandidates;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_calleeCandidates);
}

/// Null only for a call I just started that the server hasn't stamped yet.
@override@TimestampConverter() final  DateTime? createdAt;
@override@TimestampConverter() final  DateTime? answeredAt;
@override@TimestampConverter() final  DateTime? endedAt;
/// Who ended it. Missing when the Worker closed it (busy, or abandoned while ringing).
@override final  String? endedBy;
@override@JsonKey(unknownEnumValue: CallEndReason.error) final  CallEndReason? endReason;

/// Create a copy of Call
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CallCopyWith<_Call> get copyWith => __$CallCopyWithImpl<_Call>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CallToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Call&&(identical(other.id, id) || other.id == id)&&(identical(other.callerId, callerId) || other.callerId == callerId)&&(identical(other.calleeId, calleeId) || other.calleeId == calleeId)&&(identical(other.type, type) || other.type == type)&&(identical(other.status, status) || other.status == status)&&(identical(other.offer, offer) || other.offer == offer)&&(identical(other.answer, answer) || other.answer == answer)&&const DeepCollectionEquality().equals(other.callerCandidates, _callerCandidates)&&const DeepCollectionEquality().equals(other.calleeCandidates, _calleeCandidates)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.answeredAt, answeredAt) || other.answeredAt == answeredAt)&&(identical(other.endedAt, endedAt) || other.endedAt == endedAt)&&(identical(other.endedBy, endedBy) || other.endedBy == endedBy)&&(identical(other.endReason, endReason) || other.endReason == endReason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,callerId,calleeId,type,status,offer,answer,const DeepCollectionEquality().hash(_callerCandidates),const DeepCollectionEquality().hash(_calleeCandidates),createdAt,answeredAt,endedAt,endedBy,endReason);
}

@override
String toString() {
    return 'Call(id: $id, callerId: $callerId, calleeId: $calleeId, type: $type, status: $status, offer: $offer, answer: $answer, callerCandidates: $callerCandidates, calleeCandidates: $calleeCandidates, createdAt: $createdAt, answeredAt: $answeredAt, endedAt: $endedAt, endedBy: $endedBy, endReason: $endReason)';
}


}

/// @nodoc
abstract mixin class _$CallCopyWith<$Res> implements $CallCopyWith<$Res> {
  factory _$CallCopyWith(_Call value, $Res Function(_Call) _then) = __$CallCopyWithImpl;
@override @useResult
$Res call({
 String id, String callerId, String calleeId,@JsonKey(unknownEnumValue: CallType.audio) CallType type,@JsonKey(unknownEnumValue: CallStatus.unknown) CallStatus status, String? offer, String? answer, List<CallCandidate> callerCandidates, List<CallCandidate> calleeCandidates,@TimestampConverter() DateTime? createdAt,@TimestampConverter() DateTime? answeredAt,@TimestampConverter() DateTime? endedAt, String? endedBy,@JsonKey(unknownEnumValue: CallEndReason.error) CallEndReason? endReason
});




}
/// @nodoc
class __$CallCopyWithImpl<$Res>
    implements _$CallCopyWith<$Res> {
  __$CallCopyWithImpl(this._self, this._then);

  final _Call _self;
  final $Res Function(_Call) _then;

/// Create a copy of Call
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? callerId = null,Object? calleeId = null,Object? type = null,Object? status = null,Object? offer = freezed,Object? answer = freezed,Object? callerCandidates = null,Object? calleeCandidates = null,Object? createdAt = freezed,Object? answeredAt = freezed,Object? endedAt = freezed,Object? endedBy = freezed,Object? endReason = freezed,}) {
  return _then(_Call(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,callerId: null == callerId ? _self.callerId : callerId // ignore: cast_nullable_to_non_nullable
as String,calleeId: null == calleeId ? _self.calleeId : calleeId // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as CallType,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as CallStatus,offer: freezed == offer ? _self.offer : offer // ignore: cast_nullable_to_non_nullable
as String?,answer: freezed == answer ? _self.answer : answer // ignore: cast_nullable_to_non_nullable
as String?,callerCandidates: null == callerCandidates ? _self._callerCandidates : callerCandidates // ignore: cast_nullable_to_non_nullable
as List<CallCandidate>,calleeCandidates: null == calleeCandidates ? _self._calleeCandidates : calleeCandidates // ignore: cast_nullable_to_non_nullable
as List<CallCandidate>,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,answeredAt: freezed == answeredAt ? _self.answeredAt : answeredAt // ignore: cast_nullable_to_non_nullable
as DateTime?,endedAt: freezed == endedAt ? _self.endedAt : endedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,endedBy: freezed == endedBy ? _self.endedBy : endedBy // ignore: cast_nullable_to_non_nullable
as String?,endReason: freezed == endReason ? _self.endReason : endReason // ignore: cast_nullable_to_non_nullable
as CallEndReason?,
  ));
}


}

// dart format on
