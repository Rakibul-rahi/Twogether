import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:json_annotation/json_annotation.dart';

/// Reads Firestore [Timestamp]s (and pending server timestamps, which arrive as null).
class TimestampConverter implements JsonConverter<DateTime?, Object?> {
  const TimestampConverter();

  @override
  DateTime? fromJson(Object? json) => switch (json) {
        Timestamp t => t.toDate(),
        DateTime d => d,
        String s => DateTime.tryParse(s),
        int ms => DateTime.fromMillisecondsSinceEpoch(ms),
        _ => null,
      };

  @override
  Object? toJson(DateTime? date) => date == null ? null : Timestamp.fromDate(date);
}

extension DocToJson on DocumentSnapshot<Map<String, dynamic>> {
  /// Document data with its id merged in, ready for `Model.fromJson`.
  Map<String, dynamic> dataWithId() => {...?data(), 'id': id};
}
