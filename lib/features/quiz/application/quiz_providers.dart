import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/utils/clock.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/quiz_bank.dart';
import '../data/quiz_repository.dart';
import '../domain/quiz.dart';
import '../domain/quiz_catalog.dart';
import '../domain/quiz_scoring.dart';
import '../domain/quiz_session.dart';

final quizRepositoryProvider = Provider<QuizRepository>(
  (ref) =>
      QuizRepository(ref.watch(firestoreProvider), ref.watch(backendProvider)),
);

/// Quizzes published in Firestore (empty when signed out, offline or on error: the bundled ones remain).
final publishedQuizzesProvider = StreamProvider<List<QuizDefinition>>((ref) {
  if (ref.watch(currentUidProvider) == null) return Stream.value(const []);
  return ref.watch(quizRepositoryProvider).watchPublished();
});

/// Every quiz the app knows, by id: bundled plus published (a published one with the same id wins).
final quizCatalogProvider = Provider<Map<String, QuizDefinition>>(
  (ref) => mergeCatalog(
    bundledQuizzes,
    ref.watch(publishedQuizzesProvider).value ?? const [],
  ),
);

/// What the picker offers.
final pickableQuizzesProvider = Provider<List<QuizDefinition>>(
  (ref) => pickableQuizzes(ref.watch(quizCatalogProvider)),
);

/// All of the couple's quiz sessions, newest first.
final quizSessionsProvider = StreamProvider<List<QuizSession>>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(const []);
  return ref.watch(quizRepositoryProvider).watchSessions(coupleId);
});

/// One session, live (null if it was withdrawn).
final quizSessionProvider = StreamProvider.family<QuizSession?, String>((
  ref,
  sessionId,
) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(null);
  return ref.watch(quizRepositoryProvider).watchSession(coupleId, sessionId);
});

/// My saved answers for a session (null until I have submitted).
final myQuizAnswersProvider = StreamProvider.family<QuizAnswers?, String>((
  ref,
  sessionId,
) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final uid = ref.watch(currentUidProvider);
  if (coupleId == null || uid == null) return Stream.value(null);
  return ref
      .watch(quizRepositoryProvider)
      .watchAnswers(coupleId, sessionId, uid);
});

/// The partner's answers. The rules only allow reading them once I have answered, so this stays empty
/// until then (reading earlier would be a permission error).
final partnerQuizAnswersProvider = StreamProvider.family<QuizAnswers?, String>((
  ref,
  sessionId,
) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final partnerId = ref.watch(partnerIdProvider);
  final uid = ref.watch(currentUidProvider);
  final session = ref.watch(quizSessionProvider(sessionId)).value;
  if (coupleId == null ||
      partnerId == null ||
      uid == null ||
      session == null ||
      !session.answeredByUser(uid)) {
    return Stream.value(null);
  }
  return ref
      .watch(quizRepositoryProvider)
      .watchAnswers(coupleId, sessionId, partnerId);
});

/// Everything the result screen needs, once both have answered.
class QuizReveal {
  const QuizReveal({
    required this.session,
    required this.quiz,
    required this.result,
  });

  final QuizSession session;

  /// The quiz as it was when answered (null if this phone doesn't know that quiz id).
  final QuizDefinition? quiz;
  final QuizResult? result;
}

/// The result of a session: loading until both answers are in, null when it isn't revealed (yet) or the
/// session is gone. Updates live when the partner submits.
final quizRevealProvider = Provider.family<AsyncValue<QuizReveal?>, String>((
  ref,
  sessionId,
) {
  final sessionAsync = ref.watch(quizSessionProvider(sessionId));
  final session = sessionAsync.value;
  if (session == null) return sessionAsync.whenData((_) => null);
  if (!session.revealed && session.answeredBy.length < 2) {
    return AsyncData(QuizReveal(session: session, quiz: null, result: null));
  }

  final quiz = ref.watch(quizCatalogProvider)[session.quizId];
  final mine = ref.watch(myQuizAnswersProvider(sessionId));
  final theirs = ref.watch(partnerQuizAnswersProvider(sessionId));
  if (mine.hasError) {
    return AsyncError(mine.error!, mine.stackTrace ?? StackTrace.empty);
  }
  if (theirs.hasError) {
    return AsyncError(theirs.error!, theirs.stackTrace ?? StackTrace.empty);
  }
  final m = mine.value, t = theirs.value;
  if (m == null || t == null) return const AsyncLoading();
  return AsyncData(
    QuizReveal(
      session: session,
      quiz: quiz,
      result: quiz == null ? null : computeResult(quiz, m.choices, t.choices),
    ),
  );
});

