import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/backend/backend_client.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/chat_repository.dart';
import '../domain/chat_item.dart';
import '../domain/chat_message.dart';
import '../domain/chat_unread.dart';

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) =>
      ChatRepository(ref.watch(firestoreProvider), ref.watch(backendProvider)),
);

/// The newest [chatPageSize] messages, live, newest first. Everything else (the badge, the list, "Seen") is
/// worked out from this one listener.
final chatHeadProvider = StreamProvider<List<ChatMessage>>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(const []);
  return ref.watch(chatRepositoryProvider).watchLatest(coupleId);
});

/// My read marker and mute.
final myChatStateProvider = StreamProvider<ChatState>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final uid = ref.watch(currentUidProvider);
  if (coupleId == null || uid == null) return Stream.value(const ChatState());
  return ref.watch(chatRepositoryProvider).watchState(coupleId, uid);
});

/// My partner's read marker ("Seen") and mute.
final partnerChatStateProvider = StreamProvider<ChatState>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final partnerId = ref.watch(partnerIdProvider);
  if (coupleId == null || partnerId == null) {
    return Stream.value(const ChatState());
  }
  return ref.watch(chatRepositoryProvider).watchState(coupleId, partnerId);
});

final chatMutedProvider = Provider<bool>(
  (ref) => ref.watch(myChatStateProvider).value?.muted ?? false,
);

/// "I have read up to the newest message I could see", kept on this phone the moment I read, so the badge
/// clears at once instead of waiting for the server to confirm my read marker (which is briefly empty while
/// it is being written). It holds a message's server time, never this phone's clock.
class ChatReadUpTo extends Notifier<DateTime?> {
  @override
  DateTime? build() {
    ref.watch(currentUidProvider); // a different account starts clean
    return null;
  }

  void bump(DateTime messageTime) {
    final current = state;
    if (current == null || messageTime.isAfter(current)) state = messageTime;
  }
}

final chatReadUpToProvider = NotifierProvider<ChatReadUpTo, DateTime?>(
  ChatReadUpTo.new,
);

DateTime? _later(DateTime? a, DateTime? b) =>
    a == null ? b : (b == null ? a : (a.isAfter(b) ? a : b));

/// The unread badge for the Chat tab. Nothing is shown until both the page and my read marker have loaded.
final chatUnreadProvider = Provider<ChatUnread>((ref) {
  final uid = ref.watch(currentUidProvider);
  final head = ref.watch(chatHeadProvider).value;
  final state = ref.watch(myChatStateProvider).value;
  if (uid == null || head == null || state == null) return ChatUnread.none;
  return unreadInPage(
    head,
    myUid: uid,
    lastReadAt: _later(state.lastReadAt, ref.watch(chatReadUpToProvider)),
  );
});

/// The id of my newest message the partner has seen ("Seen" is drawn under it).
final chatSeenMessageIdProvider = Provider<String?>((ref) {
  final uid = ref.watch(currentUidProvider);
  final head = ref.watch(chatHeadProvider).value;
  if (uid == null || head == null) return null;
  return seenMessageId(
    head,
    myUid: uid,
    partnerLastReadAt: ref.watch(partnerChatStateProvider).value?.lastReadAt,
  );
});

/// Older messages loaded so far (beyond the live page), and whether more may exist.
class ChatHistory {
  const ChatHistory({
    this.older = const [],
    this.hasMore = true,
    this.loading = false,
    this.error,
  });

  final List<ChatMessage> older;
  final bool hasMore;
  final bool loading;
  final Object? error;

  ChatHistory copyWith({
    List<ChatMessage>? older,
    bool? hasMore,
    bool? loading,
    Object? error,
    bool clearError = false,
  }) => ChatHistory(
    older: older ?? this.older,
    hasMore: hasMore ?? this.hasMore,
    loading: loading ?? this.loading,
    error: clearError ? null : (error ?? this.error),
  );
}

/// Loads older messages a page at a time as you scroll up. It forgets them when the chat screen closes, so an
/// older message my partner unsent can't stay on screen from a stale read for longer than one visit.
class ChatHistoryController extends Notifier<ChatHistory> {
  @override
  ChatHistory build() => const ChatHistory();

  /// Loads the next older page. After a failure it waits for an explicit [retry] (the "Try again" button):
  /// scrolling alone must not hammer the server while the connection is down.
  Future<void> loadOlder({bool retry = false}) async {
    if (state.loading || !state.hasMore || (state.error != null && !retry)) {
      return;
    }
    final coupleId = ref.read(currentCoupleIdProvider);
    final head = ref.read(chatHeadProvider).value;
    if (coupleId == null || head == null) return;
    // The live page holds the newest 30. If it isn't full, there is nothing older at all.
    if (state.older.isEmpty && head.length < chatPageSize) {
      state = state.copyWith(hasMore: false);
      return;
    }
    final oldest = state.older.isNotEmpty ? state.older.last : head.last;
    final before = oldest.createdAt;
    if (before == null) return;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final page = await ref
          .read(chatRepositoryProvider)
          .fetchOlder(coupleId, before: before);
      final known = {for (final m in state.older) m.id};
      state = state.copyWith(
        older: [
          ...state.older,
          for (final m in page)
            if (!known.contains(m.id)) m,
        ],
        hasMore: page.length >= chatPageSize,
        loading: false,
      );
    } catch (e, st) {
      logHandledError(e, st);
      state = state.copyWith(loading: false, error: e);
    }
  }

  /// Drops a message I just unsent from the older pages.
  void remove(String id) => state = state.copyWith(
    older: [
      for (final m in state.older)
        if (m.id != id) m,
    ],
  );
}

