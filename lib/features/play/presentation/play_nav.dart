import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';

/// How the Together Mode screens move between each other. Normally that is the app's router; during a call
/// the same screens live in a panel of the call screen, with their own little stack ([PlayNavScope]), so
/// opening a game never covers or closes the call.
abstract class PlayNav {
  const PlayNav();

  static PlayNav of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PlayNavScope>()?.nav ??
      _RouterPlayNav(GoRouter.of(context));

  /// The screens are shown inside a call (so there is no call to start from here).
  bool get inCall;

  /// Whether game [id] may be opened here, or a new game started when [id] is null. Always, except during a
  /// call: there we play one game at a time, so while one is on only that game (and its date night) may, and
  /// the call screen says why when it refuses.
  bool mayOpen([String? id]) => true;

  /// Opens a game (or a date night) on top of this screen.
  void open(String id);

  /// Opens a game in place of this one ("Play again").
  void replace(String id);

  /// From a date night's game back to the date itself.
  void backToDate(String dateId);

  void back();
}

class PlayNavScope extends InheritedWidget {
  const PlayNavScope({super.key, required this.nav, required super.child});

  final PlayNav nav;

  @override
  bool updateShouldNotify(PlayNavScope old) => old.nav != nav;
}

class _RouterPlayNav extends PlayNav {
  const _RouterPlayNav(this._router);

  final GoRouter _router;

  @override
  bool get inCall => false;
  @override
  void open(String id) => _router.push(Routes.playGame(id));
  @override
  void replace(String id) => _router.pushReplacement(Routes.playGame(id));
  @override
  void backToDate(String dateId) => _router.go(Routes.playGame(dateId));
  @override
  void back() => _router.pop();
}
