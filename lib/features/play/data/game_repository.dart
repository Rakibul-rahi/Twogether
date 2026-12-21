import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../domain/game_session.dart';

/// Together Mode games in Firestore. The rules reveal a round only once you have answered it, keep picks
/// final, and check the progress counters (see `gameSessions` in firestore.rules).
class GameRepository {
  GameRepository(this._db, this._backend);

  final FirebaseFirestore _db;
  final BackendClient _backend;

  /// Newest first; the app shows the latest 30. Sessions from newer app versions come through as
  /// [GameKind.unknown]; bad documents are skipped instead of breaking the list.
  Stream<List<GameSession>> watchSessions(String coupleId) => _db
      .collection(FirestorePaths.gameSessions(coupleId))
      .orderBy('createdAt', descending: true)
      .limit(30)
      .snapshots()
      .map((s) {
        final out = <GameSession>[];
        for (final d in s.docs) {
          try {
            out.add(GameSession.fromJson(d.dataWithId()));
          } catch (_) {}
        }
        return out;
      });

  Stream<GameSession?> watchSession(String coupleId, String sessionId) => _db
      .doc(FirestorePaths.gameSession(coupleId, sessionId))
      .snapshots()
      .map((s) => s.exists ? GameSession.fromJson(s.dataWithId()) : null);

  /// Whether the game is shown from this phone's cache because the server can't be reached. Also true for a
  /// moment when a game is first opened.
  Stream<bool> watchFromCache(String coupleId, String sessionId) => _db
      .doc(FirestorePaths.gameSession(coupleId, sessionId))
      .snapshots(includeMetadataChanges: true)
      .map((s) => s.metadata.isFromCache)
      .distinct();

  /// One person's pick for one round (null until made; your partner's is unreadable until you picked it too).
  Stream<GamePick?> watchPick(
    String coupleId,
    String sessionId,
    int round,
    String uid,
  ) => _db
      .doc(FirestorePaths.gamePick(coupleId, sessionId, round, uid))
      .snapshots()
      .map((s) => s.exists ? GamePick.fromJson(s.dataWithId()) : null);

  /// Starts a game with the partner; returns the session id. The push is best effort.
  Future<String> createSession({
    required String coupleId,
    required String uid,
    required GameKind kind,
    required String packId,
    required List<String> promptIds,

    /// Defaults to one round per prompt; Draw & Guess has no prompts (its words are secret).
    int? roundCount,
  }) async {
    final ref = _db.collection(FirestorePaths.gameSessions(coupleId)).doc();
    await ref.set({
      'kind': kind.name,
      'packId': packId,
      'promptIds': promptIds,
      'roundCount': roundCount ?? promptIds.length,
      'invitedBy': uid,
      'progress': <String, int>{},
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });
    _backend.notify(coupleId, 'game', ref.id);
    return ref.id;
  }

  /// Saves my pick for [round] and moves my counter up, in one write. Give [value] (the option position)
  /// for a choice game, or [text] for a free-text game.
  /// [finishing] marks the last round, which tells the partner.
  Future<void> submitPick({
    required String coupleId,
    required String sessionId,
    required String uid,
    required int round,
    int? value,
    String? text,
    required bool finishing,
  }) async {
    assert((value == null) != (text == null), 'Give a value or a text');
    final batch = _db.batch();
    batch.update(_db.doc(FirestorePaths.gameSession(coupleId, sessionId)), {
      'progress.$uid': round + 1,
    });
    batch.set(
      _db.doc(FirestorePaths.gamePick(coupleId, sessionId, round, uid)),
      {
        'value': ?value,
        'text': ?text,
        'createdAt': FieldValue.serverTimestamp(),
      },
    );
    await batch.commit();
    if (finishing) _backend.notify(coupleId, 'game_done', sessionId);
  }

  /// Starts a date night on [themeId] with [steps] steps; returns its id. The push is best effort.
  Future<String> createDate({
    required String coupleId,
    required String uid,
    required String themeId,
    required int steps,
  }) async {
    final ref = _db.collection(FirestorePaths.gameSessions(coupleId)).doc();
    await ref.set({
      'kind': 'date',
      'packId': themeId,
      'promptIds': <String>[],
      'roundCount': steps,
      'invitedBy': uid,
      'progress': <String, int>{},
      'status': 'open',
      'step': 0,
      'children': <String, String>{},
      'createdAt': FieldValue.serverTimestamp(),
    });
    _backend.notify(coupleId, 'game', ref.id);
    return ref.id;
  }

  /// Starts the game for step [step] of date [dateId] and attaches it to the date, in one write (the rules
  /// insist). Returns the game's id. No push: the partner sees it on the date screen.
  Future<String> startDateStep({
    required String coupleId,
    required String dateId,
    required int step,
    required String uid,
    required GameKind kind,
    required String packId,
    required List<String> promptIds,
    required int roundCount,
  }) async {
    final game = _db.collection(FirestorePaths.gameSessions(coupleId)).doc();
    final batch = _db.batch();
    batch.set(game, {
      'kind': kind.name,
      'packId': packId,
      'promptIds': promptIds,
      'roundCount': roundCount,
      'invitedBy': uid,
      'progress': <String, int>{},
      'status': 'open',
      'partOf': dateId,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_db.doc(FirestorePaths.gameSession(coupleId, dateId)), {
      'children.$step': game.id,
    });
    await batch.commit();
    return game.id;
  }

  /// Moves date [dateId] on from step [from]; the last step also marks the date finished.
  Future<void> advanceDate({
    required String coupleId,
    required String dateId,
    required int from,
    required bool finishing,
  }) => _db.doc(FirestorePaths.gameSession(coupleId, dateId)).update({
    'step': from + 1,
    if (finishing) 'finishedAt': FieldValue.serverTimestamp(),
  });

  /// Ends a game early (either of us can).
  Future<void> end({
    required String coupleId,
    required String sessionId,
    required String uid,
  }) => _db.doc(FirestorePaths.gameSession(coupleId, sessionId)).update({
    'status': 'ended',
    'endedAt': FieldValue.serverTimestamp(),
    'endedBy': uid,
  });

  /// Withdraws a game nobody has played yet.
  Future<void> cancel({required String coupleId, required String sessionId}) =>
      _db.doc(FirestorePaths.gameSession(coupleId, sessionId)).delete();

  /// The published prompt packs (`gamePacks`), as document id → data. Read-only for the app; written with
  /// `firebase/prompt-packs`. Errors (offline with nothing cached, no access) come through as stream errors.
  Stream<Map<String, Map<String, Object?>>> watchPacks() => _db
      .collection(FirestorePaths.gamePacks)
      .snapshots()
      .map((s) => {for (final d in s.docs) d.id: d.data()});
}
