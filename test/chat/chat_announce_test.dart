import 'package:couple/features/chat/domain/chat_announce.dart';
import 'package:couple/features/chat/domain/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime(2026, 12, 14, 12);
DateTime at(int s) => t0.add(Duration(seconds: s));

ChatMessage msg(
  String id,
  String author,
  int s, {
  String? text,
  ChatMessageKind kind = ChatMessageKind.text,
  bool pending = false,
}) => ChatMessage(
  id: id,
  authorId: author,
  kind: kind,
  text: text ?? id,
  createdAt: pending ? null : at(s),
  pending: pending,
);

void main() {
  group('preview', () {
    test('a short message is shown as it is', () {
      expect(
        chatPreview(msg('a', 'you', 0, text: 'miss you already')),
        'miss you already',
      );
    });

    test('line breaks and runs of spaces become single spaces, and the ends are trimmed', () {
      expect(
        chatPreview(msg('a', 'you', 0, text: '  hello\n\n  there   love \n')),
        'hello there love',
      );
    });

    test('a long message is cut at 80 characters with an ellipsis, and an emoji is never split', () {
      final long = chatPreview(msg('a', 'you', 0, text: 'x' * 200));
      expect(long.runes.length, 81);
      expect(long.endsWith('…'), isTrue);
      final hearts = chatPreview(msg('a', 'you', 0, text: '💞' * 100));
      expect(hearts, '${'💞' * 80}…');
      expect(
        chatPreview(msg('a', 'you', 0, text: 'y' * 80)),
        'y' * 80,
      ); // exactly 80: no ellipsis
    });

    test('a photo and an unknown kind each get a plain sentence', () {
      expect(
        chatPreview(msg('a', 'you', 0, kind: ChatMessageKind.photo)),
        'Sent you a photo',
      );
      expect(
        chatPreview(msg('a', 'you', 0, kind: ChatMessageKind.unknown)),
        'Sent you a message',
      );
    });

    test('matches what the Worker puts in the push for the same text', () {
      // The Worker test uses the same input: line breaks flattened, 80 characters, then an ellipsis.
      final text = 'line one\n\nline   two ${'x' * 200}';
      final p = chatPreview(msg('a', 'you', 0, text: text));
      expect(p.startsWith('line one line two xxx'), isTrue);
      expect(p.runes.length, 81);
    });
  });

  group('which messages get a banner', () {
    final now = at(1000);
    List<ChatMessage> fresh(
      List<ChatMessage>? before,
      List<ChatMessage> after,
    ) => newIncomingMessages(before, after, myUid: 'me', now: now);

    test('nothing on the first load', () {
      expect(fresh(null, [msg('a', 'you', 990)]), isEmpty);
    });

    test('a new message from the partner, newest first', () {
      final before = [msg('a', 'you', 100)];
      final after = [msg('c', 'you', 995), msg('b', 'you', 990), ...before];
      expect(fresh(before, after).map((m) => m.id), ['c', 'b']);
    });

    test('my own messages and ones still sending never do', () {
      final before = <ChatMessage>[];
      expect(fresh(before, [msg('m', 'me', 995)]), isEmpty);
      expect(fresh(before, [msg('p', 'you', 0, pending: true)]), isEmpty);
    });

    test('a message that only slides into the page because another one was unsent is not new, even if it is recent', () {
      // All of these are within the last two minutes, so only "newer than what is already shown" can exclude it.
      final before = [
        msg('c', 'you', 990),
        msg('b', 'you', 985),
        msg('a', 'you', 980),
      ];
      final after = [
        msg('c', 'you', 990),
        msg('a', 'you', 980),
        msg('older', 'you', 975),
      ]; // b unsent, an older one refills
      expect(fresh(before, after), isEmpty);
    });

    test(
      'old messages (a catch-up after the app was away) are not announced',
      () {
        expect(
          fresh(
            [msg('a', 'you', 100)],
            [msg('b', 'you', 800), msg('a', 'you', 100)],
          ),
          isEmpty,
        ); // 200 s old
        expect(
          fresh(
            [msg('a', 'you', 100)],
            [msg('b', 'you', 900), msg('a', 'you', 100)],
          ).map((m) => m.id),
          ['b'],
        ); // 100 s old
      },
    );

    test('an empty chat that gets its first message announces it', () {
      expect(fresh(<ChatMessage>[], [msg('a', 'you', 999)]).map((m) => m.id), [
        'a',
      ]);
    });

    test(
      'a message already seen is not announced again when the page republishes',
      () {
        final page = [msg('b', 'you', 995), msg('a', 'you', 100)];
        expect(fresh(page, page), isEmpty);
      },
    );
  });
}
