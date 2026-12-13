import '../domain/quiz.dart';

QuizQuestion _pick(String id, String text, List<String> options) =>
    QuizQuestion(id: id, text: text, options: options);
QuizQuestion _write(String id, String text) =>
    QuizQuestion(id: id, text: text, type: QuizQuestionType.text);

/// The quizzes that ship with the app. More can be published in Firestore `quizzes/{id}` without an
/// app update. Never edit a quiz that has been sent: add a new id (`…_v2`) with `supersedes` instead.
final bundledQuizzes = <QuizDefinition>[
  QuizDefinition(
    id: 'little_things_v1',
    title: 'Little things',
    description: 'The everyday ways you like to be loved.',
    category: 'Us',
    order: 1,
    questions: [
      _pick('q1', 'A perfect slow morning looks like…', [
        'Coffee in bed',
        'A long walk',
        'Sleeping in',
        'A big breakfast out',
      ]),
      _pick('q2', 'When I\'m stressed, I most want…', [
        'To be listened to',
        'To be distracted',
        'Some quiet time',
        'A long hug (or a long call)',
      ]),
      _pick('q3', 'My favourite way to be texted is…', [
        'Lots of tiny updates',
        'A few thoughtful messages',
        'Voice notes',
        'Photos instead of words',
      ]),
      _pick('q4', 'A surprise I\'d love is…', [
        'A handwritten note',
        'Flowers or a small gift',
        'A planned date',
        'A spontaneous call',
      ]),
      _pick('q5', 'A cosy evening is…', [
        'A film under a blanket',
        'Cooking together',
        'Music and talking',
        'Each doing our own thing, together',
      ]),
      _pick('q6', 'I feel most loved when you…', [
        'Say it',
        'Do something for me',
        'Spend time with me',
        'Remember the small things',
      ]),
      _write('q7', 'One small thing you do that I love is…'),
      _write('q8', 'Something tiny that would make my day is…'),
    ],
  ),
  QuizDefinition(
    id: 'our_future_v1',
    title: 'Our future',
    description: 'Where we\'re headed, and how we picture it.',
    category: 'Dreams',
    order: 2,
    questions: [
      _pick('q1', 'In five years I\'d love to live…', [
        'In a big city',
        'By the sea',
        'In the countryside',
        'Somewhere we\'ve never been',
      ]),
      _pick('q2', 'Our home feels like…', [
        'Calm and minimal',
        'Warm and full of things',
        'Full of plants and light',
        'A little chaotic, very us',
      ]),
      _pick('q3', 'On holiday I\'d choose…', [
        'Beach and nothing else',
        'A city to explore',
        'A mountain trail',
        'A road trip with no plan',
      ]),
      _pick('q4', 'The next big step for us is…', [
        'Living in the same city',
        'Travelling together',
        'Meeting each other\'s families',
        'Making a home',
      ]),
      _pick('q5', 'How soon do I want to be together for good?', [
        'As soon as possible',
        'Within a year',
        'In a few years',
        'When the time feels right',
      ]),
      _pick('q6', 'Our future includes…', [
        'A pet',
        'Lots of travel',
        'A quiet routine',
        'A bit of everything',
      ]),
      _write(
        'q7',
        'The first thing I want to do when we live in the same place is…',
      ),
      _write('q8', 'A dream I want us to chase is…'),
    ],
  ),
  QuizDefinition(
    id: 'long_distance_v1',
    title: 'Long-distance life',
    description: 'How we stay close when we\'re apart.',
    category: 'Distance',
    order: 3,
    questions: [
      _pick('q1', 'The best time to talk is…', [
        'Morning',
        'Lunchtime',
        'Evening',
        'Late at night',
      ]),
      _pick('q2', 'Our calls are best when we…', [
        'Just talk',
        'Do something at the same time',
        'Stay on while we do our own thing',
        'Watch something together',
      ]),
      _pick('q3', 'When I miss you most, I…', [
        'Look at our photos',
        'Send you a message',
        'Stay busy',
        'Re-read old messages',
      ]),
      _pick('q4', 'How often do I want to talk?', [
        'All day, a little at a time',
        'Once a day, properly',
        'Whenever we feel like it',
        'A few times a week is plenty',
      ]),
      _pick('q5', 'The hardest part of the distance is…', [
        'The time difference',
        'Not being able to touch',
        'Missing the little moments',
        'The waiting between visits',
      ]),
      _pick('q6', 'The best part of a visit is…', [
        'The first hug',
        'Doing nothing together',
        'Going somewhere new',
        'Sleeping in the same room',
      ]),
      _write('q7', 'Something that helps me when I miss you is…'),
      _write('q8', 'A ritual I\'d love for us is…'),
    ],
  ),
  QuizDefinition(
    id: 'deep_talk_v1',
    title: 'Deep talk',
    description: 'A few bigger questions, with room to write.',
    category: 'Connection',
    order: 4,
    questions: [
      _pick('q1', 'I open up most when…', [
        'We\'re face to face',
        'We\'re on a call',
        'I\'m writing it down',
        'I\'ve had time to think',
      ]),
      _pick('q2', 'In an argument I need…', [
        'Space first',
        'To talk it out straight away',
        'A hug before words',
        'A little humour',
      ]),
      _pick('q3', 'I feel closest to you when…', [
        'We laugh together',
        'We share something vulnerable',
        'We plan things',
        'We\'re quiet together',
      ]),
      _pick('q4', 'Being understood means…', [
        'You listen without fixing',
        'You remember what I said',
        'You notice when I\'m off',
        'You ask the right question',
      ]),
      _write('q5', 'A moment I realised I\'d fallen for you…'),
      _write('q6', 'Something I\'m afraid to ask you is…'),
      _write('q7', 'What I want us to never stop doing is…'),
      _write('q8', 'One thing I\'m proud of us for is…'),
    ],
  ),
];
