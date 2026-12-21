import 'package:couple/features/play/data/game_repository.dart';
import 'package:couple/features/play/domain/game_session.dart';

import '../quiz/quiz_fakes.dart' show Live;

/// A stand-in for Firestore's game sessions. Like the rules, it only lets a pick be read through the
/// provider once the app subscribes to it; tests play the partner's side with [partnerPicks].
class FakeGames implements GameRepository {
  final sessions = Live<List<GameSession>>();

  /// The published prompt packs (document id → data); none until a test publishes some.
  final packs = Live<Map<String, Map<String, Object?>>>()..add(const {});

  @override
  Stream<Map<String, Map<String, Object?>>> watchPacks() => packs.stream;

  /// Whether the server is out of reach.
  final fromCache = Live<bool>()..add(false);
  final _picks = <String, Live<GamePick?>>{};
  final events = <String>[];

  /// Makes the next write fail once (a test of the error message).
  Object? failNext;

  void _maybeFail() {
    final e = failNext;
    if (e != null) {
      failNext = null;
      throw e;
    }
  }

  /// The prompts of the last game created.
  List<String> lastPromptIds = const [];

  /// The pack id of the last game created (a Draw & Guess game's level).
  String? lastPackId;
  final submitted = <({int round, int value, bool finishing})>[];

  /// The written answers sent for free-text games, in order.
  final submittedTexts = <String>[];

  /// Called after my pick is written (tests use it to play the partner's side).
  void Function(String sessionId, int round, int value)? onPick;

  /// Saving a pick waits for this (a slow server).
  Future<void>? holdPick;

  Live<GamePick?> pickFor(String sessionId, int round, String uid) =>
      // Like a missing Firestore document: a snapshot with nothing in it until the pick is made.
      _picks.putIfAbsent(
        '$sessionId/$round/$uid',
        () => Live<GamePick?>()..add(null),
      );

  /// The partner (or me) has made a pick.
  void setPick(
    String sessionId,
    int round,
    String uid,
    int? value, {
    String? text,
  }) => pickFor(sessionId, round, uid).add(
    value == null && text == null
        ? null
        : GamePick(id: '${round}_$uid', value: value, text: text),
  );

  @override
  Stream<List<GameSession>> watchSessions(String coupleId) => sessions.stream;

  @override
  Stream<GameSession?> watchSession(String coupleId, String sessionId) =>
      sessions.stream.map((l) => l.where((s) => s.id == sessionId).firstOrNull);

  @override
  Stream<bool> watchFromCache(String coupleId, String sessionId) =>
      fromCache.stream;

  @override
  Stream<GamePick?> watchPick(
    String coupleId,
    String sessionId,
    int round,
    String uid,
  ) => pickFor(sessionId, round, uid).stream;

  @override
  Future<String> createSession({
    required String coupleId,
    required String uid,
    required GameKind kind,
    required String packId,
    required List<String> promptIds,
    int? roundCount,
  }) async {
    lastPromptIds = promptIds;
    lastPackId = packId;
    events.add('create ${kind.name} ${roundCount ?? promptIds.length}');
    return 'new1';
  }

  @override
  Future<void> submitPick({
    required String coupleId,
    required String sessionId,
    required String uid,
    required int round,
    int? value,
    String? text,
    required bool finishing,
  }) async {
    submitted.add((round: round, value: value ?? -1, finishing: finishing));
    if (text != null) submittedTexts.add(text);
    events.add('pick $sessionId $round');
    onPick?.call(sessionId, round, value ?? -1);
    await holdPick;
  }

  @override
  Future<String> createDate({
    required String coupleId,
    required String uid,
    required String themeId,
    required int steps,
  }) async {
    events.add('date $themeId $steps');
    return 'date1';
  }

  @override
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
    events.add(
      'step $dateId $step ${kind.name} ${promptIds.join(',')} $roundCount',
    );
    return 'child$step';
  }

  @override
  Future<void> advanceDate({
    required String coupleId,
    required String dateId,
    required int from,
    required bool finishing,
  }) async {
    _maybeFail();
    events.add('advance $dateId $from${finishing ? ' finish' : ''}');
  }

  @override
  Future<void> end({
    required String coupleId,
    required String sessionId,
    required String uid,
  }) async => events.add('end $sessionId');

  @override
  Future<void> cancel({
    required String coupleId,
    required String sessionId,
  }) async => events.add('cancel $sessionId');
}
