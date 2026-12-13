import 'dart:async';

import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/features/chat/application/chat_providers.dart';
import 'package:couple/features/chat/domain/chat_item.dart';
import 'package:couple/features/chat/domain/chat_message.dart';
import 'package:couple/features/chat/domain/chat_unread.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_fakes.dart';

/// Lets chained stream providers pass their values along.
Future<void> settle() async {
  for (var i = 0; i < 8; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late FakeChat chat;
  late ProviderContainer c;
  late List<String> analytics;

  ProviderContainer make({String? coupleId = 'c1'}) {
    final container = ProviderContainer(
      overrides: [
        currentUidProvider.overrideWithValue('me'),
        currentCoupleIdProvider.overrideWithValue(coupleId),
        partnerIdProvider.overrideWithValue('you'),
        chatRepositoryProvider.overrideWithValue(chat),
        analyticsProvider.overrideWithValue(
          AppAnalytics(
            (name, params) async =>
                analytics.add(params == null ? name : '$name $params'),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() {
    chat = FakeChat();
    analytics = [];
    c = make();
  });

  /// Keeps the providers a screen would watch alive.
  Future<void> open() async {
    c.listen(chatHeadProvider, (_, _) {});
    c.listen(myChatStateProvider, (_, _) {});
    c.listen(partnerChatStateProvider, (_, _) {});
    c.listen(chatItemsProvider, (_, _) {});
    c.listen(chatHistoryProvider, (_, _) {});
    c.listen(chatSendProvider, (_, _) {});
    await settle();
  }

  List<ChatItem> items() => c.read(chatItemsProvider).requireValue;
  List<String> ids() => [for (final i in items()) i.id];
  ChatItem item(String id) => items().firstWhere((i) => i.id == id);
  // alice read up to m9 (+ half a second), like the rules test
  final readUpToM9 = FakeChat.base.add(
    const Duration(seconds: 9, milliseconds: 500),
  );

  group('unread badge on the live latest-30 page', () {
    test('counts the partner\'s unread, 25 of 35 with the marker at m9, and nothing until my marker has loaded', () async {
      chat.seedMany(35);
      c.listen(chatHeadProvider, (_, _) {});
      c.listen(chatUnreadProvider, (_, _) {});
      await settle();
      expect(
        c.read(chatUnreadProvider),
        const ChatUnread(30, capped: true),
      ); // never read: the whole page
      chat.setServerState('me', ChatState(lastReadAt: readUpToM9));
      await settle();
      expect(c.read(chatUnreadProvider), const ChatUnread(25));
    });

    test(
      'before my read marker has loaded there is no badge (no flash of "30+")',
      () async {
        final slow = FakeChat()..seedMany(35);
        final container = ProviderContainer(
          overrides: [
            currentUidProvider.overrideWithValue('me'),
            currentCoupleIdProvider.overrideWithValue('c1'),
            partnerIdProvider.overrideWithValue('you'),
            chatRepositoryProvider.overrideWithValue(slow),
            myChatStateProvider.overrideWith((ref) => const Stream.empty()),
          ],
        );
        addTearDown(container.dispose);
        container.listen(chatHeadProvider, (_, _) {});
        container.listen(chatUnreadProvider, (_, _) {});
        await settle();
        expect(container.read(chatUnreadProvider), ChatUnread.none);
      },
    );

    test('unsending an unread message in the page lowers it by exactly one, and the page refills from older', () async {
      chat.seedMany(35);
      chat.setServerState('me', ChatState(lastReadAt: readUpToM9));
      await open();
      expect(c.read(chatUnreadProvider), const ChatUnread(25));
      chat.deleteOnServer('m20');
      await settle();
      expect(c.read(chatHeadProvider).requireValue, hasLength(30));
      expect(
        c.read(chatHeadProvider).requireValue.any((m) => m.id == 'm20'),
        isFalse,
      );
      expect(
        c.read(chatHeadProvider).requireValue.last.id,
        'm4',
      ); // an older, already-read message came in
      expect(
        c.read(chatUnreadProvider),
        const ChatUnread(24),
      ); // not 25, not 26
    });

    test('unsending the newest unread, then all of them, ends at zero with no phantom', () async {
      chat.seedMany(35);
      chat.setServerState('me', ChatState(lastReadAt: readUpToM9));
      await open();
      chat.deleteOnServer('m34');
      await settle();
      expect(c.read(chatUnreadProvider), const ChatUnread(24));
      for (var i = 10; i <= 33; i++) {
        chat.deleteOnServer('m$i');
      }
      await settle();
      expect(c.read(chatUnreadProvider), ChatUnread.none);
      expect(c.read(chatHeadProvider).requireValue, hasLength(10));
    });

    test('with more than 30 unread it stays "30+" after one is unsent, and drops only once fewer remain', () async {
      chat.seedMany(35);
      chat.setServerState('me', const ChatState());
      await open();
      expect(c.read(chatUnreadProvider).capped, isTrue);
      chat.deleteOnServer('m30');
      await settle();
      expect(
        c.read(chatUnreadProvider),
        const ChatUnread(30, capped: true),
      ); // an older unread one refilled the page
      for (final i in [31, 32, 33, 34, 0, 1, 2, 3]) {
        chat.deleteOnServer('m$i');
      }
      await settle();
      expect(
        c.read(chatUnreadProvider),
        const ChatUnread(26),
      ); // 35 - 9 left, none read, page no longer full of unread
      expect(c.read(chatUnreadProvider).label, '26');
    });

    test(
      'my own messages are not unread, and unsending one changes nothing',
      () async {
        chat.seedMany(35, author: (i) => i == 25 ? 'me' : 'you');
        chat.setServerState('me', ChatState(lastReadAt: readUpToM9));
        await open();
        expect(c.read(chatUnreadProvider), const ChatUnread(24));
        chat.deleteOnServer('m25');
        await settle();
        expect(c.read(chatUnreadProvider), const ChatUnread(24));
      },
    );

    test('reading clears the badge at once, a later message brings it back, and the server is told (throttled)', () async {
      chat.seedMany(5);
      chat.setServerState(
        'me',
        ChatState(lastReadAt: FakeChat.base.subtract(const Duration(days: 1))),
      );
      await open();
      expect(c.read(chatUnreadProvider), const ChatUnread(5));
      c.read(chatActionsProvider).markReadIfUnread();
      expect(
        c.read(chatUnreadProvider),
        ChatUnread.none,
      ); // before the server confirms anything
      await settle();
      expect(chat.events.where((e) => e == 'markRead'), hasLength(1));
      chat.seed('m5', 'you', 100);
      chat.deleteOnServer('nothing'); // republish the page
      await settle();
      expect(c.read(chatUnreadProvider), const ChatUnread(1));
      c.read(chatActionsProvider).markReadIfUnread();
      expect(c.read(chatUnreadProvider), ChatUnread.none);
    });

    test('nothing to mark when nothing is unread (no write)', () async {
      chat.seedMany(3, author: (_) => 'me');
      await open();
      c.read(chatActionsProvider).markReadIfUnread();
      await settle();
      expect(chat.events.where((e) => e == 'markRead'), isEmpty);
    });
  });

  group('read marker throttle', () {
    test('the first ask writes at once; a burst after it collapses into one trailing write', () async {
      var writes = 0;
      final marker = ChatReadMarker(
        () async => writes++,
        minGap: const Duration(milliseconds: 80),
      );
      addTearDown(marker.dispose);
      marker.request();
      marker.request();
      marker.request();
      expect(writes, 1);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(writes, 2);
      marker.request();
      expect(writes, 3); // long after the last one: at once again
    });

    test('a failing write is reported, not thrown', () async {
      final marker = ChatReadMarker(
        () async => throw StateError('offline'),
        minGap: const Duration(milliseconds: 10),
      );
      addTearDown(marker.dispose);
      marker.request();
      await settle(); // would throw as an unhandled error if it escaped
    });
  });

  group('Seen and mute', () {
    test('"Seen" follows the partner\'s read marker', () async {
      chat.seed('a', 'me', 10);
      chat.seed('b', 'me', 20);
      chat.seed('c', 'you', 25);
      chat.seed('d', 'me', 30);
      chat.seedMany(0);
      await open();
      expect(c.read(chatSeenMessageIdProvider), isNull);
      chat.setServerState(
        'you',
        ChatState(lastReadAt: FakeChat.base.add(const Duration(seconds: 22))),
      );
      await settle();
      expect(c.read(chatSeenMessageIdProvider), 'b');
      chat.setServerState(
        'you',
        ChatState(lastReadAt: FakeChat.base.add(const Duration(seconds: 99))),
      );
      await settle();
      expect(c.read(chatSeenMessageIdProvider), 'd');
    });

    test('muting is saved and shows back', () async {
      await open();
      expect(c.read(chatMutedProvider), isFalse);
      await c.read(chatActionsProvider).setMuted(true);
      await settle();
      expect(c.read(chatMutedProvider), isTrue);
      await c.read(chatActionsProvider).setMuted(false);
      await settle();
      expect(c.read(chatMutedProvider), isFalse);
      expect(
        chat.events,
        containsAllInOrder(['setMuted true', 'setMuted false']),
      );
    });
  });

  group('older messages', () {
    test('load a page at a time as you scroll up, newest first, no duplicates, until the end', () async {
      chat.seedMany(75);
      await open();
      expect(items(), hasLength(30));
      await c.read(chatHistoryProvider.notifier).loadOlder();
      await settle();
      expect(items(), hasLength(60));
      expect(c.read(chatHistoryProvider).hasMore, isTrue);
      await c.read(chatHistoryProvider.notifier).loadOlder();
      await settle();
      expect(items(), hasLength(75));
      expect(
        c.read(chatHistoryProvider).hasMore,
        isFalse,
      ); // a short page means the end
      expect(ids().first, 'm74');
      expect(ids().last, 'm0');
      expect(ids().toSet(), hasLength(75));
      await c
          .read(chatHistoryProvider.notifier)
          .loadOlder(); // nothing more to fetch
      expect(chat.fetchCalls, 2);
    });

    test(
      'when the live page is not full there is nothing older: no fetch at all',
      () async {
        chat.seedMany(12);
        await open();
        await c.read(chatHistoryProvider.notifier).loadOlder();
        expect(chat.fetchCalls, 0);
        expect(c.read(chatHistoryProvider).hasMore, isFalse);
      },
    );

    test(
      'asking again while one load is running does not fetch twice',
      () async {
        chat.seedMany(60);
        await open();
        final a = c.read(chatHistoryProvider.notifier).loadOlder();
        final b = c.read(chatHistoryProvider.notifier).loadOlder();
        await Future.wait([a, b]);
        expect(chat.fetchCalls, 1);
        expect(items(), hasLength(60));
      },
    );

    test(
      'a failed load keeps what is shown, says so, and the next try works',
      () async {
        chat.seedMany(70);
        await open();
        chat.failFetch = StateError('offline');
        await c.read(chatHistoryProvider.notifier).loadOlder();
        expect(c.read(chatHistoryProvider).error, isNotNull);
        expect(c.read(chatHistoryProvider).loading, isFalse);
        expect(items(), hasLength(30));
        chat.failFetch = null;
        // Scrolling on its own does not hammer a connection that just failed…
        await c.read(chatHistoryProvider.notifier).loadOlder();
        expect(chat.fetchCalls, 1);
        expect(c.read(chatHistoryProvider).error, isNotNull);
        // …only an explicit "Try again" does.
        await c.read(chatHistoryProvider.notifier).loadOlder(retry: true);
        await settle();
        expect(c.read(chatHistoryProvider).error, isNull);
        expect(items(), hasLength(60));
      },
    );

    test('a message that moves into the live page from the older ones is shown once', () async {
      chat.seedMany(70);
      await open();
      await c
          .read(chatHistoryProvider.notifier)
          .loadOlder(); // m10..m39 are now loaded as older
      await settle();
      chat.deleteOnServer('m60'); // the live page now reaches m39 as well
      await settle();
      expect(ids().toSet(), hasLength(ids().length)); // no duplicates
      expect(ids(), isNot(contains('m60')));
      expect(items(), hasLength(59));
    });

    test('older pages are forgotten when the screen closes', () async {
      chat.seedMany(70);
      c.listen(chatHeadProvider, (_, _) {});
      final sub = c.listen(chatHistoryProvider, (_, _) {});
      await settle();
      await c.read(chatHistoryProvider.notifier).loadOlder();
      expect(c.read(chatHistoryProvider).older, isNotEmpty);
      sub.close();
      await settle();
      expect(c.read(chatHistoryProvider).older, isEmpty);
    });
  });

  group('sending text', () {
    test('shows at once as sending, then sent once the server confirms; blank or oversize is refused', () async {
      chat.offline = true;
      await open();
      final send = c.read(chatSendProvider.notifier).sendText('  hello  ');
      await settle();
      expect(items(), hasLength(1));
      expect(
        (item('id1').text, item('id1').state),
        ('hello', SendState.sending),
      ); // trimmed, and shown from the live page
      chat.goOnline();
      await send;
      await settle();
      expect(item('id1').state, SendState.sent);
      expect(c.read(chatSendProvider), isEmpty);

      expect(
        await c.read(chatSendProvider.notifier).sendText('   \n '),
        isFalse,
      );
      expect(
        await c.read(chatSendProvider.notifier).sendText('x' * 2001),
        isFalse,
      );
      expect(
        await c.read(chatSendProvider.notifier).sendText('💞' * 1001),
        isFalse,
      ); // 2002 UTF-16 units, like the rules count
      expect(
        await c.read(chatSendProvider.notifier).sendText('💞' * 1000),
        isTrue,
      );
      expect(
        await c.read(chatSendProvider.notifier).sendText('x' * 2000),
        isTrue,
      );
      expect(chat.events.where((e) => e.startsWith('sendText')), hasLength(3));
    });

    test('a send the server refuses becomes "not sent", can be retried with the same id, and is sent', () async {
      chat.failSends = StateError('permission-denied');
      await open();
      await c.read(chatSendProvider.notifier).sendText('hello');
      await settle();
      expect(item('id1').state, SendState.notSent);
      expect(item('id1').text, 'hello');
      expect(c.read(chatSendProvider).single.failed, isTrue);

      chat.failSends = null;
      await c.read(chatSendProvider.notifier).retry('id1');
      await settle();
      expect(
        chat.events.where((e) => e == 'sendText id1'),
        hasLength(2),
      ); // same id: never two messages
      expect(items(), hasLength(1));
      expect(item('id1').state, SendState.sent);
      expect(c.read(chatSendProvider), isEmpty);
    });

    test('discarding a failed text just removes it', () async {
      chat.failSends = StateError('nope');
      await open();
      await c.read(chatSendProvider.notifier).sendText('hello');
      c.read(chatSendProvider.notifier).discard('id1');
      await settle();
      expect(items(), isEmpty);
      expect(chat.events.where((e) => e.startsWith('removeMedia')), isEmpty);
    });

    test('retry does nothing for a message that has not failed', () async {
      chat.offline = true;
      await open();
      unawaited(c.read(chatSendProvider.notifier).sendText('hello'));
      await settle();
      await c.read(chatSendProvider.notifier).retry('id1');
      expect(chat.events.where((e) => e == 'sendText id1'), hasLength(1));
      chat.goOnline();
    });

    test('without a couple nothing is sent', () async {
      final solo = make(coupleId: null);
      expect(
        await solo.read(chatSendProvider.notifier).sendText('hello'),
        isFalse,
      );
      expect(
        await solo
            .read(chatSendProvider.notifier)
            .sendPhoto('/tmp/a.jpg', width: 10, height: 10),
        isFalse,
      );
      expect(chat.events, isEmpty);
    });
  });

  group('sending photos', () {
    test('shows the picture on this phone while it uploads, then the server\'s message, once', () async {
      chat.offline = true;
      await open();
      final send = c
          .read(chatSendProvider.notifier)
          .sendPhoto('/tmp/pic.jpg', width: 1200, height: 800);
      await settle();
      expect(items(), hasLength(1));
      expect(item('id1').kind, ChatMessageKind.photo);
      expect(item('id1').state, SendState.sending);
      expect(
        item('id1').mediaUrl,
        isNotNull,
      ); // the live page already has the pending message…
      chat.goOnline();
      await send;
      await settle();
      expect(items(), hasLength(1)); // …and it is never shown twice
      expect(item('id1').state, SendState.sent);
      expect(c.read(chatSendProvider), isEmpty);
    });

    test('a failed upload is "not sent" with the local picture, retries with the same id, then sends', () async {
      chat.failUploads = StateError('upload failed');
      await open();
      await c
          .read(chatSendProvider.notifier)
          .sendPhoto('/tmp/pic.jpg', width: 1200, height: 800);
      await settle();
      expect(items(), hasLength(1));
      expect(
        (item('id1').state, item('id1').localPath, item('id1').mediaUrl),
        (SendState.notSent, '/tmp/pic.jpg', null),
      );

      chat.failUploads = null;
      await c.read(chatSendProvider.notifier).retry('id1');
      await settle();
      expect(
        chat.events.where((e) => e == 'upload id1'),
        hasLength(2),
      ); // same id: the file name does not change
      expect(item('id1').state, SendState.sent);
      expect(items(), hasLength(1));
    });

    test('discarding a photo that failed also removes any file that already went up', () async {
      chat.failUploads = StateError('nope');
      await open();
      await c
          .read(chatSendProvider.notifier)
          .sendPhoto('/tmp/pic.jpg', width: 10, height: 10);
      c.read(chatSendProvider.notifier).discard('id1');
      await settle();
      expect(items(), isEmpty);
      expect(chat.events, contains('removeMedia id1'));
    });

    test('a picture with no size is refused', () async {
      expect(
        await c
            .read(chatSendProvider.notifier)
            .sendPhoto('/tmp/a.jpg', width: 0, height: 10),
        isFalse,
      );
      expect(chat.events, isEmpty);
    });
  });

  group('order of the conversation', () {
    test('newest first: sending ones on top, a failed one where it was started, older ones below', () async {
      chat.seed('a', 'you', 10);
      chat.seed('b', 'me', 20);
      chat.seedMany(0);
      chat.failSends = StateError('nope');
      await open();
      await c
          .read(chatSendProvider.notifier)
          .sendText('first try'); // fails, started "now" (after the seeds)
      chat.failSends = null;
      chat.offline = true;
      unawaited(
        c.read(chatSendProvider.notifier).sendText('second, still sending'),
      );
      await settle();
      expect(ids(), ['id2', 'id1', 'b', 'a']);
      expect(
        [for (final i in items()) i.state],
        [SendState.sending, SendState.notSent, SendState.sent, SendState.sent],
      );
      chat.goOnline();
    });
  });

  group('unsend', () {
    test('deletes my message for both, and a photo\'s file is removed after the message is gone', () async {
      chat.seed('t', 'me', 10);
      chat.seed('p', 'me', 20, kind: ChatMessageKind.photo);
      chat.seedMany(0);
      await open();
      await c.read(chatActionsProvider).unsend(item('t'));
      await c.read(chatActionsProvider).unsend(item('p'));
      await settle();
      expect(chat.has('t'), isFalse);
      expect(chat.has('p'), isFalse);
      expect(items(), isEmpty);
      expect(chat.events, [
        'unsend t',
        'unsend p',
        'removeMedia p',
      ]); // the file goes after its message
    });

    test('an older message I unsend disappears from the loaded older pages at once', () async {
      chat.seedMany(70, author: (i) => i == 12 ? 'me' : 'you');
      await open();
      await c.read(chatHistoryProvider.notifier).loadOlder();
      await settle();
      expect(ids(), contains('m12'));
      await c.read(chatActionsProvider).unsend(item('m12'));
      expect(ids(), isNot(contains('m12'))); // not waiting for any refresh
    });

    test('only my own sent messages can be unsent', () async {
      chat.seed('theirs', 'you', 10);
      chat.seed('mine', 'me', 20);
      chat.failSends = StateError('nope');
      await open();
      await c.read(chatSendProvider.notifier).sendText('failed one');
      await settle();
      await expectLater(
        c.read(chatActionsProvider).unsend(item('theirs')),
        throwsStateError,
      );
      await expectLater(
        c.read(chatActionsProvider).unsend(item('id1')),
        throwsStateError,
      ); // not sent: discard it instead
      expect(chat.events.where((e) => e.startsWith('unsend')), isEmpty);
      expect(chat.has('theirs'), isTrue);
    });

    test(
      'a failed unsend leaves the message where it is and reports the error',
      () async {
        chat.seed('mine', 'me', 20);
        chat.seedMany(0);
        await open();
        chat.failUnsend = StateError('offline');
        await expectLater(
          c.read(chatActionsProvider).unsend(item('mine')),
          throwsStateError,
        );
        await settle();
        expect(ids(), ['mine']);
      },
    );
  });

  group('analytics', () {
    test('a sent message is counted once it is confirmed, with its kind and never its content', () async {
      chat.offline = true;
      await open();
      final send = c.read(chatSendProvider.notifier).sendText('a secret');
      await settle();
      expect(analytics, isEmpty); // not counted while it is only sending
      chat.goOnline();
      await send;
      await c
          .read(chatSendProvider.notifier)
          .sendPhoto('/tmp/p.jpg', width: 10, height: 10);
      await settle();
      expect(analytics, [
        'message_sent {kind: text}',
        'message_sent {kind: photo}',
      ]);
      expect(analytics.join(), isNot(contains('secret')));
    });

    test('a message that fails is not counted, and is counted when its retry succeeds', () async {
      chat.failSends = StateError('nope');
      await open();
      await c.read(chatSendProvider.notifier).sendText('hello');
      expect(analytics, isEmpty);
      chat.failSends = null;
      await c.read(chatSendProvider.notifier).retry('id1');
      expect(analytics, ['message_sent {kind: text}']);
    });

    test('unsending and muting are counted after they worked, not when they failed', () async {
      chat.seed('a', 'me', 10);
      chat.seedMany(0);
      await open();
      chat.failUnsend = StateError('offline');
      await expectLater(
        c.read(chatActionsProvider).unsend(item('a')),
        throwsStateError,
      );
      expect(analytics, isEmpty);
      chat.failUnsend = null;
      await c.read(chatActionsProvider).unsend(item('a'));
      await c.read(chatActionsProvider).setMuted(true);
      await c.read(chatActionsProvider).setMuted(false);
      expect(analytics, [
        'message_unsent',
        'chat_muted {muted: 1}',
        'chat_muted {muted: 0}',
      ]);
    });
  });

  group('states', () {
    test('before the page has loaded the list is loading; a failed page is an error', () async {
      final container = ProviderContainer(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          partnerIdProvider.overrideWithValue('you'),
          chatHeadProvider.overrideWith((ref) => const Stream.empty()),
        ],
      );
      addTearDown(container.dispose);
      container.listen(chatItemsProvider, (_, _) {});
      expect(container.read(chatItemsProvider).isLoading, isTrue);

      final broken = ProviderContainer(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          chatHeadProvider.overrideWith(
            (ref) => Stream<List<ChatMessage>>.error(StateError('denied')),
          ),
        ],
      );
      addTearDown(broken.dispose);
      broken.listen(chatItemsProvider, (_, _) {});
      await settle();
      expect(broken.read(chatItemsProvider).hasError, isTrue);
    });

    test('a new chat is empty, and signed out is empty', () async {
      await open();
      expect(items(), isEmpty);
      expect(c.read(chatUnreadProvider), ChatUnread.none);
      final solo = make(coupleId: null);
      solo.listen(chatItemsProvider, (_, _) {});
      await settle();
      expect(solo.read(chatItemsProvider).requireValue, isEmpty);
    });
  });
}
