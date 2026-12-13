import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/firebase/timestamp_converter.dart';

part 'milestone.freezed.dart';
part 'milestone.g.dart';

/// One entry on the relationship timeline.
@freezed
abstract class Milestone with _$Milestone {
  const factory Milestone({
    required String id,
    required String title,
    @TimestampConverter() DateTime? date,
    String? note,
    /// Cloudinary URL of an album photo.
    String? photoUrl,
    @Default('') String createdBy,
    @TimestampConverter() DateTime? createdAt,
  }) = _Milestone;

  factory Milestone.fromJson(Map<String, dynamic> json) => _$MilestoneFromJson(json);
}
