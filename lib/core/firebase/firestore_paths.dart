/// Single source of truth for Firestore / Storage paths.
/// Everything a couple shares lives under `couples/{coupleId}`.
abstract final class FirestorePaths {
  static String user(String uid) => 'users/$uid';
  static String couple(String coupleId) => 'couples/$coupleId';
  static String moments(String coupleId) => 'couples/$coupleId/moments';
  static String letters(String coupleId) => 'couples/$coupleId/letters';
  static String letterContent(String coupleId, String letterId) =>
      'couples/$coupleId/letterContents/$letterId';
  static String question(String coupleId, String dateKey) => 'couples/$coupleId/questions/$dateKey';
  static String answer(String coupleId, String dateKey, String uid) =>
      'couples/$coupleId/questions/$dateKey/answers/$uid';
  static String taps(String coupleId) => 'couples/$coupleId/taps';

  // Storage
  static String momentMedia(String coupleId, String momentId, String ext) =>
      'couples/$coupleId/moments/$momentId/media.$ext';
}
