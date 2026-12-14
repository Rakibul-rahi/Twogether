import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/widgets/access_gate.dart';
import '../application/call_controller.dart';
import '../domain/call.dart';

/// The call buttons (Chat, Home) start here. While a call is already on, they take you back to it.
Future<void> startCallFromUi(
  BuildContext context,
  WidgetRef ref,
  CallType type,
) async {
  if (!ensurePaired(context, ref)) return;
  final controller = ref.read(callControllerProvider.notifier);
  if (ref.read(callControllerProvider).isActive) {
    await context.push(Routes.call);
    return;
  }
  controller.dismiss(); // a finished call still on its "ended" screen
  await controller.startCall(type);
}

/// Opens the call screen whenever a call starts here or rings for me (mounted once by the app shell).
final callNavigationProvider = Provider<void>((ref) {
  ref.listen(callControllerProvider.select((s) => s.phase), (prev, next) {
    if (prev != CallPhase.idle || next == CallPhase.idle) return;
    final router = ref.read(routerProvider);
    if (router.routerDelegate.currentConfiguration.last.matchedLocation !=
        Routes.call) {
      router.push(Routes.call);
    }
  });
});
