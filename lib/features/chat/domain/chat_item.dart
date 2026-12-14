import 'chat_message.dart';

/// Where one of my messages is on its way.
enum SendState {
  /// Uploading the photo, or waiting for the server to confirm.
  sending,

  /// The server has it.
  sent,

  /// It did not go out. The person can retry or discard it.
  notSent,
}

/// A message this phone is still sending (or failed to send), kept in memory. Once the server has it, the live
/// page takes over and this is dropped.
class OutgoingMessage {
  const OutgoingMessage({
    required this.id,
    required this.kind,
    required this.startedAt,
    this.text,
    this.filePath,
    this.width,
    this.height,
    this.failed = false,
  });

  final String id;
  final ChatMessageKind kind;
  final DateTime startedAt;
  final String? text;

  /// The picture on this phone, for a photo.
  final String? filePath;
  final int? width;
  final int? height;
  final bool failed;

  OutgoingMessage copyWith({bool? failed}) => OutgoingMessage(
    id: id,
    kind: kind,
    startedAt: startedAt,
    text: text,
    filePath: filePath,
    width: width,
    height: height,
    failed: failed ?? this.failed,
  );
}

/// One row of the conversation, whether it came from the server or is still being sent.
class ChatItem {
  const ChatItem({
    required this.id,
    required this.authorId,
    required this.kind,
    required this.state,
    this.text,
    this.mediaUrl,
    this.localPath,
    this.width,
    this.height,
    this.createdAt,
  });

  factory ChatItem.fromMessage(ChatMessage m) => ChatItem(
    id: m.id,
    authorId: m.authorId,
    kind: m.kind,
    state: m.pending ? SendState.sending : SendState.sent,
    text: m.text,
    mediaUrl: m.mediaUrl,
    width: m.width,
    height: m.height,
    createdAt: m.createdAt,
  );

  factory ChatItem.fromOutgoing(OutgoingMessage o, {required String myUid}) =>
      ChatItem(
        id: o.id,
        authorId: myUid,
        kind: o.kind,
        state: o.failed ? SendState.notSent : SendState.sending,
        text: o.text,
        localPath: o.filePath,
        width: o.width,
        height: o.height,
        createdAt: o.startedAt,
      );

  final String id;
  final String authorId;
  final ChatMessageKind kind;
  final SendState state;
  final String? text;
  final String? mediaUrl;

  /// A picture still on this phone (not uploaded yet), shown instead of [mediaUrl].
  final String? localPath;
  final int? width;
  final int? height;

  /// Null while the server has not stamped it.
  final DateTime? createdAt;

  bool isMine(String uid) => authorId == uid;
}
