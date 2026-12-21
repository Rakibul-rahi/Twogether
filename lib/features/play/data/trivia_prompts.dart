import '../domain/trivia_prompt.dart';

/// Bundled Couple Trivia questions (pack `trivia_v1`). A question is "What's your TOPIC?" for the person
/// answering about themselves and "What's NAME's TOPIC?" for the one guessing. Ids are stable: sessions
/// store them, so never reorder or reuse one. Options are stored as positions, so never reorder them either.
const triviaPackId = 'trivia_v1';

const triviaPrompts = <TriviaPrompt>[
  TriviaPrompt(
    id: 't01',
    topic: 'favorite season',
    options: ['Spring', 'Summer', 'Autumn', 'Winter'],
  ),
  TriviaPrompt(
    id: 't02',
    topic: 'ideal weekend',
    options: [
      'Adventure outdoors',
      'Cozy at home',
      'Seeing friends',
      'Trying somewhere new',
    ],
  ),
  TriviaPrompt(
    id: 't03',
    topic: 'go-to comfort food',
    options: ['Pizza', 'Pasta', 'Ice cream', 'Soup'],
  ),
  TriviaPrompt(
    id: 't04',
    topic: 'dream vacation',
    options: ['Beach', 'Mountains', 'A big city', 'Countryside'],
  ),
  TriviaPrompt(
    id: 't05',
    topic: 'morning habit',
    options: [
      'Coffee first',
      'Scroll the phone',
      'Stretch or exercise',
      'Hit snooze',
    ],
  ),
  TriviaPrompt(
    id: 't06',
    topic: 'favorite way to relax',
    options: [
      'Watching a show',
      'Reading',
      'Listening to music',
      'Taking a nap',
    ],
  ),
  TriviaPrompt(
    id: 't07',
    topic: 'type of movie',
    options: ['Comedy', 'Romance', 'Thriller', 'Fantasy'],
  ),
  TriviaPrompt(
    id: 't08',
    topic: 'favorite time of day',
    options: ['Early morning', 'Afternoon', 'Evening', 'Late night'],
  ),
  TriviaPrompt(
    id: 't09',
    topic: 'biggest fear',
    options: ['Heights', 'Spiders', 'Being alone', 'Public speaking'],
  ),
  TriviaPrompt(
    id: 't10',
    topic: 'favorite kind of date',
    options: ['Dinner out', 'Movie night', 'A long walk', 'Game night'],
  ),
  TriviaPrompt(
    id: 't11',
    topic: 'favorite drink',
    options: ['Tea', 'Coffee', 'Juice', 'Water'],
  ),
  TriviaPrompt(
    id: 't12',
    topic: 'favorite kind of music',
    options: ['Pop', 'Rock', 'Chill or acoustic', 'Hip hop'],
  ),
  TriviaPrompt(
    id: 't13',
    topic: 'way to spend a rainy day',
    options: ['Sleep in', 'Bake something', 'Binge a series', 'Go out anyway'],
  ),
  TriviaPrompt(
    id: 't14',
    topic: 'favorite dessert',
    options: ['Chocolate', 'Fruit', 'Cake', 'Ice cream'],
  ),
  TriviaPrompt(
    id: 't15',
    topic: 'dream pet',
    options: ['Dog', 'Cat', 'Something exotic', 'No pets'],
  ),
  TriviaPrompt(
    id: 't16',
    topic: 'superpower',
    options: ['Fly', 'Read minds', 'Teleport', 'Stop time'],
  ),
  TriviaPrompt(
    id: 't17',
    topic: 'favorite holiday',
    options: ['New Year', 'A big festival', 'Birthdays', 'Quiet days off'],
  ),
  TriviaPrompt(
    id: 't18',
    topic: 'way to show love',
    options: ['Words', 'Gifts', 'Time together', 'Helping out'],
  ),
  TriviaPrompt(
    id: 't19',
    topic: 'first thing to do after a long day',
    options: ['Shower', 'Eat', 'Call someone', 'Collapse on the couch'],
  ),
  TriviaPrompt(
    id: 't20',
    topic: 'favorite snack',
    options: ['Chips', 'Chocolate', 'Fruit', 'Nuts'],
  ),
  TriviaPrompt(
    id: 't21',
    topic: 'travel style',
    options: [
      'Plan everything',
      'Go with the flow',
      'A bit of both',
      'Let someone else plan',
    ],
  ),
  TriviaPrompt(
    id: 't22',
    topic: 'favorite color family',
    options: ['Warm colors', 'Cool colors', 'Neutrals', 'Bright colors'],
  ),
  TriviaPrompt(
    id: 't23',
    topic: 'bedtime',
    options: [
      'Before 10',
      'Around midnight',
      'After 1am',
      'Whenever I fall asleep',
    ],
  ),
  TriviaPrompt(
    id: 't24',
    topic: 'favorite way to celebrate',
    options: ['A big party', 'A quiet dinner', 'A trip', 'Just us two'],
  ),
  TriviaPrompt(
    id: 't25',
    topic: 'hidden talent',
    options: ['Singing', 'Cooking', 'Drawing', 'Making people laugh'],
  ),
  TriviaPrompt(
    id: 't26',
    topic: 'favorite weather',
    options: ['Sunny and warm', 'Rain', 'Snow', 'Cool and cloudy'],
  ),
  TriviaPrompt(
    id: 't27',
    topic: 'pizza topping',
    options: ['Cheese only', 'Pepperoni', 'Veggies', 'Pineapple'],
  ),
  TriviaPrompt(
    id: 't28',
    topic: 'way to spend a free hour',
    options: ['Nap', 'Walk', 'Phone call', 'Hobby'],
  ),
  TriviaPrompt(
    id: 't29',
    topic: 'favorite place to be',
    options: ['Home', 'Out in nature', 'A cafe', 'Wherever you are'],
  ),
  TriviaPrompt(
    id: 't30',
    topic: 'kind of surprise',
    options: ['A gift', 'A trip', 'A note', 'A visit'],
  ),
  TriviaPrompt(
    id: 't31',
    topic: 'favorite breakfast',
    options: ['Eggs', 'Pancakes', 'Cereal', 'Just coffee'],
  ),
  TriviaPrompt(
    id: 't32',
    topic: 'go-to karaoke song style',
    options: [
      'A power ballad',
      'A cheesy pop hit',
      'A rap verse',
      'Never singing',
    ],
  ),
  TriviaPrompt(
    id: 't33',
    topic: 'way to cheer up',
    options: ['A good cry', 'Comfort food', 'A long talk', 'Some alone time'],
  ),
  TriviaPrompt(
    id: 't34',
    topic: 'favorite animal',
    options: ['Dog', 'Cat', 'Penguin', 'Otter'],
  ),
  TriviaPrompt(
    id: 't35',
    topic: 'cooking skill level',
    options: ['Master chef', 'Decent', 'Toast at best', 'Takeaway expert'],
  ),
  TriviaPrompt(
    id: 't36',
    topic: 'favorite board or card game vibe',
    options: ['Strategy', 'Party games', 'Classic cards', 'I just like snacks'],
  ),
  TriviaPrompt(
    id: 't37',
    topic: 'ideal birthday',
    options: ['Big celebration', 'Small dinner', 'A day away', 'Ignore it'],
  ),
  TriviaPrompt(
    id: 't38',
    topic: 'shopping style',
    options: ['Quick and done', 'Browse for hours', 'Online only', 'Avoid it'],
  ),
  TriviaPrompt(
    id: 't39',
    topic: 'phone ringtone mode',
    options: ['Loud', 'Vibrate', 'Silent', 'Depends on the day'],
  ),
  TriviaPrompt(
    id: 't40',
    topic: 'favorite type of book or show',
    options: ['Mystery', 'Romance', 'Sci-fi', 'True stories'],
  ),
  TriviaPrompt(
    id: 't41',
    topic: 'love of spicy food',
    options: [
      'The hotter the better',
      'A little kick',
      'Mild please',
      'No spice ever',
    ],
  ),
  TriviaPrompt(
    id: 't42',
    topic: 'way to handle an argument',
    options: [
      'Talk it out now',
      'Cool off first',
      'Write it down',
      'Make a joke',
    ],
  ),
  TriviaPrompt(
    id: 't43',
    topic: 'dream job as a kid',
    options: ['Doctor', 'Astronaut', 'Artist', 'Teacher'],
  ),
  TriviaPrompt(
    id: 't44',
    topic: 'favorite fruit',
    options: ['Mango', 'Strawberry', 'Apple', 'Watermelon'],
  ),
  TriviaPrompt(
    id: 't45',
    topic: 'sleeping position',
    options: ['On my back', 'On my side', 'On my stomach', 'Starfish'],
  ),
  TriviaPrompt(
    id: 't46',
    topic: 'favorite kind of gift to receive',
    options: [
      'Something handmade',
      'Something useful',
      'An experience',
      'Flowers',
    ],
  ),
  TriviaPrompt(
    id: 't47',
    topic: 'idea of a lazy Sunday',
    options: [
      'Pajamas all day',
      'Brunch out',
      'Long walk',
      'Catching up on chores',
    ],
  ),
  TriviaPrompt(
    id: 't48',
    topic: 'favorite sound',
    options: ['Rain', 'Ocean waves', 'Laughter', 'Birdsong'],
  ),
  TriviaPrompt(
    id: 't49',
    topic: 'way to start a trip',
    options: [
      'Airport snacks',
      'A playlist',
      'A nap',
      'Checking the plan again',
    ],
  ),
  TriviaPrompt(
    id: 't50',
    topic: 'favorite thing about weekends',
    options: ['Sleeping in', 'Seeing people', 'No alarms', 'More time to talk'],
  ),
];
