import 'chat_message.dart';

/// The unread badge: how many of the partner's messages are newer than my last read, counted in the live
/// latest-[chatPageSize] page, and "30+" when the whole page is unread.
class ChatUnread {
  const ChatUnread(this.count, {this.capped = false});

  static const none = ChatUnread(0);

  final int count;

  /// The page is full of unread messages, so there may be more than [count].
  final bool capped;

  bool get hasUnread => count > 0;

  String get label => capped ? '$count+' : '$count';

  @override
  bool operator ==(Object other) =>
      other is ChatUnread && other.count == count && other.capped == capped;

  @override
  int get hashCode => Object.hash(count, capped);

  @override
  String toString() => 'ChatUnread($label)';
}

/// Counts the unread messages in [page] (the newest [chatPageSize] messages, newest first). Only the partner's
/// messages count, and only ones newer than [lastReadAt] (everything counts if I have never read). A message
/// that was unsent is simply not in the page any more, and the page refills from older ones, so the count can
/// never include something that no longer exists. There is no stored counter to go stale.
ChatUnread unreadInPage(
  List<ChatMessage> page, {
  required String myUid,
  required DateTime? lastReadAt,
}) {
  var count = 0;
  for (final m in page) {
    if (m.isMine(myUid) || m.pending) continue;
    final at = m.createdAt;
    if (at == null) continue;
    if (lastReadAt == null || at.isAfter(lastReadAt)) count++;
  }
  return ChatUnread(
    count,
    capped: page.length >= chatPageSize && count >= chatPageSize,
  );
}

/// The id of my newest message that the partner has read ("Seen" goes under it), or null.
/// [messages] are newest first. Messages still sending can't have been seen.
String? seenMessageId(
  List<ChatMessage> messages, {
  required String myUid,
  required DateTime? partnerLastReadAt,
}) {
  if (partnerLastReadAt == null) return null;
  for (final m in messages) {
    if (!m.isMine(myUid) || m.pending) continue;
    final at = m.createdAt;
    if (at != null && !at.isAfter(partnerLastReadAt)) return m.id;
  }
  return null;
}