/// Invites from my partner that I haven't answered and that are still open, newest first.
List<QuizSession> openInvitesFor(
  String uid,
  Iterable<QuizSession> sessions,
  DateTime now,
) => [
  for (final s in sessions)
    if (s.invitedBy != uid &&
        !s.answeredByUser(uid) &&
        (s.statusAt(now) == QuizStatus.open ||
            s.statusAt(now) == QuizStatus.halfway))
      s,
];

final incomingQuizInvitesProvider = Provider<List<QuizSession>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return const [];
  final now = ref.watch(clockProvider).value ?? DateTime.now();
  return openInvitesFor(
    uid,
    ref.watch(quizSessionsProvider).value ?? const [],
    now,
  );
});

/// Invites in [after] that weren't in [before]: what the in-app banner announces. Pass null for [before]
/// on the first load so existing invites don't pop up.
List<QuizSession> newInvites(
  Iterable<QuizSession>? before,
  Iterable<QuizSession> after,
) {
  if (before == null) return const [];
  final known = {for (final s in before) s.id};
  return [
    for (final s in after)
      if (!known.contains(s.id)) s,
  ];
}

/// Sessions I started that the partner still hasn't answered, for the hub's "waiting" section.
final quizHubSessionsProvider = Provider<QuizHub>((ref) {
  final uid = ref.watch(currentUidProvider);
  final now = ref.watch(clockProvider).value ?? DateTime.now();
  final all = ref.watch(quizSessionsProvider).value ?? const <QuizSession>[];
  return QuizHub.from(uid, all, now);
});

/// The hub's sections.
class QuizHub {
  const QuizHub({
    required this.forMe,
    required this.waitingOnPartner,
    required this.revealed,
    required this.expired,
  });

  /// Invites I should answer.
  final List<QuizSession> forMe;

  /// Quizzes I've answered that my partner hasn't (or that haven't been answered by anyone yet).
  final List<QuizSession> waitingOnPartner;
  final List<QuizSession> revealed;
  final List<QuizSession> expired;

  factory QuizHub.from(String? uid, List<QuizSession> all, DateTime now) {
    if (uid == null) {
      return const QuizHub(
        forMe: [],
        waitingOnPartner: [],
        revealed: [],
        expired: [],
      );
    }
    final forMe = <QuizSession>[],
        waiting = <QuizSession>[],
        revealed = <QuizSession>[],
        expired = <QuizSession>[];
    for (final s in all) {
      switch (s.statusAt(now)) {
        case QuizStatus.revealed:
          revealed.add(s);
        case QuizStatus.expired:
          expired.add(s);
        case QuizStatus.open || QuizStatus.halfway:
          // Mine to answer, or I'm waiting on my partner (including my own invite I haven't played yet: it is
          // still mine to answer).
          (s.answeredByUser(uid) ? waiting : forMe).add(s);
      }
    }
    return QuizHub(
      forMe: forMe,
      waitingOnPartner: waiting,
      revealed: revealed,
      expired: expired,
    );
  }

  bool get isEmpty =>
      forMe.isEmpty &&
      waitingOnPartner.isEmpty &&
      revealed.isEmpty &&
      expired.isEmpty;
}

/// A quiz being answered: one answer per question id, and where I am. Kept on this phone until sent.
class QuizDraft {
  const QuizDraft({this.answers = const {}, this.index = 0});

  /// Option position (int) for choice questions, text (String) for written ones.
  final Map<String, Object> answers;
  final int index;

  QuizDraft copyWith({Map<String, Object>? answers, int? index}) =>
      QuizDraft(answers: answers ?? this.answers, index: index ?? this.index);

  /// Everything needed to send: every choice question answered (written ones may stay blank).
  bool isComplete(QuizDefinition quiz) => quiz.questions.every(
    (q) => q.type == QuizQuestionType.text || answers[q.id] is int,
  );

  /// The answers as stored: written questions left blank are sent as ''.
  Map<String, Object> toSubmission(QuizDefinition quiz) => {
    for (final q in quiz.questions)
      q.id: answers[q.id] ?? (q.type == QuizQuestionType.text ? '' : -1),
  };

  Map<String, dynamic> toJson() => {'answers': answers, 'index': index};

