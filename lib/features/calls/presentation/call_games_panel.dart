import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/animated_gradient_background.dart';
import '../../play/presentation/game_screen.dart';
import '../../play/presentation/play_hub_screen.dart';
import '../../play/presentation/play_nav.dart';

/// Together Mode inside a call: the games list and the games themselves, with their own stack of screens so
/// the call stays where it is.
class CallGamesPanel extends StatefulWidget {
  const CallGamesPanel({super.key, this.initialGameId});

  /// Opened on top of the games list straight away (an invite, a date night).
  final String? initialGameId;

  @override
  State<CallGamesPanel> createState() => CallGamesPanelState();
}

class CallGamesPanelState extends State<CallGamesPanel> {
  final _navigator = GlobalKey<NavigatorState>();
  final _pages = _PageStack();
  late final PlayNav _nav = _PanelPlayNav(this);

  /// The game on screen, or null on the games list.
  String? get currentGameId => _pages.top;

  Route<void> _route(String id) => MaterialPageRoute<void>(
    settings: RouteSettings(name: id),
    builder: (_) => GameScreen(sessionId: id),
  );

  void open(String id) {
    if (currentGameId != id) _navigator.currentState?.push(_route(id));
  }

  /// One screen back; false when already on the games list.
  bool back() {
    final navigator = _navigator.currentState;
    if (navigator == null || !navigator.canPop()) return false;
    navigator.pop();
    return true;
  }

  @override
  Widget build(BuildContext context) => PlayNavScope(
    nav: _nav,
    // Screens are transparent and the call behind them is always dark: give the games the app's own
    // background, or light mode would put dark text on it.
    child: AnimatedGradientBackground(
      child: Navigator(
        key: _navigator,
        observers: [_pages],
        onGenerateInitialRoutes: (_, _) => [
          MaterialPageRoute<void>(builder: (_) => const PlayHubScreen()),
          if (widget.initialGameId != null) _route(widget.initialGameId!),
        ],
      ),
    ),
  );
}

class _PanelPlayNav extends PlayNav {
  const _PanelPlayNav(this._panel);

  final CallGamesPanelState _panel;

  NavigatorState? get _navigator => _panel._navigator.currentState;

  @override
  bool get inCall => true;
  @override
  void open(String id) => _panel.open(id);
  @override
  void replace(String id) => _navigator?.pushReplacement(_panel._route(id));
  @override
  void backToDate(String dateId) {
    _navigator?.popUntil((r) => r.settings.name == dateId || r.isFirst);
    _panel.open(dateId);
  }

  @override
  void back() => _panel.back();
}

/// Which screens are open, by game id (the games list has none). Sheets and dialogs don't count.
class _PageStack extends NavigatorObserver {
  final _routes = <Route<dynamic>>[];

  String? get top => _routes.lastOrNull?.settings.name;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) _routes.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _routes.remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _routes.remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final i = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (i >= 0 && newRoute != null) _routes[i] = newRoute;
  }
}
