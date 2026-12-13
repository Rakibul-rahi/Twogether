import 'quiz.dart';

/// Bundled quizzes plus any published in Firestore. A published quiz with the same id wins, so a typo
/// can be fixed without an app update (but see [QuizDefinition]: change content by publishing a new id).
/// Invalid published quizzes are dropped.
Map<String, QuizDefinition> mergeCatalog(
  Iterable<QuizDefinition> bundled,
  Iterable<QuizDefinition> published,
) {
  final all = <String, QuizDefinition>{for (final q in bundled) q.id: q};
  for (final q in published) {
    if (q.isValid) all[q.id] = q;
  }
  return all;
}

/// What the picker offers: active quizzes that no newer quiz supersedes, in order.
List<QuizDefinition> pickableQuizzes(Map<String, QuizDefinition> catalog) {
  final superseded = {
    for (final q in catalog.values)
      if (q.supersedes != null) q.supersedes,
  };
  final list =
      catalog.values
          .where((q) => q.active && !superseded.contains(q.id))
          .toList()
        ..sort((a, b) {
          final byOrder = a.order.compareTo(b.order);
          return byOrder != 0 ? byOrder : a.title.compareTo(b.title);
        });
  return list;
}