  static QuizDraft fromJson(Map<String, dynamic> json) {
    final raw = json['answers'];
    final answers = <String, Object>{
      if (raw is Map)
        for (final e in raw.entries)
          if (e.key is String && (e.value is int || e.value is String))
            e.key as String: e.value as Object,
    };
    final index = json['index'];
    return QuizDraft(
      answers: answers,
      index: index is int && index >= 0 ? index : 0,
    );
  }
}

String _draftKey(String sessionId) => 'quiz_draft_$sessionId';

/// Controls answering one quiz session (keyed by session id). Answers and position survive leaving the
/// screen and restarting the app; they're cleared once sent.
class QuizAnswerController extends Notifier<QuizDraft> {
  QuizAnswerController(this.sessionId);

  final String sessionId;

  @override
  QuizDraft build() {
    _load();
    return const QuizDraft();
  }

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(
      _draftKey(sessionId),
    );
    if (raw == null) return;
    try {
      final saved = QuizDraft.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      // Only fill in if nothing was answered while loading.
      if (state.answers.isEmpty && state.index == 0) state = saved;
    } catch (_) {
      // A corrupt draft is just dropped.
    }
  }

  Future<void> _save() async => (await SharedPreferences.getInstance())
      .setString(_draftKey(sessionId), jsonEncode(state.toJson()));

  /// Picks option [option] for a choice question.
  void choose(QuizQuestion question, int option) {
    if (question.type != QuizQuestionType.mcq ||
        option < 0 ||
        option >= question.options.length) {
      return;
    }
    state = state.copyWith(answers: {...state.answers, question.id: option});
    unawaited(_save());
  }

  /// Sets the written answer for a text question (trimmed; blank removes it).
  void write(QuizQuestion question, String text) {
    if (question.type != QuizQuestionType.text) return;
    final next = {...state.answers};
    final clean = text.trim();
    clean.isEmpty
        ? next.remove(question.id)
        : next[question.id] = clean.length > 300
              ? clean.substring(0, 300)
              : clean;
    state = state.copyWith(answers: next);
    unawaited(_save());
  }

  /// Moves to the next question (stays on the last one).
  void next(QuizDefinition quiz) {
    if (state.index < quiz.questions.length - 1) {
      state = state.copyWith(index: state.index + 1);
    }
    unawaited(_save());
  }

  void back() {
    if (state.index > 0) state = state.copyWith(index: state.index - 1);
    unawaited(_save());
  }

  /// Sends my answers. Throws if something goes wrong (screens wrap this in `guarded`). The draft is
  /// cleared only after it was saved.
  Future<void> submit(QuizDefinition quiz) async {
    final coupleId = ref.read(currentCoupleIdProvider);
    final uid = ref.read(currentUidProvider);
    if (coupleId == null || uid == null) throw StateError('Not paired');
    if (!state.isComplete(quiz)) throw StateError('Quiz not complete');
    await ref
        .read(quizRepositoryProvider)
        .submitAnswers(
          coupleId: coupleId,
          sessionId: sessionId,
          uid: uid,
          choices: state.toSubmission(quiz),
        );
    await (await SharedPreferences.getInstance()).remove(_draftKey(sessionId));
    state = const QuizDraft();
  }
}

final quizAnswerControllerProvider =
    NotifierProvider.family<QuizAnswerController, QuizDraft, String>(
      QuizAnswerController.new,
    );

/// Starts and manages invites. Each method returns normally on success and throws on failure (screens
/// wrap calls in `guarded`).
class QuizInviteActions {
  QuizInviteActions(this._ref);

  final Ref _ref;

  /// Invites the partner to [quiz]; returns the new session id.
  Future<String> invite(QuizDefinition quiz) {
    final coupleId = _ref.read(currentCoupleIdProvider);
    final uid = _ref.read(currentUidProvider);
    if (coupleId == null || uid == null) throw StateError('Not paired');
    return _ref
        .read(quizRepositoryProvider)
        .createSession(coupleId: coupleId, uid: uid, quiz: quiz);
  }

  Future<void> remind(String sessionId) {
    final coupleId = _ref.read(currentCoupleIdProvider);
    if (coupleId == null) throw StateError('Not paired');
    return _ref
        .read(quizRepositoryProvider)
        .remind(coupleId: coupleId, sessionId: sessionId);
  }

  Future<void> cancel(String sessionId) {
    final coupleId = _ref.read(currentCoupleIdProvider);
    if (coupleId == null) throw StateError('Not paired');
    return _ref
        .read(quizRepositoryProvider)
        .cancel(coupleId: coupleId, sessionId: sessionId);
  }
}

final quizInviteActionsProvider = Provider<QuizInviteActions>(
  QuizInviteActions.new,
);
