/// Starter questions. Move these to Firestore (or Remote Config) once you want to add
/// new ones without shipping an app update.
const questionBank = <String>[
  'What\'s a small thing I do that makes you feel loved?',
  'If we could teleport anywhere together tonight, where would we go?',
  'What\'s the first thing you want to do when we see each other next?',
  'What song reminds you of us right now?',
  'What\'s something you\'ve never told me about your childhood?',
  'Describe your perfect lazy Sunday with me.',
  'What\'s one thing you\'re looking forward to this week?',
  'Which memory of us do you replay the most?',
  'What\'s a dream you haven\'t said out loud yet?',
  'What did you eat today that you wish I could taste?',
  'If we lived in the same city tomorrow, what would change first?',
  'What\'s something that made you smile today?',
  'Which of my habits secretly makes you happy?',
  'Where do you see us in five years?',
  'What should our next date-night-apart be?',
  'What\'s one thing I could do to support you better right now?',
  'What\'s a tiny ritual you\'d love for us to start?',
  'Which photo of us is your favourite and why?',
  'What do you miss most when we\'re apart?',
  'What made you fall for me?',
];

String questionFor(String dateKey) {
  final day = DateTime.parse(dateKey).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  return questionBank[day % questionBank.length];
}
