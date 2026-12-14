import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/firebase/timestamp_converter.dart';

part 'chat_message.freezed.dart';
part 'chat_message.g.dart';

/// What a message holds. [unknown] is anything a newer version of the app may send: shown as "unsupported",
/// never a crash.
enum ChatMessageKind { text, photo, unknown }

/// The most a text message can hold, in UTF-16 code units: Dart's `String.length`, which is exactly how the
/// rules count (an emoji is two, a Bengali or Latin letter is one).
const chatMaxText = 2000;

/// How many messages the live page holds, and how many each "load older" fetches.
const chatPageSize = 30;

/// One message in `couples/{cid}/messages/{id}`. Immutable once sent.
@freezed
abstract class ChatMessage with _$ChatMessage {
  const ChatMessage._();

  const factory ChatMessage({
    required String id,
    required String authorId,
    @JsonKey(unknownEnumValue: ChatMessageKind.unknown)
    @Default(ChatMessageKind.text)
    ChatMessageKind kind,
    String? text,
    String? mediaUrl,
    String? mediaPath,
    int? width,
    int? height,

    /// Null while the server has not stamped it yet (a message I just sent).
    @TimestampConverter() DateTime? createdAt,

    /// True while this phone has not had the write confirmed by the server (sending). Set by the repository.
    @JsonKey(includeFromJson: false, includeToJson: false)
    @Default(false)
    bool pending,
  }) = _ChatMessage;

  factory ChatMessage.fromJson(Map<String, dynamic> json) =>
      _$ChatMessageFromJson(json);

  bool isMine(String uid) => authorId == uid;
}

/// Per person, `couples/{cid}/chatState/{uid}`: when they last had the chat open, and whether they muted it.
@freezed
abstract class ChatState with _$ChatState {
  const factory ChatState({
    @TimestampConverter() DateTime? lastReadAt,
    @Default(false) bool muted,
  }) = _ChatState;

  factory ChatState.fromJson(Map<String, dynamic> json) =>
      _$ChatStateFromJson(json);
}
