import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/firebase/timestamp_converter.dart';

part 'doodle.freezed.dart';
part 'doodle.g.dart';

/// The latest doodle one partner sent (document id = their uid; it is replaced by each new one).
@freezed
abstract class Doodle with _$Doodle {
  const factory Doodle({
    required String id,
    required String authorId,
    required String mediaUrl,
    @Default('') String mediaPath,
    String? caption,
    @TimestampConverter() DateTime? createdAt,
  }) = _Doodle;

  factory Doodle.fromJson(Map<String, dynamic> json) => _$DoodleFromJson(json);
}
