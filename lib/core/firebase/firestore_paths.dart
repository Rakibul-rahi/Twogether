/// Single source of truth for Firestore paths and Cloudinary media ids.
/// Everything a couple shares lives under `couples/{coupleId}`.
abstract final class FirestorePaths {
  static String user(String uid) => 'users/$uid';

  /// One document per signed-in device, id = its FCM token. Owner-only (partners can't read it).
  static String devices(String uid) => 'users/$uid/devices';
  static String device(String uid, String token) => 'users/$uid/devices/$token';
  static String couple(String coupleId) => 'couples/$coupleId';
  static String moments(String coupleId) => 'couples/$coupleId/moments';

  /// One document per sender (id = their uid): the latest doodle they sent.
  static String doodle(String coupleId, String authorUid) =>
      'couples/$coupleId/doodles/$authorUid';
  static String albums(String coupleId) => 'couples/$coupleId/albums';
  static String album(String coupleId, String albumId) =>
      'couples/$coupleId/albums/$albumId';
  static String albumPhotos(String coupleId, String albumId) =>
      'couples/$coupleId/albums/$albumId/photos';
  static String milestones(String coupleId) => 'couples/$coupleId/milestones';
  static String letters(String coupleId) => 'couples/$coupleId/letters';
  static String letterContent(String coupleId, String letterId) =>
      'couples/$coupleId/letterContents/$letterId';
  static String questions(String coupleId) => 'couples/$coupleId/questions';
  static String question(String coupleId, String dateKey) =>
      'couples/$coupleId/questions/$dateKey';
  static String answer(String coupleId, String dateKey, String uid) =>
      'couples/$coupleId/questions/$dateKey/answers/$uid';
  static String taps(String coupleId) => 'couples/$coupleId/taps';
  static String messages(String coupleId) => 'couples/$coupleId/messages';
  static String message(String coupleId, String messageId) =>
      'couples/$coupleId/messages/$messageId';
  static String chatState(String coupleId, String uid) =>
      'couples/$coupleId/chatState/$uid';
  static String chatMedia(
    String coupleId,
    String authorUid,
    String messageId,
  ) => 'couples/$coupleId/chat/$authorUid/$messageId';

  /// 1:1 audio/video calls: the WebRTC signalling while a call is live, then the call log.
  static String calls(String coupleId) => 'couples/$coupleId/calls';
  static String call(String coupleId, String callId) =>
      'couples/$coupleId/calls/$callId';
  static String quizSessions(String coupleId) =>
      'couples/$coupleId/quizSessions';
  static String quizSession(String coupleId, String sessionId) =>
      'couples/$coupleId/quizSessions/$sessionId';
  static String quizAnswers(String coupleId, String sessionId, String uid) =>
      'couples/$coupleId/quizSessions/$sessionId/answers/$uid';

  /// Together Mode games: one session per game, with one pick per person per round.
  static String gameSessions(String coupleId) =>
      'couples/$coupleId/gameSessions';
  static String gameSession(String coupleId, String sessionId) =>
      'couples/$coupleId/gameSessions/$sessionId';
  static String gamePick(
    String coupleId,
    String sessionId,
    int round,
    String uid,
  ) => 'couples/$coupleId/gameSessions/$sessionId/picks/${round}_$uid';

  /// Shared bucket list: things to do together.
  static String bucketItems(String coupleId) => 'couples/$coupleId/bucketItems';

  /// Draw & Guess: the rounds of a live game, each with its drawing, guesses and secret word.
  static String gameRounds(String coupleId, String sessionId) =>
      'couples/$coupleId/gameSessions/$sessionId/rounds';
  static String gameRound(String coupleId, String sessionId, int round) =>
      'couples/$coupleId/gameSessions/$sessionId/rounds/$round';
  static String gameRoundWord(String coupleId, String sessionId, int round) =>
      'couples/$coupleId/gameSessions/$sessionId/rounds/$round/secret/word';
  static String gameStrokes(String coupleId, String sessionId, int round) =>
      'couples/$coupleId/gameSessions/$sessionId/rounds/$round/strokes';
  static String gameGuesses(String coupleId, String sessionId, int round) =>
      'couples/$coupleId/gameSessions/$sessionId/rounds/$round/guesses';

  /// Quizzes published for every couple (read-only for the app; written from the console).
  static const quizzes = 'quizzes';

  /// Game prompts and Draw & Guess words published for every couple (read-only for the app).
  static const gamePacks = 'gamePacks';

  static String invite(String code) => 'invites/$code';
  static String inviteLetter(String code) => 'invites/$code/sealed/letter';

  /// Cloudinary public_id of a moment's photo/video (the Worker signs uploads only for this path).
  static String momentMedia(String coupleId, String momentId) =>
      'couples/$coupleId/moments/$momentId/media';

  /// Cloudinary public_id of an album photo (the Worker signs uploads only for this path).
  static String albumPhotoMedia(
    String coupleId,
    String albumId,
    String photoId,
  ) => 'couples/$coupleId/albums/$albumId/$photoId';

  /// Cloudinary public_id of a doodle (the Worker signs uploads only inside the caller's own folder).
  static String doodleMedia(
    String coupleId,
    String authorUid,
    String doodleId,
  ) => 'couples/$coupleId/doodles/$authorUid/$doodleId';
}
