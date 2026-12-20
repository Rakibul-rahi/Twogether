import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/firebase/firebase_providers.dart';
import '../features/calls/application/call_games.dart';
import 'router.dart';

final _safeId = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

/// Where tapping a notification should go, from its `data` (the `type` and ids the Worker sets), or null if
/// it is a kind we don't know. Ids are checked so odd data can't build an odd path.
String? routeForNotification(Map<String, dynamic> data) {
  String id(String key) {
    final v = data[key];
    return v is String && _safeId.hasMatch(v) ? v : '';
  }

  switch (data['type']) {
    case 'tap' || 'paired' || 'account_closed':
      return Routes.home;
    case 'doodle':
      return Routes.doodles;
    case 'moment':
      return Routes.moments;
    case 'letter' || 'letter_opened':
      final letter = id('letterId');
      return letter.isEmpty ? Routes.letters : Routes.letter(letter);
    case 'message' || 'call' || 'call_missed':
      // A call that is still ringing shows by itself once the app is open; a missed one is talked about in Chat.
      return Routes.chat;
    case 'question':
      return Routes.together;
    case 'game':
      final game = id('sessionId');
      return game.isEmpty ? Routes.play : Routes.playGame(game);
    case 'quiz':
      final session = id('sessionId');
      return session.isEmpty ? Routes.quizzes : Routes.quizResult(session);
  }
  return null;
}

/// The game id in a `/play/{id}` route (null for the games list), already checked by [routeForNotification].
String? gameIdFromRoute(String route) {
  const prefix = '${Routes.play}/';
  return route.startsWith(prefix) ? route.substring(prefix.length) : null;
}

/// Notifications that were tapped while the app was in the background (a seam so tests can feed their own).
final notificationOpenedProvider = Provider<Stream<RemoteMessage>>(
  (ref) => FirebaseMessaging.onMessageOpenedApp,
);

/// Opens the right screen when a notification is tapped: from the background, or the one that started the app.
final notificationRoutingProvider = Provider<void>((ref) {
  final router = ref.read(routerProvider);
  void open(RemoteMessage message) {
    final route = routeForNotification(message.data);
    if (route == null) return;
    // A game opened during a call opens inside the call.
    final game = message.data['type'] == 'game' ? gameIdFromRoute(route) : null;
    if (game == null) return router.go(route);
    ref.read(gameOpenerProvider)(game, () => router.go(route));
  }

  ref
      .read(messagingProvider)
      .getInitialMessage()
      .then((m) {
        if (m != null) open(m);
      })
      .catchError((Object _) {});
  final sub = ref
      .read(notificationOpenedProvider)
      .listen(open, onError: (Object _) {});
  ref.onDispose(sub.cancel);
});
