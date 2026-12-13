import 'dart:async';

import 'package:couple/features/quiz/data/quiz_repository.dart';
import 'package:couple/features/quiz/domain/quiz.dart';
import 'package:couple/features/quiz/domain/quiz_session.dart';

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

class FakeQuizzes implements QuizRepository {
  final sessions = Live<List<QuizSession>>();
  final answers = <String, Live<QuizAnswers?>>{};
  final published = Live<List<QuizDefinition>>();
  final submitted = <Map<String, Object>>[];
  final events = <String>[];

  /// Called after answers are submitted (tests use it to play the partner's side).
  void Function(String sessionId, Map<String, Object> choices)? onSubmit;

  Live<QuizAnswers?> answersFor(String key) =>
      answers.putIfAbsent(key, () => Live<QuizAnswers?>());

  @override
  Stream<List<QuizDefinition>> watchPublished() => published.stream;
  @override
  Stream<List<QuizSession>> watchSessions(String coupleId) => sessions.stream;
  @override
  Stream<QuizSession?> watchSession(String coupleId, String sessionId) =>
      sessions.stream.map((l) => l.where((s) => s.id == sessionId).firstOrNull);
  @override
  Stream<QuizAnswers?> watchAnswers(
    String coupleId,
    String sessionId,
    String uid,
  ) => answersFor('$sessionId/$uid').stream;
  @override
  Future<String> createSession({
    required String coupleId,
    required String uid,
    required QuizDefinition quiz,
  }) async {
    events.add('invite ${quiz.id}');
    return 'new1';
  }

  @override
  Future<void> submitAnswers({
    required String coupleId,
    required String sessionId,
    required String uid,
    required Map<String, Object> choices,
  }) async {
    submitted.add(choices);
    events.add('submit $sessionId');
    onSubmit?.call(sessionId, choices);
  }

  @override
  Future<void> remind({
    required String coupleId,
    required String sessionId,
  }) async => events.add('remind $sessionId');
  @override
  Future<void> cancel({
    required String coupleId,
    required String sessionId,
  }) async => events.add('cancel $sessionId');
}

QuizSession session(
  String id, {
  String by = 'you',
  List<String> answeredBy = const [],
  bool revealed = false,
  DateTime? at,
}) => QuizSession(
  id: id,
  quizId: 'z',
  quizTitle: 'Z',
  questionCount: 2,
  invitedBy: by,
  answeredBy: answeredBy,
  revealed: revealed,
  createdAt: at ?? DateTime.now(),
);

const quiz = QuizDefinition(
  id: 'z',
  title: 'Z',
  questions: [
    QuizQuestion(id: 'q1', text: 'A?', options: ['a', 'b']),
    QuizQuestion(id: 'q2', text: 'Words?', type: QuizQuestionType.text),
  ],
);

/// Lets chained stream providers pass their values along.
Future<void> settle() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Builds [QuizAnswers] for tests.
abstract final class QuizAnswersFor {
  static QuizAnswers of(String uid, Map<String, dynamic> choices) =>
      QuizAnswers(id: uid, choices: choices);
}
