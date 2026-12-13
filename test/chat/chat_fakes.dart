import 'dart:async';
import 'dart:io';

import 'package:couple/features/chat/data/chat_repository.dart';
import 'package:couple/features/chat/domain/chat_message.dart';

/// Like a Firestore snapshot stream: every new listener first gets the latest value.
class Live<T> {
  final _c = StreamController<T>.broadcast();
  T? _last;
  bool _has = false;

  void add(T v) {
    _last = v;
    _has = true;
    _c.add(v);
  }

  Stream<T> get stream => Stream<T>.multi((out) {
    if (_has) out.add(_last as T);
    final sub = _c.stream.listen(out.add);
    out.onCancel = sub.cancel;
  });
}

/// An in-memory stand-in for [ChatRepository] that behaves the way Firestore does for the parts the app relies
/// on: the live page is the newest 30 by server time (pending sends first), a send shows at once as pending and
/// is confirmed later, an offline send waits, a rejected send is rolled back, and a delete drops the message so
/// the page refills from older ones.
class FakeChat implements ChatRepository {
  final _messages = <String, ChatMessage>{};
  final _head = Live<List<ChatMessage>>();
  final _states = <String, Live<ChatState>>{};
  final _stateValues = <String, ChatState>{};
  final events = <String>[];
  final _held = <Completer<void>>[];
  var _ids = 0;
  var _stamps = 0;

  /// Sends wait (the message shows as sending) until [goOnline].
  bool offline = false;

  /// What the next sends fail with (null: they work).
  Object? failSends;
  Object? failUploads;
  Object? failFetch;
  Object? failUnsend;
  int fetchCalls = 0;

  FakeChat() {
    _publish();
  }

  static final base = DateTime(2020, 1, 1);

  // ── Test helpers ────────────────────────────────────────────────────────────
  /// A message already on the server, [seconds] after the start of 2020 (sends made by tests are stamped later).
  void seed(
    String id,
    String author,
    int seconds, {
    String? text,
    ChatMessageKind kind = ChatMessageKind.text,
  }) {
    _messages[id] = ChatMessage(
      id: id,
      authorId: author,
      kind: kind,
      text: text ?? 't$id',
      createdAt: base.add(Duration(seconds: seconds)),
    );
  }

  /// A message that arrived at [at] (e.g. "just now"), published to the live page at once.
  void arrive(
    String id,
    String author,
    DateTime at, {
    String? text,
    ChatMessageKind kind = ChatMessageKind.text,
  }) {
    _messages[id] = ChatMessage(
      id: id,
      authorId: author,
      kind: kind,
      text: text ?? 't$id',
      createdAt: at,
    );
    _publish();
  }

  /// Several messages that show up in the same update of the live page.
  void arriveTogether(
    List<(String id, String author, DateTime at, String text)> list,
  ) {
    for (final (id, author, at, text) in list) {
      _messages[id] = ChatMessage(
        id: id,
        authorId: author,
        text: text,
        createdAt: at,
      );
    }
    _publish();
  }

  void seedMany(int count, {String Function(int i)? author}) {
    for (var i = 0; i < count; i++) {
      seed('m$i', author == null ? 'you' : author(i), i);
    }
    _publish();
  }

  /// The partner unsends (or any delete done outside the app).
  void deleteOnServer(String id) {
    _messages.remove(id);
    _publish();
  }

  void setServerState(String uid, ChatState state) {
    _stateValues[uid] = state;
    _stateStream(uid).add(state);
  }

  void goOnline() {
    offline = false;
    for (final c in _held) {
      c.complete();
    }
    _held.clear();
  }

  bool has(String id) => _messages.containsKey(id);

  // ── The repository ──────────────────────────────────────────────────────────
  Live<ChatState> _stateStream(String uid) => _states.putIfAbsent(uid, () {
    final l = Live<ChatState>();
    l.add(_stateValues[uid] ?? const ChatState());
    return l;
  });

