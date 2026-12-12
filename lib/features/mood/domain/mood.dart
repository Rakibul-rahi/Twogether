import '../../profile/domain/app_user.dart';

/// How someone feels right now. The [key] is what is stored in Firestore (and allow-listed in the
/// rules), so never rename one; add new moods to both places.
enum Mood {
  happy('happy', '😊', 'Happy'),
  loved('loved', '🥰', 'Loved'),
  calm('calm', '😌', 'Calm'),
  tired('tired', '😴', 'Tired'),
  sad('sad', '😢', 'Sad'),
  excited('excited', '🤩', 'Excited'),
  missing('missing', '🥺', 'Missing you'),
  angry('angry', '😠', 'Angry');

  const Mood(this.key, this.emoji, this.label);

  final String key;
  final String emoji;
  final String label;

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
