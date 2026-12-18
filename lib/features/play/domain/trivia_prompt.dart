/// One Couple Trivia question: a [topic] ("favorite season") with four [options]. The person it is about
/// answers for themselves; their partner guesses.
class TriviaPrompt {
  const TriviaPrompt({
    required this.id,
    required this.topic,
    required this.options,
  });

  final String id;
  final String topic;
  final List<String> options;
}
