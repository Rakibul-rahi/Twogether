import 'draw_level.dart';
import 'likely_prompt.dart';
import 'sentence_prompt.dart';
import 'trivia_prompt.dart';
import 'wyr_prompt.dart';

/// Prompts and Draw & Guess words published in Firestore (`gamePacks/{packId}`, read-only for the app),
/// added to the ones bundled with the app so new prompts reach everyone without an app update.
///
/// A published prompt is never reworded or deleted: games store prompt ids, so an old game must still find
/// it. A prompt (bundled or published) or a draw word is taken out of new games by listing it in its pack's
/// `retired` instead.
class GamePacks {
  const GamePacks({
    this.wyr = const [],
    this.likely = const [],
    this.trivia = const [],
    this.sentence = const [],
    this.drawWords = const {},
    this.retired = const {},
    this.retiredWords = const {},
  });

  static const empty = GamePacks();

  final List<WyrPrompt> wyr;
  final List<LikelyPrompt> likely;
  final List<TriviaPrompt> trivia;
  final List<SentencePrompt> sentence;

  /// Extra words for the [DrawLevel.startable] levels. Bonus words stay bundled: both phones and Wrapped
  /// score a bonus from the word itself, so they must always agree on the list.
  final Map<DrawLevel, List<String>> drawWords;

  /// Prompt ids never offered in a new game (old games still show them).
  final Set<String> retired;

  /// Draw words never offered again.
  final Set<String> retiredWords;
}

/// Pack document ids in `gamePacks`.
abstract final class GamePackIds {
  static const wyr = 'wyr';
  static const likely = 'likely';
  static const trivia = 'trivia';
  static const sentence = 'sentence';
}

const _maxText = 120;
const _maxTopic = 60;
const _maxOption = 40;
const _maxWord = 40;
final _idPattern = RegExp(r'^[a-z][a-z0-9_]{1,39}$');

String? _text(Object? v, int max) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty || t.length > max ? null : t;
}

/// The published prompts of one pack document, by id; entries that aren't valid are skipped.
Iterable<(String, Map<Object?, Object?>)> _entries(
  Map<String, Object?>? doc,
) sync* {
  final prompts = doc?['prompts'];
  if (prompts is! Map) return;
  final ids = prompts.keys.whereType<String>().toList()..sort();
  for (final id in ids) {
    final v = prompts[id];
    if (_idPattern.hasMatch(id) && v is Map) yield (id, v);
  }
}

Set<String> _retired(Map<String, Object?>? doc) {
  final r = doc?['retired'];
  return r is List ? {...r.whereType<String>()} : const {};
}

/// Reads the `gamePacks` documents ([docs]: document id → data). Anything malformed is skipped, so a typo
/// in the console never breaks a game; the bundled prompts always remain.
GamePacks parseGamePacks(Map<String, Map<String, Object?>> docs) {
  final wyr = [
    for (final (id, v) in _entries(docs[GamePackIds.wyr]))
      if ((_text(v['a'], _maxText), _text(v['b'], _maxText))
          case (final String a, final String b) when a != b)
        WyrPrompt(id: id, a: a, b: b),
  ];
  final likely = [
    for (final (id, v) in _entries(docs[GamePackIds.likely]))
      if (_text(v['text'], _maxText) case final String text)
        LikelyPrompt(id: id, text: text),
  ];
  final trivia = <TriviaPrompt>[];
  for (final (id, v) in _entries(docs[GamePackIds.trivia])) {
    final topic = _text(v['topic'], _maxTopic);
    final raw = v['options'];
    if (topic == null || raw is! List || raw.length != 4) continue;
    final options = [for (final o in raw) _text(o, _maxOption)];
    if (options.contains(null) || options.toSet().length != 4) continue;
    trivia.add(
      TriviaPrompt(id: id, topic: topic, options: [...options.nonNulls]),
    );
  }
  final sentence = [
    for (final (id, v) in _entries(docs[GamePackIds.sentence]))
      if (_text(v['text'], _maxText) case final String text
          when text.endsWith('…'))
        SentencePrompt(id: id, text: text),
  ];
  final drawWords = <DrawLevel, List<String>>{};
  final retiredWords = <String>{};
  for (final level in DrawLevel.startable) {
    final doc = docs[level.packId];
    final words = doc?['words'];
    if (words is List) {
      drawWords[level] = [
        ...{for (final w in words) ?_text(w, _maxWord)},
      ];
    }
    retiredWords.addAll(_retired(doc));
  }
  return GamePacks(
    wyr: wyr,
    likely: likely,
    trivia: trivia,
    sentence: sentence,
    drawWords: drawWords,
    retired: {
      for (final k in [
        GamePackIds.wyr,
        GamePackIds.likely,
        GamePackIds.trivia,
        GamePackIds.sentence,
      ])
        ..._retired(docs[k]),
    },
    retiredWords: retiredWords,
  );
}

/// Bundled prompts first, then the published ones that neither reuse a bundled id nor repeat a prompt that
/// is already there ([key] says what counts as the same prompt). A published prompt can't change a bundled
/// one: games already played must keep reading the same text.
Map<String, T> mergePrompts<T>(
  List<T> bundled,
  List<T> published, {
  required String Function(T) id,
  required String Function(T) key,
}) {
  final out = {for (final p in bundled) id(p): p};
  final seen = {for (final p in bundled) key(p).toLowerCase()};
  for (final p in published) {
    if (out.containsKey(id(p)) || !seen.add(key(p).toLowerCase())) continue;
    out[id(p)] = p;
  }
  return out;
}

/// The ids a new game picks from: [all] without the [retired] ones, unless that leaves fewer than [atLeast]
/// (then retiring is ignored, so a game always has its rounds).
List<String> pickableIds(
  Iterable<String> all,
  Set<String> retired, {
  required int atLeast,
}) {
  final list = all.toList();
  final kept = list.where((id) => !retired.contains(id)).toList();
  return kept.length >= atLeast ? kept : list;
}

/// A Draw & Guess level's words: the bundled ones and the published extras, without retired ones (unless
/// that would leave too few to offer a choice).
List<String> mergeDrawWords(
  List<String> bundled,
  List<String> published,
  Set<String> retired,
) {
  final seen = {for (final w in bundled) w.toLowerCase()};
  final all = [
    ...bundled,
    for (final w in published)
      if (seen.add(w.toLowerCase())) w,
  ];
  final kept = all.where((w) => !retired.contains(w)).toList();
  return kept.length >= 6 ? kept : all;
}
