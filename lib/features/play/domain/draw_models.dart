import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/firebase/timestamp_converter.dart';

part 'draw_models.freezed.dart';
part 'draw_models.g.dart';

enum DrawRoundStatus { drawing, solved, timeout, unknown }

/// One round of Draw & Guess (`…/gameSessions/{id}/rounds/{n}`, id = the round number from 0).
@freezed
abstract class DrawRound with _$DrawRound {
  const DrawRound._();

  const factory DrawRound({
    required String id,
    required String drawerId,
    @JsonKey(unknownEnumValue: DrawRoundStatus.unknown)
    @Default(DrawRoundStatus.drawing)
    DrawRoundStatus status,

    /// Server time the round began; null for a moment on the phone that just created it.
    @TimestampConverter() DateTime? startedAt,
    @TimestampConverter() DateTime? solvedAt,
    @TimestampConverter() DateTime? endedAt,
  }) = _DrawRound;

  factory DrawRound.fromJson(Map<String, dynamic> json) =>
      _$DrawRoundFromJson(json);

  int get number => int.tryParse(id) ?? 0;
  bool get isOver => status != DrawRoundStatus.drawing;
}

/// One pen stroke of the drawing (`…/rounds/{n}/strokes/{k}`): colour and width as palette positions,
/// points as x,y integer pairs in thousandths of the canvas side.
@freezed
abstract class DrawStroke with _$DrawStroke {
  const factory DrawStroke({
    required String id,
    @Default(0) int n,
    @Default(0) int c,
    @Default(1) int w,
    @Default(<int>[]) List<int> pts,
  }) = _DrawStroke;

  factory DrawStroke.fromJson(Map<String, dynamic> json) =>
      _$DrawStrokeFromJson(json);
}

/// One guess typed by the person who isn't drawing (`…/rounds/{n}/guesses/{id}`).
@freezed
abstract class DrawGuess with _$DrawGuess {
  const factory DrawGuess({
    required String id,
    required String authorId,
    required String text,
    @TimestampConverter() DateTime? createdAt,
  }) = _DrawGuess;

  factory DrawGuess.fromJson(Map<String, dynamic> json) =>
      _$DrawGuessFromJson(json);
}
