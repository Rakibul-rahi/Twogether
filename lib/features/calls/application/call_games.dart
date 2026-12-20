import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/router.dart';
import '../../../core/utils/clock.dart';
import '../../auth/application/auth_providers.dart';
import '../../play/application/game_providers.dart';
import '../../play/domain/game_logic.dart';
import '../../play/domain/game_session.dart';
import 'call_controller.dart';

/// A game waiting to be opened inside the call: asked for from outside the call screen (a tapped
/// notification, the call button of a date night). The call screen takes it once the call is connected.
class CallGameRequest extends Notifier<String?> {
  @override
  String? build() => null;

  void ask(String gameId) => state = gameId;
  void clear() => state = null;
}

final callGameRequestProvider = NotifierProvider<CallGameRequest, String?>(
  CallGameRequest.new,
);

/// Opens a game from outside the games screens: inside the call while one is on (bringing the call screen
/// back if it isn't showing), else with [otherwise].
final gameOpenerProvider =
    Provider<void Function(String id, void Function() otherwise)>((ref) {
      return (id, otherwise) {
        if (!ref.read(callControllerProvider).isActive) return otherwise();
        ref.read(callGameRequestProvider.notifier).ask(id);
        final router = ref.read(routerProvider);
        final shown = router.routerDelegate.currentConfiguration.matches.any(
          (m) => m.matchedLocation == Routes.call,
        );
        if (!shown) router.push(Routes.call);
      };
    });

/// The games started during a call (since [answeredAt], by the server's clock) that aren't over yet, oldest
/// first. The first one is the call's game: on a call we play one game at a time, and both play the same one.
/// Both phones sort by the same server times, so they agree, even when we both started a game at once.
/// A game whose start the server hasn't stamped yet is the newest.
List<GameSession> callGamesAmong(
  Iterable<GameSession> sessions, {
  required String uid,
  required DateTime answeredAt,
  required DateTime now,
}) {
  final live = [
    for (final s in sessions)
      if (s.kind != GameKind.unknown &&
          s.partOf == null &&
          !(s.createdAt?.isBefore(answeredAt) ?? false) &&
          switch (phaseFor(s, uid, now)) {
            GamePhase.yourTurn || GamePhase.waitingForPartner => true,
            _ => false,
          })
        s,
  ];
  int byStart(GameSession a, GameSession b) {
    final x = a.createdAt, y = b.createdAt;
    final order = x == null || y == null
        ? (x == null ? 1 : 0) - (y == null ? 1 : 0)
        : x.compareTo(y);
    return order != 0 ? order : a.id.compareTo(b.id);
  }

  return live..sort(byStart);
}

/// The game being played on this call ([CallGames.game]), and any started at the same moment that lost to it.
class CallGames {
  const CallGames({this.game, this.extra = const []});

  final GameSession? game;
  final List<GameSession> extra;

  /// Whether game [id] may be opened during the call: any game while none is being played, otherwise only
  /// that game or a game of its date night.
  bool allows(String id, Iterable<GameSession> sessions) {
    final g = game;
    return g == null ||
        id == g.id ||
        g.children.containsValue(id) ||
        sessions.any((s) => s.id == id && s.partOf == g.id);
  }
}

final callGamesProvider = Provider<CallGames>((ref) {
  final answeredAt = ref.watch(
    callControllerProvider.select((s) => s.isActive ? s.answeredAt : null),
  );
  final uid = ref.watch(currentUidProvider);
  if (answeredAt == null || uid == null) return const CallGames();
  final live = callGamesAmong(
    ref.watch(gameSessionsProvider).value ?? const [],
    uid: uid,
    answeredAt: answeredAt,
    now: ref.watch(clockProvider).value ?? DateTime.now(),
  );
  if (live.isEmpty) return const CallGames();
  return CallGames(game: live.first, extra: live.sublist(1));
});
