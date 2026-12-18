import 'game_session.dart';

/// How the games are grouped on the games screen. A category with no game yet isn't shown.
enum GameCategory {
  knowMe('Get to know me'),
  quickFunny('Quick & funny'),
  creative('Creative'),
  brain('Brain games');

  const GameCategory(this.label);

  final String label;
}

/// What a game card says about a game.
class GameInfo {
  const GameInfo({
    required this.kind,
    required this.category,
    required this.minutes,
    required this.description,
    this.live = false,
    this.callFriendly = false,
  });

  final GameKind kind;
  final GameCategory category;

  /// About how long a game takes, for the card.
  final int minutes;

  /// One line for the card.
  final String description;

  /// Played with both of you in the game at the same moment (Draw & Guess). The others are played at your own
  /// pace: your partner can answer later, in another time zone.
  final bool live;

  /// Especially fun while you're on a call together.
  final bool callFriendly;
}

/// The games in the order the games screen shows them.
const gameInfos = <GameInfo>[
  GameInfo(
    kind: GameKind.wyr,
    category: GameCategory.quickFunny,
    minutes: 3,
    description: 'Pick one of two, then see if you chose the same.',
    callFriendly: true,
  ),
  GameInfo(
    kind: GameKind.likely,
    category: GameCategory.quickFunny,
    minutes: 3,
    description: 'Vote on which of you each silly prompt sounds like.',
    callFriendly: true,
  ),
  GameInfo(
    kind: GameKind.sentence,
    category: GameCategory.knowMe,
    minutes: 5,
    description: 'Finish the sentence and see how each of you ended it.',
  ),
  GameInfo(
    kind: GameKind.trivia,
    category: GameCategory.knowMe,
    minutes: 5,
    description: "Guess each other's answers: how well do you know them?",
    callFriendly: true,
  ),
  GameInfo(
    kind: GameKind.draw,
    category: GameCategory.creative,
    minutes: 8,
    description: 'One of you draws, the other guesses, against the clock.',
    live: true,
    callFriendly: true,
  ),
];

GameInfo? gameInfoFor(GameKind kind) =>
    gameInfos.where((g) => g.kind == kind).firstOrNull;

/// The categories that have a game, in order.
List<GameCategory> usedCategories() => [
  for (final c in GameCategory.values)
    if (gameInfos.any((g) => g.category == c)) c,
];

/// The games under [category] (null: all of them), or only the ones that are fun on a call.
List<GameInfo> gamesWhere({GameCategory? category, bool onCall = false}) => [
  for (final g in gameInfos)
    if ((category == null || g.category == category) &&
        (!onCall || g.callFriendly))
      g,
];

/// Three games to feature on the Together tab. They change from day to day, so it isn't always the same
/// three; the same day shows the same three on both phones.
List<GameInfo> featuredGames(DateTime now, {int count = 3}) {
  final day = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(2026, 1, 1)).inDays;
  final n = gameInfos.length;
  return [for (var i = 0; i < count && i < n; i++) gameInfos[(day + i) % n]];
}
