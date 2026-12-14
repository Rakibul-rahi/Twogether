// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'call.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_CallCandidate _$CallCandidateFromJson(Map<String, dynamic> json) =>
    _CallCandidate(
      candidate: json['candidate'] as String,
      sdpMid: json['sdpMid'] as String?,
      sdpMLineIndex: (json['sdpMLineIndex'] as num?)?.toInt(),
    );

Map<String, dynamic> _$CallCandidateToJson(_CallCandidate instance) =>
    <String, dynamic>{
      'candidate': instance.candidate,
      'sdpMid': instance.sdpMid,
      'sdpMLineIndex': instance.sdpMLineIndex,
    };

_Call _$CallFromJson(Map<String, dynamic> json) => _Call(
  id: json['id'] as String,
  callerId: json['callerId'] as String,
  calleeId: json['calleeId'] as String,
  type:
      $enumDecodeNullable(
        _$CallTypeEnumMap,
        json['type'],
        unknownValue: CallType.audio,
      ) ??
      CallType.audio,
  status:
      $enumDecodeNullable(
        _$CallStatusEnumMap,
        json['status'],
        unknownValue: CallStatus.unknown,
      ) ??
      CallStatus.unknown,
  offer: json['offer'] as String?,
  answer: json['answer'] as String?,
  callerCandidates:
      (json['callerCandidates'] as List<dynamic>?)
          ?.map((e) => CallCandidate.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  calleeCandidates:
      (json['calleeCandidates'] as List<dynamic>?)
          ?.map((e) => CallCandidate.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
  answeredAt: const TimestampConverter().fromJson(json['answeredAt']),
  endedAt: const TimestampConverter().fromJson(json['endedAt']),
  endedBy: json['endedBy'] as String?,
  endReason: $enumDecodeNullable(
    _$CallEndReasonEnumMap,
    json['endReason'],
    unknownValue: CallEndReason.error,
  ),
);

Map<String, dynamic> _$CallToJson(_Call instance) => <String, dynamic>{
  'id': instance.id,
  'callerId': instance.callerId,
  'calleeId': instance.calleeId,
  'type': _$CallTypeEnumMap[instance.type]!,
  'status': _$CallStatusEnumMap[instance.status]!,
  'offer': instance.offer,
  'answer': instance.answer,
  'callerCandidates': instance.callerCandidates,
  'calleeCandidates': instance.calleeCandidates,
  'createdAt': const TimestampConverter().toJson(instance.createdAt),
  'answeredAt': const TimestampConverter().toJson(instance.answeredAt),
  'endedAt': const TimestampConverter().toJson(instance.endedAt),
  'endedBy': instance.endedBy,
  'endReason': _$CallEndReasonEnumMap[instance.endReason],
};

const _$CallTypeEnumMap = {CallType.audio: 'audio', CallType.video: 'video'};

const _$CallStatusEnumMap = {
  CallStatus.ringing: 'ringing',
  CallStatus.accepted: 'accepted',
  CallStatus.ended: 'ended',
  CallStatus.declined: 'declined',
  CallStatus.busy: 'busy',
  CallStatus.cancelled: 'cancelled',
  CallStatus.missed: 'missed',
  CallStatus.unknown: 'unknown',
};

const _$CallEndReasonEnumMap = {
  CallEndReason.hangup: 'hangup',
  CallEndReason.network: 'network',
  CallEndReason.error: 'error',
};
