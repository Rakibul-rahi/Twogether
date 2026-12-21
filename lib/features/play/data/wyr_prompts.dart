import '../domain/wyr_prompt.dart';

/// Bundled "Would You Rather" prompts (pack `wyr_v1`). Ids are stable: sessions store them, so never
/// reorder or reuse one. New prompts get new ids (or a new pack).
const wyrPackId = 'wyr_v1';

const wyrPrompts = <WyrPrompt>[
  WyrPrompt(
    id: 'w01',
    a: 'Travel anywhere tomorrow',
    b: 'Stay home for a perfect cozy day',
  ),
  WyrPrompt(
    id: 'w02',
    a: 'Always have to sing instead of speaking',
    b: 'Always have to dance when you walk',
  ),
  WyrPrompt(
    id: 'w03',
    a: 'Only eat pizza forever',
    b: 'Only eat ice cream forever',
  ),
  WyrPrompt(
    id: 'w04',
    a: 'Live by the beach',
    b: 'Live in a cabin in the mountains',
  ),
  WyrPrompt(
    id: 'w05',
    a: 'Know exactly how our story ends',
    b: 'Be surprised by every chapter',
  ),
  WyrPrompt(
    id: 'w06',
    a: 'Be able to teleport to each other',
    b: 'Be able to pause time when together',
  ),
  WyrPrompt(
    id: 'w07',
    a: 'Have a movie night in',
    b: 'Have a night out on the town',
  ),
  WyrPrompt(
    id: 'w08',
    a: 'Never be able to lie to me',
    b: 'Never be able to keep a secret from me',
  ),
  WyrPrompt(id: 'w09', a: 'Wake up early together', b: 'Stay up late together'),
  WyrPrompt(
    id: 'w10',
    a: 'Get one huge gift',
    b: 'Get a small surprise every week',
  ),
  WyrPrompt(id: 'w11', a: 'Text all day', b: 'Talk for one long hour at night'),
  WyrPrompt(
    id: 'w12',
    a: 'Spend a year in the city',
    b: 'Spend a year in the countryside',
  ),
  WyrPrompt(
    id: 'w13',
    a: 'Cook together every night',
    b: 'Order food every night',
  ),
  WyrPrompt(
    id: 'w14',
    a: 'Always be 10 minutes early',
    b: 'Always be 10 minutes late',
  ),
  WyrPrompt(id: 'w15', a: 'Have a pet dragon', b: 'Have a pet unicorn'),
  WyrPrompt(
    id: 'w16',
    a: 'Be famous together',
    b: 'Be private and peaceful together',
  ),
  WyrPrompt(
    id: 'w17',
    a: 'Only ever hear sad songs',
    b: 'Only ever hear love songs',
  ),
  WyrPrompt(
    id: 'w18',
    a: 'Go on a road trip with no map',
    b: 'Take a trip planned to the minute',
  ),
  WyrPrompt(
    id: 'w19',
    a: 'Be able to read each other\'s mind',
    b: 'Be able to finish each other\'s sentences',
  ),
  WyrPrompt(id: 'w20', a: 'Have summer all year', b: 'Have winter all year'),
  WyrPrompt(
    id: 'w21',
    a: 'Rewatch our favorite show forever',
    b: 'Never watch the same thing twice',
  ),
  WyrPrompt(
    id: 'w22',
    a: 'Say "I love you" every day',
    b: 'Show it in small acts every day',
  ),
  WyrPrompt(id: 'w23', a: 'Have a tiny wedding', b: 'Have a huge party'),
  WyrPrompt(id: 'w24', a: 'Live in a treehouse', b: 'Live on a boat'),
  WyrPrompt(
    id: 'w25',
    a: 'Have a cuddle on the couch',
    b: 'Have a walk in the rain',
  ),
  WyrPrompt(id: 'w26', a: 'Give up sweets', b: 'Give up salty snacks'),
  WyrPrompt(
    id: 'w27',
    a: 'Be stuck in a lift together for an hour',
    b: 'Be stuck in traffic together for an hour',
  ),
  WyrPrompt(
    id: 'w28',
    a: 'Learn a new language together',
    b: 'Learn a new instrument together',
  ),
  WyrPrompt(
    id: 'w29',
    a: 'Fall asleep on a video call',
    b: 'Fall asleep on the phone',
  ),
  WyrPrompt(
    id: 'w30',
    a: 'Meet halfway somewhere new',
    b: 'Take turns visiting each other\'s home',
  ),
  WyrPrompt(
    id: 'w31',
    a: 'Get a love letter in the post',
    b: 'Get a surprise video message',
  ),
  WyrPrompt(id: 'w32', a: 'Have breakfast in bed', b: 'Have a midnight picnic'),
  WyrPrompt(
    id: 'w33',
    a: 'Relive our first date',
    b: 'Skip ahead to our next one',
  ),
  WyrPrompt(
    id: 'w34',
    a: 'Share one toothbrush for a week',
    b: 'Share one pair of socks for a week',
  ),
  WyrPrompt(
    id: 'w35',
    a: 'Always know what I\'m thinking',
    b: 'Always know what I\'m feeling',
  ),
  WyrPrompt(
    id: 'w36',
    a: 'Slow dance in the kitchen',
    b: 'Sing karaoke together',
  ),
  WyrPrompt(id: 'w37', a: 'Have a matching tattoo', b: 'Have matching pajamas'),
  WyrPrompt(
    id: 'w38',
    a: 'Watch the sunrise together',
    b: 'Watch the sunset together',
  ),
  WyrPrompt(
    id: 'w39',
    a: 'Have a house full of plants',
    b: 'Have a house full of pets',
  ),
  WyrPrompt(id: 'w40', a: 'Win the lottery', b: 'Live twice as long together'),
  WyrPrompt(
    id: 'w41',
    a: 'Go camping under the stars',
    b: 'Stay in a fancy hotel',
  ),
  WyrPrompt(
    id: 'w42',
    a: 'Only communicate in emojis for a day',
    b: 'Only communicate in voice notes for a day',
  ),
  WyrPrompt(
    id: 'w43',
    a: 'Have a chef cook for us',
    b: 'Take a cooking class together',
  ),
  WyrPrompt(
    id: 'w44',
    a: 'Get lost in a new city together',
    b: 'Know our own city inside out',
  ),
  WyrPrompt(
    id: 'w45',
    a: 'Be the big spoon forever',
    b: 'Be the little spoon forever',
  ),
  WyrPrompt(
    id: 'w46',
    a: 'Read each other\'s old diaries',
    b: 'Read each other\'s future diaries',
  ),
  WyrPrompt(
    id: 'w47',
    a: 'Have a snowball fight',
    b: 'Have a water balloon fight',
  ),
  WyrPrompt(id: 'w48', a: 'Plan every date', b: 'Be surprised by every date'),
  WyrPrompt(id: 'w49', a: 'Share every dessert', b: 'Always order our own'),
  WyrPrompt(
    id: 'w50',
    a: 'Go back to the day we met',
    b: 'See the day we\'re finally together for good',
  ),
];
