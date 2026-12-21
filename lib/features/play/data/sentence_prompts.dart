import '../domain/sentence_prompt.dart';

/// Bundled "Finish my sentence" starters (pack `sentence_v1`). Ids are stable: sessions store them, so never
/// reorder or reuse one. New prompts get new ids (or a new pack).
const sentencePackId = 'sentence_v1';

/// Starters used only by date nights (never picked at random for a Finish My Sentence game).
const sentenceExtraPrompts = <SentencePrompt>[
  SentencePrompt(id: 'x01', text: 'One thing I loved tonight was…'),
];

const sentencePrompts = <SentencePrompt>[
  SentencePrompt(id: 's01', text: 'My favorite thing about you is…'),
  SentencePrompt(id: 's02', text: 'The first thing I noticed about you was…'),
  SentencePrompt(id: 's03', text: 'I feel most loved when you…'),
  SentencePrompt(id: 's04', text: 'One thing I can\'t wait to do with you is…'),
  SentencePrompt(id: 's05', text: 'The song that reminds me of us is…'),
  SentencePrompt(id: 's06', text: 'I smile every time I think of…'),
  SentencePrompt(
    id: 's07',
    text: 'If we had a free day together, I\'d want to…',
  ),
  SentencePrompt(id: 's08', text: 'Something you do that makes me laugh is…'),
  SentencePrompt(id: 's09', text: 'My idea of a perfect date is…'),
  SentencePrompt(id: 's10', text: 'I\'m proudest of us when…'),
  SentencePrompt(
    id: 's11',
    text: 'The silliest thing I\'ve ever done for you is…',
  ),
  SentencePrompt(id: 's12', text: 'When we\'re apart I miss…'),
  SentencePrompt(id: 's13', text: 'One thing I\'d love for us to try is…'),
  SentencePrompt(id: 's14', text: 'The best meal I could cook for you is…'),
  SentencePrompt(id: 's15', text: 'My favorite memory of us is…'),
  SentencePrompt(id: 's16', text: 'You always know how to…'),
  SentencePrompt(id: 's17', text: 'A small thing that makes my day is…'),
  SentencePrompt(id: 's18', text: 'If I could teleport to you right now I\'d…'),
  SentencePrompt(id: 's19', text: 'The place I\'d take you is…'),
  SentencePrompt(id: 's20', text: 'I admire how you…'),
  SentencePrompt(id: 's21', text: 'Something I never told you is…'),
  SentencePrompt(id: 's22', text: 'Our next adventure should be…'),
  SentencePrompt(id: 's23', text: 'The word that describes us is…'),
  SentencePrompt(id: 's24', text: 'I feel calm when…'),
  SentencePrompt(
    id: 's25',
    text: 'My favorite way to spend a lazy day with you is…',
  ),
  SentencePrompt(id: 's26', text: 'One thing you taught me is…'),
  SentencePrompt(id: 's27', text: 'Something I hope we never lose is…'),
  SentencePrompt(id: 's28', text: 'In ten years, I see us…'),
  SentencePrompt(
    id: 's29',
    text: 'The nicest thing you\'ve ever said to me is…',
  ),
  SentencePrompt(id: 's30', text: 'Tonight, I wish we could…'),
  SentencePrompt(id: 's31', text: 'The moment I knew I liked you was…'),
  SentencePrompt(id: 's32', text: 'Something I want to learn from you is…'),
  SentencePrompt(id: 's33', text: 'My favorite photo of us is…'),
  SentencePrompt(id: 's34', text: 'When I hear your voice I feel…'),
  SentencePrompt(id: 's35', text: 'A tradition I\'d love us to start is…'),
  SentencePrompt(
    id: 's36',
    text: 'The first thing we\'ll do when we\'re together is…',
  ),
  SentencePrompt(id: 's37', text: 'Your laugh reminds me of…'),
  SentencePrompt(id: 's38', text: 'Something I\'m grateful for this week is…'),
  SentencePrompt(
    id: 's39',
    text: 'If our love story were a movie, it would be called…',
  ),
  SentencePrompt(id: 's40', text: 'A place that feels like us is…'),
  SentencePrompt(id: 's41', text: 'I knew you were special when…'),
  SentencePrompt(id: 's42', text: 'One way you\'ve changed my life is…'),
  SentencePrompt(
    id: 's43',
    text: 'The thing I\'d cook for our first dinner at home is…',
  ),
  SentencePrompt(id: 's44', text: 'A dream I haven\'t told you yet is…'),
  SentencePrompt(id: 's45', text: 'On a hard day, what helps most is…'),
  SentencePrompt(id: 's46', text: 'The best gift you ever gave me was…'),
  SentencePrompt(id: 's47', text: 'Something about you that surprised me is…'),
  SentencePrompt(id: 's48', text: 'Our song for this year should be…'),
  SentencePrompt(id: 's49', text: 'I want to grow old and still…'),
  SentencePrompt(id: 's50', text: 'Right now, I\'m thinking about…'),
];
