import 'package:material_ui/material_ui.dart';

import '../../profile/domain/app_user.dart';

/// How someone feels right now. The [key] is what is stored in Firestore (and allow-listed in the
/// rules), so never rename one; add new moods to both places.
enum Mood {
  happy('happy', '😊', 'Happy', Color(0xFFF5A524)),
  loved('loved', '🥰', 'Loved', Color(0xFFE0607E)),
  excited('excited', '🤩', 'Excited', Color(0xFFF2711C)),
  calm('calm', '😌', 'Calm', Color(0xFF2FA58A)),
  tired('tired', '😴', 'Tired', Color(0xFF7B6CC4)),
  missing('missing', '🥺', 'Missing you', Color(0xFFC25BB6)),
  sad('sad', '😢', 'Sad', Color(0xFF4A7FC1)),
  stressed('stressed', '😣', 'Stressed', Color(0xFF6C7A89));

  const Mood(this.key, this.emoji, this.label, this.color);

  final String key;
  final String emoji;
  final String label;

  /// Seed colour of the whole app while this mood is active.
  final Color color;

  static Mood? fromKey(String? key) {
    for (final m in Mood.values) {
      if (m.key == key) return m;
    }
    return null;
  }
}

/// A mood stays "current" for this long, then the app returns to its normal colour.
const moodLifetime = Duration(hours: 24);

/// A person's mood if they set one that hasn't expired.
Mood? currentMood(AppUser? user, DateTime now) {
  final mood = Mood.fromKey(user?.mood);
  final at = user?.moodUpdatedAt;
  if (mood == null || at == null) return null;
  return now.difference(at) < moodLifetime ? mood : null;
}

/// The mood that colours the app: whichever of the two partners' current moods was set last.
Mood? sharedMood(AppUser? me, AppUser? partner, DateTime now) {
  final mine = currentMood(me, now), theirs = currentMood(partner, now);
  if (mine == null) return theirs;
  if (theirs == null) return mine;
  return me!.moodUpdatedAt!.isAfter(partner!.moodUpdatedAt!) ? mine : theirs;
}