final chatHistoryProvider =
    NotifierProvider.autoDispose<ChatHistoryController, ChatHistory>(
      ChatHistoryController.new,
    );

/// Messages this phone is still sending or failed to send. Text sends sit here only until the live page shows
/// them (it does at once, as "sending"); a photo sits here while it uploads.
class ChatSendController extends Notifier<List<OutgoingMessage>> {
  @override
  List<OutgoingMessage> build() => const [];

  String? get _coupleId => ref.read(currentCoupleIdProvider);
  String? get _uid => ref.read(currentUidProvider);
  ChatRepository get _repo => ref.read(chatRepositoryProvider);

  void _put(OutgoingMessage m) => state = [
    for (final o in state)
      if (o.id != m.id) o,
    m,
  ];
  void _drop(String id) => state = [
    for (final o in state)
      if (o.id != id) o,
  ];
  void _fail(String id) => state = [
    for (final o in state) o.id == id ? o.copyWith(failed: true) : o,
  ];

  Future<void> _run(
    OutgoingMessage m,
    Future<void> Function(String coupleId, String uid) send,
  ) async {
    final coupleId = _coupleId, uid = _uid;
    if (coupleId == null || uid == null) return;
    _put(m.copyWith(failed: false));
    try {
      await send(coupleId, uid);
    } catch (e, st) {
      logHandledError(e, st);
      _fail(m.id);
      return;
    }
    _drop(m.id);
    ref
        .read(analyticsProvider)
        .messageSent(kind: m.kind == ChatMessageKind.photo ? 'photo' : 'text');
  }

  /// Sends [raw] as a text message. Returns false (and sends nothing) if it is blank or too long.
  Future<bool> sendText(String raw) async {
    final text = raw.trim();
    final coupleId = _coupleId;
    if (text.isEmpty || text.length > chatMaxText || coupleId == null) {
      return false;
    }
    final message = OutgoingMessage(
      id: _repo.newMessageId(coupleId),
      kind: ChatMessageKind.text,
      startedAt: DateTime.now(),
      text: text,
    );
    await _run(
      message,
      (c, u) => _repo.sendText(coupleId: c, uid: u, id: message.id, text: text),
    );
    return true;
  }

  /// Sends the picture at [path] (already chosen and downscaled; [width] x [height] are its pixel size).
  Future<bool> sendPhoto(
    String path, {
    required int width,
    required int height,
  }) async {
    final coupleId = _coupleId;
    if (coupleId == null || width < 1 || height < 1) return false;
    final message = OutgoingMessage(
      id: _repo.newMessageId(coupleId),
      kind: ChatMessageKind.photo,
      startedAt: DateTime.now(),
      filePath: path,
      width: width,
      height: height,
    );
    await _run(message, (c, u) => _sendPhoto(c, u, message));
    return true;
  }

  Future<void> _sendPhoto(String c, String u, OutgoingMessage m) =>
      _repo.sendPhoto(
        coupleId: c,
        uid: u,
        id: m.id,
        file: File(m.filePath!),
        width: m.width!,
        height: m.height!,
      );

  /// Tries a message that failed again, with the same id (so a photo that already went up is not uploaded twice).
  Future<void> retry(String id) async {
    final matches = state.where((o) => o.id == id && o.failed);
    if (matches.isEmpty) return;
    final m = matches.first;
    await _run(
      m,
      m.kind == ChatMessageKind.photo
          ? (c, u) => _sendPhoto(c, u, m)
          : (c, u) =>
                _repo.sendText(coupleId: c, uid: u, id: m.id, text: m.text!),
    );
  }

  /// Gives up on a message that failed. A photo's file may already be uploaded, so it is removed (best effort).
  void discard(String id) {
    final coupleId = _coupleId;
    final matches = state.where((o) => o.id == id);
    if (matches.isEmpty) return;
    final m = matches.first;
    _drop(id);
    if (m.kind == ChatMessageKind.photo && coupleId != null) {
      unawaited(_repo.removeUploadedPhoto(coupleId, id));
    }
  }
}

final chatSendProvider =
    NotifierProvider<ChatSendController, List<OutgoingMessage>>(
      ChatSendController.new,
    );

