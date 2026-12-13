import 'package:couple/features/chat/domain/chat_item.dart';
import 'package:couple/features/chat/domain/chat_message.dart';
import 'package:couple/features/chat/domain/chat_unread.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime(2026, 12, 14, 12);
DateTime at(int s) => t0.add(Duration(seconds: s));

ChatMessage msg(
  String id,
  String author,
  int s, {
  bool pending = false,
  bool noTime = false,
}) => ChatMessage(
  id: id,
  authorId: author,
  text: id,
  createdAt: noTime ? null : at(s),
  pending: pending,
);

void main() {
  group('messages from the server', () {
    test('a text message, a photo message and a missing kind', () {
      final text = ChatMessage.fromJson({
        'id': 'a',
        'authorId': 'u',
        'kind': 'text',
        'text': 'hi',
      });
      expect(text.kind, ChatMessageKind.text);
      expect(text.text, 'hi');
      final photo = ChatMessage.fromJson({
        'id': 'b',
        'authorId': 'u',
        'kind': 'photo',
        'mediaUrl': 'https://x/y.jpg',
        'mediaPath': 'couples/c/chat/u/b',
        'width': 800,
        'height': 600,
      });
      expect(photo.kind, ChatMessageKind.photo);
      expect((photo.width, photo.height), (800, 600));
      expect(
        ChatMessage.fromJson({'id': 'c', 'authorId': 'u', 'text': 'old'}).kind,
        ChatMessageKind.text,
      );
    });

    test(
      'a kind from a newer app version never crashes: it reads as unknown',
      () {
        expect(
          ChatMessage.fromJson({'id': 'a', 'authorId': 'u', 'kind': 'voice'})
              .kind,
          ChatMessageKind.unknown,
        );
      },
    );

    test(
      '"pending" is never read from, or written to, the server document',
      () {
        expect(
          ChatMessage.fromJson({'id': 'a', 'authorId': 'u', 'pending': true})
              .pending,
          isFalse,
        );
        expect(
          const ChatMessage(
            id: 'a',
            authorId: 'u',
            pending: true,
          ).toJson().containsKey('pending'),
          isFalse,
        );
      },
    );

    test('chat state defaults: never read, not muted', () {
      final s = ChatState.fromJson(const {});
      expect((s.lastReadAt, s.muted), (null, false));
      expect(ChatState.fromJson({'muted': true}).muted, isTrue);
    });
  });

  group('unread badge', () {
    List<ChatMessage> page(int n, {String author = 'you'}) => [
      for (var i = n - 1; i >= 0; i--) msg('m$i', author, i),
    ]; // newest first

    test('counts only the partner\'s messages newer than my last read', () {
      final p = [
        msg('m3', 'you', 30),
        msg('m2', 'me', 20),
        msg('m1', 'you', 10),
        msg('m0', 'you', 0),
      ];
      expect(
        unreadInPage(p, myUid: 'me', lastReadAt: at(5)),
        const ChatUnread(2),
      ); // m3, m1
      expect(
        unreadInPage(p, myUid: 'me', lastReadAt: at(15)),
        const ChatUnread(1),
      );
      expect(
        unreadInPage(p, myUid: 'me', lastReadAt: at(100)),
        ChatUnread.none,
      );
    });

    test('never having read counts every message from the partner', () {
      expect(
        unreadInPage(page(5), myUid: 'me', lastReadAt: null),
        const ChatUnread(5),
      );
    });

    test('a message at exactly the read time is read (newer only)', () {
      expect(
        unreadInPage([msg('m1', 'you', 10)], myUid: 'me', lastReadAt: at(10)),
        ChatUnread.none,
      );
      expect(
        unreadInPage([msg('m1', 'you', 11)], myUid: 'me', lastReadAt: at(10)),
        const ChatUnread(1),
      );
    });

    test('my own messages, ones still sending, and ones without a time never count', () {
      final p = [
        msg('a', 'me', 50),
        msg('b', 'you', 0, pending: true, noTime: true),
        msg('c', 'you', 0, noTime: true),
        msg('d', 'you', 40),
      ];
      expect(
        unreadInPage(p, myUid: 'me', lastReadAt: at(10)),
        const ChatUnread(1),
      ); // only d
    });

    test('"30+" only when the whole page of 30 is unread', () {
      expect(
        unreadInPage(page(30), myUid: 'me', lastReadAt: null),
        const ChatUnread(30, capped: true),
      );
      expect(
        unreadInPage(page(30), myUid: 'me', lastReadAt: null).label,
        '30+',
      );
      expect(
        unreadInPage(page(29), myUid: 'me', lastReadAt: null),
        const ChatUnread(29),
      ); // page not full: exact
      expect(unreadInPage(page(29), myUid: 'me', lastReadAt: null).label, '29');
      expect(
        unreadInPage(page(30), myUid: 'me', lastReadAt: at(0)),
        const ChatUnread(29),
      ); // one of the 30 is read
      expect(
        unreadInPage(page(30, author: 'me'), myUid: 'me', lastReadAt: null),
        ChatUnread.none,
      );
    });

    test('hasUnread and the label', () {
      expect(ChatUnread.none.hasUnread, isFalse);
      expect(const ChatUnread(3).hasUnread, isTrue);
      expect(const ChatUnread(3).label, '3');
    });
  });

  group('Seen', () {
    final p = [
      msg('mine3', 'me', 30),
      msg('theirs', 'you', 25),
      msg('mine2', 'me', 20),
      msg('mine1', 'me', 10),
    ];

    test('goes under my newest message the partner has read', () {
      expect(seenMessageId(p, myUid: 'me', partnerLastReadAt: at(22)), 'mine2');
      expect(
        seenMessageId(p, myUid: 'me', partnerLastReadAt: at(100)),
        'mine3',
      );
      expect(
        seenMessageId(p, myUid: 'me', partnerLastReadAt: at(10)),
        'mine1',
      ); // read exactly then
    });

    test('nothing when the partner has not read, or only older than all my messages', () {
      expect(seenMessageId(p, myUid: 'me', partnerLastReadAt: null), isNull);
      expect(seenMessageId(p, myUid: 'me', partnerLastReadAt: at(5)), isNull);
    });

    test('a message still sending can not have been seen, even if it already carries a time', () {
      final sending = [msg('s', 'me', 5, pending: true), msg('mine1', 'me', 0)];
      expect(
        seenMessageId(sending, myUid: 'me', partnerLastReadAt: at(100)),
        'mine1',
      );
      expect(
        seenMessageId(
          [msg('s', 'me', 5, pending: true)],
          myUid: 'me',
          partnerLastReadAt: at(100),
        ),
        isNull,
      );
    });
  });

  group('rows of the conversation', () {
    test('a server message is sent, or sending while the server has not confirmed it', () {
      expect(ChatItem.fromMessage(msg('a', 'me', 1)).state, SendState.sent);
      expect(
        ChatItem.fromMessage(msg('a', 'me', 1, pending: true)).state,
        SendState.sending,
      );
    });

    test('an outgoing message is sending, or not sent once it failed', () {
      final o = OutgoingMessage(
        id: 'p',
        kind: ChatMessageKind.photo,
        startedAt: t0,
        filePath: '/tmp/x.jpg',
        width: 10,
        height: 20,
      );
      final working = ChatItem.fromOutgoing(o, myUid: 'me');
      expect(
        (working.state, working.authorId, working.localPath, working.mediaUrl),
        (SendState.sending, 'me', '/tmp/x.jpg', null),
      );
      expect(
        ChatItem.fromOutgoing(o.copyWith(failed: true), myUid: 'me').state,
        SendState.notSent,
      );
      expect(working.isMine('me'), isTrue);
      expect(working.isMine('you'), isFalse);
    });
  });
}
