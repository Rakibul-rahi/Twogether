/// How hard a game of Draw & Guess is: which words come up and how long each round lasts. Stored as the
/// session's `packId`, so both phones know it (never change what a pack id means; add a new one instead).
enum DrawLevel {
  easy(
    'draw_easy',
    'Easy',
    Duration(seconds: 45),
    'Everyday things and silly food',
  ),
  medium(
    'draw_medium',
    'Medium',
    Duration(seconds: 60),
    'Animals, places and fantasy',
  ),
  hard(
    'draw_hard',
    'Hard',
    Duration(seconds: 75),
    'Unusual objects and big ideas',
  ),

  /// The funny phrases of the first version ("a penguin on a bike"). No longer offered, but games started
  /// with it still play to the end.
  classic('draw_v1', 'Classic', Duration(seconds: 75), 'Funny little scenes');

  const DrawLevel(this.packId, this.title, this.roundLength, this.blurb);

  final String packId;
  final String title;

  /// How long a round lasts. The rules allow at most 75 seconds (plus 5 for clocks that disagree).
  final Duration roundLength;

  /// One line for the level picker.
  final String blurb;

  /// The levels a new game can be started with, in picker order.
  static const startable = [easy, medium, hard];

  /// The level of a game by its pack id. An unknown id (a newer app version) plays as [classic], the
  /// longest round, so its clock never runs short.
  static DrawLevel fromPackId(String packId) => DrawLevel.values.firstWhere(
    (l) => l.packId == packId,
    orElse: () => DrawLevel.classic,
  );
}
