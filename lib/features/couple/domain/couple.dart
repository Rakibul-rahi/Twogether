import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/firebase/timestamp_converter.dart';

part 'couple.freezed.dart';
part 'couple.g.dart';

@freezed
abstract class Couple with _$Couple {
  const Couple._();

  const factory Couple({
    required String id,
    @Default(<String>[]) List<String> members,
    @Default('active') String status,
    @TimestampConverter() DateTime? createdAt,
    @TimestampConverter() DateTime? relationshipStart,
    @TimestampConverter() DateTime? nextVisitAt,
  }) = _Couple;

  factory Couple.fromJson(Map<String, dynamic> json) => _$CoupleFromJson(json);

  String? partnerOf(String uid) => members.where((m) => m != uid).firstOrNull;
}
