import 'package:couple/features/play/data/draw_repository.dart';
import 'package:couple/features/play/domain/draw_models.dart';

import '../quiz/quiz_fakes.dart' show Live;

/// A stand-in for the live-game collections. Starting a round adds it (and its word), like Firestore would.
class FakeDraw implements DrawRepository {
  FakeDraw(this.clock);

  /// "Server time" for stamps.
  DateTime Function() clock;

  final rounds = Live<List<DrawRound>>()..add(const []);
  final _strokes = <int, Live<List<DrawStroke>>>{};
  final _guesses = <int, Live<List<DrawGuess>>>{};
  final _words = <int, Live<String?>>{};

  final started = <({int round, String word})>[];
  final savedStrokes = <({int round, int n, int c, int w, List<int> pts})>[];
  final removed = <int>[];
  final guessesSent = <String>[];
  final solved = <int>[];
  final ended = <int>[];
  var finished = 0;
  var presenceStamps = 0;

  /// Makes the rounds stream fail (a test of the error state).
  Object? roundsError;

  /// Makes saving a stroke fail.
  bool failStrokes = false;

  /// Makes ending (or skipping) a round fail.
  bool failEnd = false;

  List<DrawRound> _rounds = const [];

  Live<List<DrawStroke>> strokesFor(int r) =>
      _strokes.putIfAbsent(r, () => Live<List<DrawStroke>>()..add(const []));
  Live<List<DrawGuess>> guessesFor(int r) =>
      _guesses.putIfAbsent(r, () => Live<List<DrawGuess>>()..add(const []));
  Live<String?> wordFor(int r) =>
      _words.putIfAbsent(r, () => Live<String?>()..add(null));

  /// Replaces the rounds (a test sets the scene).
  void setRounds(List<DrawRound> r) {
    _rounds = r;
    rounds.add(r);
  }

  @override
  Stream<List<DrawRound>> watchRounds(String c, String s) =>
      roundsError != null ? Stream.error(roundsError!) : rounds.stream;
  @override
  Stream<List<DrawStroke>> watchStrokes(String c, String s, int r) =>
      strokesFor(r).stream;
  @override
  Stream<List<DrawGuess>> watchGuesses(String c, String s, int r) =>
      guessesFor(r).stream;
  @override
  Stream<String?> watchWord(String c, String s, int r) => wordFor(r).stream;

  @override
  Future<void> startRound({
    required String coupleId,
    required String sessionId,
    required int round,
    required String uid,
    required String word,
  }) async {
    started.add((round: round, word: word));
    wordFor(round).add(word);
    setRounds([
      ..._rounds,
      DrawRound(id: '$round', drawerId: uid, startedAt: clock()),
    ]);
  }

  @override
  Future<void> addStroke({
    required String coupleId,
    required String sessionId,
    required int round,
    required int n,
    required ({int c, int w, List<int> pts}) stroke,
  }) async {
    if (failStrokes) throw StateError('PERMISSION_DENIED');
    savedStrokes.add((
      round: round,
      n: n,
      c: stroke.c,
      w: stroke.w,
      pts: stroke.pts,
    ));
  }

  @override
  Future<void> removeStrokes({
    required String coupleId,
    required String sessionId,
    required int round,
    required Iterable<int> ns,
  }) async => removed.addAll(ns);

  @override
  Future<void> addGuess({
    required String coupleId,
    required String sessionId,
    required int round,
    required String uid,
    required String text,
  }) async => guessesSent.add(text);

  @override
  Future<void> markSolved({
    required String coupleId,
    required String sessionId,
    required int round,
  }) async {
    solved.add(round);
    setRounds([
      for (final r in _rounds)
        if (r.number == round)
          r.copyWith(status: DrawRoundStatus.solved, solvedAt: clock())
        else
          r,
    ]);
  }

  @override
  Future<void> endRound({
    required String coupleId,
    required String sessionId,
    required int round,
  }) async {
    if (failEnd) throw StateError('PERMISSION_DENIED');
    ended.add(round);
    setRounds([
      for (final r in _rounds)
        if (r.number == round)
          r.copyWith(status: DrawRoundStatus.timeout, endedAt: clock())
        else
          r,
    ]);
  }

  @override
  Future<void> finish({
    required String coupleId,
    required String sessionId,
  }) async => finished++;

  @override
  Future<void> stampPresence({
    required String coupleId,
    required String sessionId,
    required String uid,
  }) async => presenceStamps++;
}
