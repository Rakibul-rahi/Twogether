import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/router.dart';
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
