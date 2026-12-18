import '../domain/likely_prompt.dart';

/// Bundled "Who is more likely to…" prompts (pack `likely_v1`). Ids are stable: sessions store them, so never
/// reorder or reuse one. New prompts get new ids (or a new pack).
const likelyPackId = 'likely_v1';

const likelyPrompts = <LikelyPrompt>[
  LikelyPrompt(id: 'l01', text: 'forget where they parked'),
  LikelyPrompt(id: 'l02', text: 'cry at a movie'),
  LikelyPrompt(id: 'l03', text: 'fall asleep during movie night'),
  LikelyPrompt(id: 'l04', text: 'get lost with GPS on'),
  LikelyPrompt(id: 'l05', text: 'say sorry first after an argument'),
  LikelyPrompt(id: 'l06', text: 'text back within a minute'),
  LikelyPrompt(id: 'l07', text: 'plan a surprise trip'),
  LikelyPrompt(id: 'l08', text: 'forget an anniversary'),
  LikelyPrompt(id: 'l09', text: 'talk to a stranger for an hour'),
  LikelyPrompt(id: 'l10', text: 'burn dinner'),
  LikelyPrompt(id: 'l11', text: 'win a staring contest'),
  LikelyPrompt(id: 'l12', text: 'spend a whole day in bed'),
  LikelyPrompt(id: 'l13', text: 'adopt a pet on impulse'),
  LikelyPrompt(id: 'l14', text: 'be late to a date'),
  LikelyPrompt(id: 'l15', text: 'laugh at their own joke'),
  LikelyPrompt(id: 'l16', text: 'sing in the shower'),
  LikelyPrompt(id: 'l17', text: 'cancel plans to stay home'),
  LikelyPrompt(id: 'l18', text: 'remember every little detail'),
  LikelyPrompt(id: 'l19', text: 'eat the last bite without asking'),
  LikelyPrompt(id: 'l20', text: 'start a new hobby and drop it'),
  LikelyPrompt(id: 'l21', text: 'get jealous over nothing'),
  LikelyPrompt(id: 'l22', text: 'cry happy tears at a wedding'),
  LikelyPrompt(id: 'l23', text: 'dance in the kitchen'),
  LikelyPrompt(id: 'l24', text: 'have a snack in the middle of the night'),
  LikelyPrompt(id: 'l25', text: 'say "I love you" first'),
  LikelyPrompt(id: 'l26', text: 'do something spontaneous'),
  LikelyPrompt(id: 'l27', text: 'take a hundred photos of one meal'),
  LikelyPrompt(id: 'l28', text: 'go viral by accident'),
  LikelyPrompt(id: 'l29', text: 'stay up all night talking'),
  LikelyPrompt(id: 'l30', text: 'give the best hugs'),
];