/// Everything the conversation list shows, newest first: server messages (the live page, then older pages),
/// plus anything still being sent or failed. A message in both places is shown once, as the server's.
final chatItemsProvider = Provider<AsyncValue<List<ChatItem>>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return const AsyncData([]);
  final head = ref.watch(chatHeadProvider);
  if (head.hasError && !head.hasValue) {
    return AsyncError(head.error!, head.stackTrace ?? StackTrace.empty);
  }
  if (!head.hasValue) return const AsyncLoading();
  final live = head.requireValue;
  final older = ref.watch(chatHistoryProvider).older;
  final outgoing = ref.watch(chatSendProvider);

  final liveIds = {for (final m in live) m.id};
  final startedAt = {for (final o in outgoing) o.id: o.startedAt};
  final entries = <(DateTime, ChatItem)>[];
  final far = DateTime.fromMillisecondsSinceEpoch(
    8640000000000000,
  ); // a message awaiting its server time is the newest
  for (final m in [...live, ...older.where((m) => !liveIds.contains(m.id))]) {
    entries.add((
      m.createdAt ?? startedAt[m.id] ?? far,
      ChatItem.fromMessage(m),
    ));
  }
  for (final o in outgoing) {
    if (!liveIds.contains(o.id)) {
      entries.add((o.startedAt, ChatItem.fromOutgoing(o, myUid: uid)));
    }
  }
  // Newest first; messages with the same time keep the order they came in.
  final indexed = [for (var i = 0; i < entries.length; i++) (i, entries[i])]
    ..sort((a, b) {
      final byTime = b.$2.$1.compareTo(a.$2.$1);
      return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
    });
  return AsyncData([for (final e in indexed) e.$2.$2]);
});

/// Writes "I have read the chat" at most every [minGap], however often it is asked: the first ask goes out at
/// once and the rest collapse into one trailing write.
class ChatReadMarker {
  ChatReadMarker(
    this._write, {
    this.minGap = const Duration(seconds: 2),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final Future<void> Function() _write;
  final Duration minGap;
  final DateTime Function() _now;
  DateTime? _last;
  Timer? _timer;

  void request() {
    if (_timer != null) return;
    final last = _last;
    final wait = last == null
        ? Duration.zero
        : minGap - _now().difference(last);
    if (wait <= Duration.zero) {
      _fire();
    } else {
      _timer = Timer(wait, () {
        _timer = null;
        _fire();
      });
    }
  }

  void _fire() {
    _last = _now();
    unawaited(
      _write().catchError((Object e, StackTrace st) => logHandledError(e, st)),
    );
  }

  void dispose() => _timer?.cancel();
}

final chatReadMarkerProvider = Provider<ChatReadMarker>((ref) {
  final marker = ChatReadMarker(() async {
    final coupleId = ref.read(currentCoupleIdProvider),
        uid = ref.read(currentUidProvider);
    if (coupleId == null || uid == null) return;
    await ref
        .read(chatRepositoryProvider)
        .markRead(coupleId: coupleId, uid: uid);
  });
  ref.onDispose(marker.dispose);
  return marker;
});

/// What the chat screens do besides sending: unsend, mark read, mute.
class ChatActions {
  ChatActions(this._ref);

  final Ref _ref;

  /// Unsends my message: it disappears for both of us. Throws on failure (the screen wraps it in `guarded`).
  Future<void> unsend(ChatItem item) async {
    final coupleId = _ref.read(currentCoupleIdProvider),
        uid = _ref.read(currentUidProvider);
    if (coupleId == null || uid == null) throw StateError('Not paired');
    if (!item.isMine(uid) || item.state != SendState.sent) {
      throw StateError('Only a sent message of mine can be unsent');
    }
    await _ref
        .read(chatRepositoryProvider)
        .unsend(
          coupleId: coupleId,
          message: ChatMessage(id: item.id, authorId: uid, kind: item.kind),
        );
    // Also drop it from any older pages already loaded (reading the notifier is harmless if the screen is closed).
    _ref.read(chatHistoryProvider.notifier).remove(item.id);
    _ref.read(analyticsProvider).messageUnsent();
  }

  /// Call while the chat is open and visible: if anything new from my partner is unread, mark it read now
  /// (the badge clears at once) and tell the server (throttled).
  void markReadIfUnread() {
    if (!_ref.read(chatUnreadProvider).hasUnread) return;
    final head = _ref.read(chatHeadProvider).value ?? const <ChatMessage>[];
    final newest = [
      for (final m in head)
        if (!m.pending && m.createdAt != null) m.createdAt!,
    ];
    if (newest.isEmpty) return;
    _ref
        .read(chatReadUpToProvider.notifier)
        .bump(newest.reduce((a, b) => a.isAfter(b) ? a : b));
    _ref.read(chatReadMarkerProvider).request();
  }

  Future<void> setMuted(bool muted) async {
    final coupleId = _ref.read(currentCoupleIdProvider),
        uid = _ref.read(currentUidProvider);
    if (coupleId == null || uid == null) throw StateError('Not paired');
    await _ref
        .read(chatRepositoryProvider)
        .setMuted(coupleId: coupleId, uid: uid, muted: muted);
    _ref.read(analyticsProvider).chatMuted(muted: muted);
  }
}

final chatActionsProvider = Provider<ChatActions>(ChatActions.new);
