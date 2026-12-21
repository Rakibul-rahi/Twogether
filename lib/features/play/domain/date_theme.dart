import 'draw_level.dart';
import 'game_session.dart';

/// One step of a date night.
sealed class DateStep {
  const DateStep({required this.title});

  /// What the step is called on screen ("Warm-up", "Set the scene").
  final String title;
}

/// Something to do together, away from the phone for a moment. Either of us taps Done.
class DateActivity extends DateStep {
  const DateActivity({required super.title, required this.text});

  final String text;
}

/// A game from Together Mode with a fixed, short set of prompts (Draw & Guess has none: its words are secret).
class DateGame extends DateStep {
  const DateGame({
    required super.title,
    required this.kind,
    this.promptIds = const [],
    this.drawRounds = 2,
  });

  final GameKind kind;
  final List<String> promptIds;

  /// Rounds of Draw & Guess (even, so we each draw the same number).
  final int drawRounds;

  String get packId => switch (kind) {
    GameKind.wyr => 'wyr_v1',
    GameKind.likely => 'likely_v1',
    GameKind.sentence => 'sentence_v1',
    GameKind.trivia => 'trivia_v1',
    GameKind.draw => DrawLevel.medium.packId,
    GameKind.date || GameKind.unknown => 'unknown',
  };

  int get roundCount => kind == GameKind.draw ? drawRounds : promptIds.length;
}

/// A curated date night: an evening of steps, stored by [id] (a session keeps the id; never change what an
/// id means, add a new one instead).
class DateTheme {
  const DateTheme({
    required this.id,
    required this.title,
    required this.blurb,
    required this.steps,
  });

  final String id;
  final String title;
  final String blurb;
  final List<DateStep> steps;

  /// About how long it takes, for the picker.
  int get minutes => steps.length * 7;
}

const _closing = DateGame(
  title: 'Before you go',
  kind: GameKind.sentence,
  promptIds: ['x01'],
);

/// The themes, in the order the picker shows them. Every prompt id must exist in its pack (a test checks).
const dateThemes = <DateTheme>[
  DateTheme(
    id: 'cozy_v1',
    title: 'Cozy night in',
    blurb: 'Warm drinks, easy games and a good talk.',
    steps: [
      DateActivity(
        title: 'Set the scene',
        text: 'Make a warm drink, dim the lights and get comfortable. Tap Done when you are both settled.',
      ),
      DateGame(
        title: 'Warm-up',
        kind: GameKind.wyr,
        promptIds: ['w01', 'w04', 'w09'],
      ),
      DateGame(
        title: 'How well do you know me?',
        kind: GameKind.trivia,
        promptIds: ['t01', 't02', 't06', 't13'],
      ),
      DateGame(title: 'Draw something', kind: GameKind.draw),
      DateGame(
        title: 'Talk',
        kind: GameKind.sentence,
        promptIds: ['s03', 's15', 's27'],
      ),
      _closing,
    ],
  ),
  DateTheme(
    id: 'world_v1',
    title: 'Around the world',
    blurb: 'Food, travel and the places you will go.',
    steps: [
      DateActivity(
        title: 'Pick a country',
        text: 'Each choose a country you would love to visit together, and make or order a snack from it.',
      ),
      DateGame(
        title: 'Warm-up',
        kind: GameKind.wyr,
        promptIds: ['w12', 'w18', 'w30'],
      ),
      DateGame(
        title: 'Travel tastes',
        kind: GameKind.trivia,
        promptIds: ['t04', 't03', 't21', 't29'],
      ),
      DateGame(
        title: 'Who is more likely to…',
        kind: GameKind.likely,
        promptIds: ['l04', 'l07', 'l27'],
      ),
      DateGame(
        title: 'Dream trips',
        kind: GameKind.sentence,
        promptIds: ['s19', 's22', 's14'],
      ),
      _closing,
    ],
  ),
  DateTheme(
    id: 'throwback_v1',
    title: 'Throwback to us',
    blurb: 'How it started, and the moments since.',
    steps: [
      DateActivity(
        title: 'Find an old photo',
        text:
            'Each pick a photo of the two of you and tell the story behind it.',
      ),
      DateGame(
        title: 'Who is more likely to…',
        kind: GameKind.likely,
        promptIds: ['l25', 'l14', 'l18'],
      ),
      DateGame(
        title: 'Do you remember?',
        kind: GameKind.trivia,
        promptIds: ['t10', 't18', 't24', 't30'],
      ),
      DateGame(title: 'Draw a memory', kind: GameKind.draw),
      DateGame(
        title: 'Remember when',
        kind: GameKind.sentence,
        promptIds: ['s02', 's11', 's29'],
      ),
      _closing,
    ],
  ),
  DateTheme(
    id: 'dreams_v1',
    title: 'Big dreams',
    blurb: 'The future, your bucket list and what comes next.',
    steps: [
      DateActivity(
        title: 'Dream big',
        text: 'Open your bucket list together. If it is empty, each add one dream before you start.',
      ),
      DateGame(
        title: 'Warm-up',
        kind: GameKind.wyr,
        promptIds: ['w05', 'w16', 'w28'],
      ),
      DateGame(
        title: 'If you could…',
        kind: GameKind.trivia,
        promptIds: ['t04', 't16', 't21', 't15'],
      ),
      DateGame(
        title: 'Who is more likely to…',
        kind: GameKind.likely,
        promptIds: ['l26', 'l13', 'l20'],
      ),
      DateGame(
        title: 'What comes next',
        kind: GameKind.sentence,
        promptIds: ['s28', 's22', 's13'],
      ),
      _closing,
    ],
  ),
];

DateTheme? dateThemeById(String id) =>
    dateThemes.where((t) => t.id == id).firstOrNull;

/// Where a date stands.
enum DateStepState {
  /// Something to do together: tap Done when it's done.
  activity,

  /// A game step whose game hasn't been started yet.
  notStarted,

  /// Its game is on.
  playing,

  /// Its game is over (finished, ended or expired): time to move on.
  gameOver,

  /// The date is finished.
  finished,
}

/// The state of the step [date] is on. [hasChild] says a game was started for it, [childOver] that this
/// game is over.
DateStepState dateStepState(
  GameSession date,
  DateTheme theme, {
  required bool hasChild,
  required bool childOver,
}) {
  if (date.finishedAt != null || date.step >= theme.steps.length) {
    return DateStepState.finished;
  }
  final step = theme.steps[date.step];
  if (step is DateActivity) return DateStepState.activity;
  if (!hasChild) return DateStepState.notStarted;
  return childOver ? DateStepState.gameOver : DateStepState.playing;
}

/// The game started for step [i] of [date], if any.
String? dateChildFor(GameSession date, int i) => date.children['$i'];

/// The label sent to analytics: the theme id (a fixed set).
const dateThemeIds = {'cozy_v1', 'world_v1', 'throwback_v1', 'dreams_v1'};