  void _publish() {
    final all = _messages.values.toList()
      ..sort((a, b) {
        if (a.createdAt == null && b.createdAt == null) return 0;
        if (a.createdAt == null) return -1; // sending: the newest
        if (b.createdAt == null) return 1;
        return b.createdAt!.compareTo(a.createdAt!);
      });
    _head.add(all.take(chatPageSize).toList());
  }

  @override
  String newMessageId(String coupleId) => 'id${++_ids}';

  @override
  Stream<List<ChatMessage>> watchLatest(String coupleId) => _head.stream;

  @override
  Future<List<ChatMessage>> fetchOlder(
    String coupleId, {
    required DateTime before,
  }) async {
    fetchCalls++;
    events.add('fetchOlder');
    await Future<void>.delayed(Duration.zero);
    if (failFetch != null) throw failFetch!;
    final older =
        _messages.values
            .where((m) => m.createdAt != null && m.createdAt!.isBefore(before))
            .toList()
          ..sort((a, b) => b.createdAt!.compareTo(a.createdAt!));
    return older.take(chatPageSize).toList();
  }

  @override
  Stream<ChatState> watchState(String coupleId, String uid) =>
      _stateStream(uid).stream;

  Future<void> _write(ChatMessage pending) async {
    _messages[pending.id] = pending.copyWith(pending: true, createdAt: null);
    _publish();
    if (failSends != null) {
      _messages.remove(
        pending.id,
      ); // Firestore rolls a rejected local write back
      _publish();
      throw failSends!;
    }
    if (offline) {
      final c = Completer<void>();
      _held.add(c);
      await c.future;
    }
    _messages[pending.id] = pending.copyWith(
      pending: false,
      createdAt: DateTime(2020, 1, 2).add(Duration(seconds: ++_stamps)),
    );
    _publish();
  }

  @override
  Future<void> sendText({
    required String coupleId,
    required String uid,
    required String id,
    required String text,
  }) async {
    events.add('sendText $id');
    await _write(ChatMessage(id: id, authorId: uid, text: text));
  }

  @override
  Future<void> sendPhoto({
    required String coupleId,
    required String uid,
    required String id,
    required File file,
    required int width,
    required int height,
  }) async {
    events.add('upload $id');
    await Future<void>.delayed(Duration.zero);
    if (failUploads != null) throw failUploads!;
    events.add('sendPhoto $id');
    await _write(
      ChatMessage(
        id: id,
        authorId: uid,
        kind: ChatMessageKind.photo,
        mediaUrl: 'https://res.cloudinary.com/demo/$id.jpg',
        width: width,
        height: height,
      ),
    );
  }

  @override
  Future<void> unsend({
    required String coupleId,
    required ChatMessage message,
  }) async {
    if (failUnsend != null) throw failUnsend!;
    events.add('unsend ${message.id}');
    _messages.remove(message.id);
    _publish();
    if (message.kind == ChatMessageKind.photo) {
      events.add('removeMedia ${message.id}');
    }
  }

  @override
  Future<void> removeUploadedPhoto(String coupleId, String id) async =>
      events.add('removeMedia $id');

  @override
  Future<void> markRead({required String coupleId, required String uid}) async {
    events.add('markRead');
    // The server stamps "now": just after the newest message that exists at this moment, before any later one.
    final times = [for (final m in _messages.values) ?m.createdAt];
    final now = times.isEmpty
        ? base
        : times
              .reduce((a, b) => a.isAfter(b) ? a : b)
              .add(const Duration(milliseconds: 500));
    setServerState(
      uid,
      ChatState(lastReadAt: now, muted: _stateValues[uid]?.muted ?? false),
    );
  }

  @override
  Future<void> setMuted({
    required String coupleId,
    required String uid,
    required bool muted,
  }) async {
    events.add('setMuted $muted');
    setServerState(
      uid,
      ChatState(lastReadAt: _stateValues[uid]?.lastReadAt, muted: muted),
    );
  }
}
