import 'chat_message.dart';

/// A short line for a banner or the lock screen: the first ~[max] characters of a text message with line breaks
/// turned into spaces (an emoji is never cut in half), or a plain sentence for a photo.
String chatPreview(ChatMessage m, {int max = 80}) {
  switch (m.kind) {
    case ChatMessageKind.photo:
      return 'Sent you a photo';
    case ChatMessageKind.unknown:
      return 'Sent you a message';
    case ChatMessageKind.text:
      final text = (m.text ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
      final runes = text.runes.toList(); // whole characters, so an emoji is never cut in half (like the Worker)
      return runes.length > max
          ? '${String.fromCharCodes(runes.take(max)).trimRight()}…'
          : text;
  }
}

/// The partner's messages that just arrived, newest first: in [after] but not [before], newer than everything in
/// [before], recent, and not mine or still sending. Nothing on the first load ([before] null), so opening the app
/// doesn't announce old messages. A message that merely slides into the live page because another one was unsent
/// is older than the newest one already shown, so it is not announced either.
List<ChatMessage> newIncomingMessages(
  List<ChatMessage>? before,
  List<ChatMessage> after, {
  required String myUid,
  required DateTime now,
  Duration maxAge = const Duration(minutes: 2),
}) {
  if (before == null) return const [];
  final known = {for (final m in before) m.id};
  DateTime? newestBefore;
  for (final m in before) {
    final at = m.createdAt;
    if (!m.pending &&
        at != null &&
        (newestBefore == null || at.isAfter(newestBefore))) {
      newestBefore = at;
    }
  }
  return [
    for (final m in after)
      if (!known.contains(m.id) &&
          !m.isMine(myUid) &&
          !m.pending &&
          m.createdAt != null &&
          (newestBefore == null || m.createdAt!.isAfter(newestBefore)) &&
          now.difference(m.createdAt!) <= maxAge)
        m,
  ];
}
