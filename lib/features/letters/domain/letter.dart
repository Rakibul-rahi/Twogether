import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/firebase/timestamp_converter.dart';

part 'letter.freezed.dart';
part 'letter.g.dart';

/// `date`: unlocks automatically at [Letter.unlockAt] (Cloud Function).
/// `mood`: "Open when you miss me" — recipient can open it whenever they feel that way.
enum UnlockType { date, mood }

enum LetterStatus { sealed, unlocked, opened }

/// Envelope metadata, readable by both partners. The body lives in `letterContents`,
/// which security rules hide from the recipient until the letter is opened.
@freezed
abstract class Letter with _$Letter {
  const factory Letter({
    required String id,
    required String authorId,
    required String recipientId,
    required String title,
    required UnlockType unlockType,
    @Default(LetterStatus.sealed) LetterStatus status,
    @TimestampConverter() DateTime? unlockAt,
    @TimestampConverter() DateTime? createdAt,
    @TimestampConverter() DateTime? openedAt,
    /// The sealed message the partner left with their invite code.
    @Default(false) bool fromInvite,
  }) = _Letter;

  factory Letter.fromJson(Map<String, dynamic> json) => _$LetterFromJson(json);
}

@freezed
abstract class LetterContent with _$LetterContent {
  const factory LetterContent({
    required String id,
    required String authorId,
    required String body,
  }) = _LetterContent;

  factory LetterContent.fromJson(Map<String, dynamic> json) => _$LetterContentFromJson(json);
}
