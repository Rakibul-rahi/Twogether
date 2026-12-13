import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/firebase/timestamp_converter.dart';

part 'quiz_session.freezed.dart';
part 'quiz_session.g.dart';

/// How long an invite stays open. After this, an unanswered quiz shows as expired ("Send again").
const quizInviteLifetime = Duration(days: 3);

/// A "remind" can be sent at most this often (the rules enforce the same).
const quizRemindEvery = Duration(days: 1);

/// Where a session stands, from my point of view.
enum QuizStatus {
  /// Nobody has answered yet.
  open,

  /// Exactly one of us has answered.
  halfway,

  /// Both answered: results are visible.
  revealed,

  /// Not revealed and the invite lifetime has passed.
  expired,
}

/// One quiz sent to the partner (`couples/{cid}/quizSessions/{id}`). The score isn't stored: both
/// phones compute it from the two answers.
@freezed
abstract class QuizSession with _$QuizSession {
  const QuizSession._();

  const factory QuizSession({
    required String id,
    required String quizId,
    required String quizTitle,
    required int questionCount,
    required String invitedBy,
    @Default(<String>[]) List<String> answeredBy,

    /// True once both have answered (set by the second answer).
    @Default(false) bool revealed,
    @TimestampConverter() DateTime? createdAt,

    /// When the inviter last sent a reminder.
    @TimestampConverter() DateTime? remindedAt,
  }) = _QuizSession;

  factory QuizSession.fromJson(Map<String, dynamic> json) =>
      _$QuizSessionFromJson(json);

  bool answeredByUser(String uid) => answeredBy.contains(uid);

  /// When an unanswered invite stops being open (null until the server has stamped it).
  DateTime? get expiresAt => createdAt?.add(quizInviteLifetime);

  QuizStatus statusAt(DateTime now) {
    if (revealed || answeredBy.length >= 2) return QuizStatus.revealed;
    final end = expiresAt;
    if (end != null && now.isAfter(end)) return QuizStatus.expired;
    return answeredBy.isEmpty ? QuizStatus.open : QuizStatus.halfway;
  }

  /// Whether the inviter may send a reminder now.
  bool canRemind(String uid, DateTime now) {
    if (invitedBy != uid ||
        statusAt(now) == QuizStatus.revealed ||
        statusAt(now) == QuizStatus.expired) {
      return false;
    }
    final last = remindedAt;
    return last == null || now.isAfter(last.add(quizRemindEvery));
  }
}

/// One person's answers to a session (`…/quizSessions/{id}/answers/{uid}`). Choice questions hold the
/// option position (int), text questions hold the text (String).
@freezed
abstract class QuizAnswers with _$QuizAnswers {
  const factory QuizAnswers({
    /// The answering user's uid.
    required String id,
    @Default(<String, dynamic>{}) Map<String, dynamic> choices,
    @TimestampConverter() DateTime? createdAt,
  }) = _QuizAnswers;

  factory QuizAnswers.fromJson(Map<String, dynamic> json) =>
      _$QuizAnswersFromJson(json);
}
