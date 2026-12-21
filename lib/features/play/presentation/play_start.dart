import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../application/game_providers.dart';
import '../domain/game_session.dart';
import 'play_nav.dart';
import 'widgets/draw_level_sheet.dart';

/// Starts a game of [kind] with my partner and opens it (the same flow wherever a game card is tapped).
/// Draw & Guess first asks for a level. Returns true if it started.
Future<bool> startGameFlow(
  BuildContext context,
  WidgetRef ref,
  GameKind kind,
) async {
  final nav = PlayNav.of(context);
  if (!nav.mayOpen()) return false;
  final level = kind == GameKind.draw ? await pickDrawLevel(context) : null;
  if (kind == GameKind.draw && (level == null || !context.mounted)) {
    return false;
  }
  String? id;
  final ok = await guarded(context, () async {
    id = await ref
        .read(gameActionsProvider)
        .start(kind, drawLevel: level ?? drawDefaultLevel);
  }, action: 'start the game');
  if (!ok || id == null) return false;
  ref.read(analyticsProvider).gameStarted(kind: kind.analyticsLabel);
  nav.open(id!);
  return true;
}
