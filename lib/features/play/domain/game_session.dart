import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/firebase/timestamp_converter.dart';

part 'game_session.freezed.dart';
part 'game_session.g.dart';

/// How long an unfinished game stays open. After this it shows as expired ("Play again").
const gameInviteLifetime = Duration(days: 3);

/// The games Together Mode can start. `unknown` is a kind from a newer app version: shown, never opened.
enum GameKind {
  wyr,
  likely,
  sentence,
  trivia,
  draw,
  date,
  unknown;

  /// The games that can be started today (in hub order).
  static const playable = [
    GameKind.wyr,
    GameKind.likely,
    GameKind.sentence,
    GameKind.trivia,
    GameKind.draw,
  ];

  /// A date night: a sequence of steps (games and small things to do together), started from its own card.
  bool get isDate => this == GameKind.date;

  /// Played live, both of you in the game at once, instead of at your own pace.
  bool get isLive => this == GameKind.draw;

  /// Answered with a few written words instead of a choice (shown side by side, never scored).
  bool get isFreeText => this == GameKind.sentence;

  /// One line for the hub.
  String get blurb => switch (this) {
    GameKind.wyr => '10 rounds · two choices each',
    GameKind.likely => '10 rounds · pick who it sounds like',
    GameKind.sentence => '10 sentences · answers shown together',
    GameKind.trivia => '10 rounds · guess each other\'s answers',
    GameKind.draw => '6 rounds · draw it, they guess · play together live',
    GameKind.date => 'An evening of games and little moments',
    GameKind.unknown => '',
  };

  String get title => switch (this) {
    GameKind.wyr => 'Would You Rather',
    GameKind.likely => 'Who Is More Likely To',
    GameKind.sentence => 'Finish My Sentence',
    GameKind.trivia => 'Couple Trivia',
    GameKind.draw => 'Draw & Guess',
    GameKind.date => 'Virtual Date Night',
    GameKind.unknown => 'A new game',
  };

  /// The label sent to analytics (a fixed set).
  String get analyticsLabel => switch (this) {
    GameKind.wyr => 'wyr',
    GameKind.likely => 'likely',
    GameKind.sentence => 'sentence',
    GameKind.trivia => 'trivia',
    GameKind.draw => 'draw',
    GameKind.date => 'date',
    GameKind.unknown => 'other',
  };
}

enum GameStatus { open, ended, unknown }

/// One game sent to the partner (`couples/{cid}/gameSessions/{id}`): a fixed list of prompts that each of
/// us answers in order. [progress] counts the rounds each person has answered (by uid). Scores are not
/// stored: both phones compute them from the two sets of picks.
@freezed
abstract class GameSession with _$GameSession {
  const GameSession._();

  const factory GameSession({
    required String id,
    @JsonKey(unknownEnumValue: GameKind.unknown) required GameKind kind,
    required String packId,
    @Default(<String>[]) List<String> promptIds,
    required int roundCount,
    required String invitedBy,
    @Default(<String, int>{}) Map<String, int> progress,
    @JsonKey(unknownEnumValue: GameStatus.unknown)
    @Default(GameStatus.open)
    GameStatus status,
    @TimestampConverter() DateTime? createdAt,
    @TimestampConverter() DateTime? endedAt,
    String? endedBy,

    /// Draw & Guess: when each of us was last in the game (about every 15 seconds while it's on screen).
    @PresenceConverter()
    @Default(<String, DateTime>{})
    Map<String, DateTime> presence,

    /// Draw & Guess: set once the last round is over. A date night: set once the last step is done.
    @TimestampConverter() DateTime? finishedAt,

    /// A date night: the step we're on (0-based; equal to [roundCount] once finished).
    @Default(0) int step,

    /// A date night: the game played for each game step, by step number ("0", "1", …).
    @Default(<String, String>{}) Map<String, String> children,

    /// A game played as a step of a date night: that date's id. Kept out of the games list and banners.
    String? partOf,
  }) = _GameSession;

  factory GameSession.fromJson(Map<String, dynamic> json) =>
      _$GameSessionFromJson(json);

  /// When [uid] was last in a live game (null if never, or if the stamp is still being written).
  DateTime? lastSeen(String uid) => presence[uid];

  /// Rounds [uid] has answered.
  int doneBy(String uid) => progress[uid] ?? 0;

  /// When an unfinished game stops being open (null until the server has stamped it).
  DateTime? get expiresAt => createdAt?.add(gameInviteLifetime);
}

/// Reads a map of Firestore timestamps (uid -> when). Entries still being written arrive as null and are skipped.
class PresenceConverter
    implements JsonConverter<Map<String, DateTime>, Object?> {
  const PresenceConverter();

  static const _t = TimestampConverter();

  @override
  Map<String, DateTime> fromJson(Object? json) {
    if (json is! Map) return const {};
    return {
      for (final e in json.entries)
        if (e.key is String && _t.fromJson(e.value) != null)
          e.key as String: _t.fromJson(e.value)!,
    };
  }

  @override
  Object? toJson(Map<String, DateTime> value) => {
    for (final e in value.entries) e.key: _t.toJson(e.value),
  };
}

/// One person's answer in one round (`…/gameSessions/{id}/picks/{round}_{uid}`): the option position
/// ([value]) for choice games, or the written words ([text]) for free-text games.
@freezed
abstract class GamePick with _$GamePick {
  const factory GamePick({
    required String id,
    int? value,
    String? text,
    @TimestampConverter() DateTime? createdAt,
  }) = _GamePick;

  factory GamePick.fromJson(Map<String, dynamic> json) =>
      _$GamePickFromJson(json);
}
