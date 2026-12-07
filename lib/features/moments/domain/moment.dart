import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/firebase/timestamp_converter.dart';

part 'moment.freezed.dart';
part 'moment.g.dart';

enum MomentType { photo, video }

@freezed
abstract class Moment with _$Moment {
  const factory Moment({
    required String id,
    required String authorId,
    required MomentType type,
    required String storagePath,
    required String mediaUrl,
    String? caption,
    /// Author's local day (yyyy-MM-dd) and minute of day, so "Our Day" can line both days up.
    required String localDateKey,
    required int localMinutes,
    @Default(<String, String>{}) Map<String, String> reactions,
    @TimestampConverter() DateTime? createdAt,
  }) = _Moment;

  factory Moment.fromJson(Map<String, dynamic> json) => _$MomentFromJson(json);
}
