import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/clock.dart';
import '../../profile/application/profile_providers.dart';
import '../../timeline/application/timeline_providers.dart';
import '../domain/date_theme.dart';
import '../domain/draw_logic.dart';
import '../domain/game_logic.dart';
import '../domain/game_session.dart';
import 'draw_providers.dart';
import 'game_providers.dart';

/// Stamps "I'm here" on a date night while its screen is open, so the other one sees we're both in.
final datePresenceProvider = Provider.autoDispose.family<void, String>((
  ref,
  dateId,
) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final uid = ref.watch(currentUidProvider);
  if (coupleId == null || uid == null) return;
  final repo = ref.watch(drawRepositoryProvider);
  Future<void> beat() async {
    try {
      await repo.stampPresence(coupleId: coupleId, sessionId: dateId, uid: uid);
    } catch (e) {
      debugPrint('Date presence failed: $e');
    }
  }

  unawaited(beat());
  final timer = Timer.periodic(drawPresenceEvery, (_) => unawaited(beat()));
  ref.onDispose(timer.cancel);
});

/// Starting and moving through a date night. Methods throw on failure (screens wrap calls in `guarded`).
class DateActions {
  DateActions(this._ref);

  final Ref _ref;

  (String, String) _who() {
    final coupleId = _ref.read(currentCoupleIdProvider);
    final uid = _ref.read(currentUidProvider);
    if (coupleId == null || uid == null) throw StateError('Not paired');
    return (coupleId, uid);
  }

  /// Starts a date night on [theme]; returns its id.
  Future<String> start(DateTheme theme) {
    final (coupleId, uid) = _who();
    return _ref
        .read(gameRepositoryProvider)
        .createDate(
          coupleId: coupleId,
          uid: uid,
          themeId: theme.id,
          steps: theme.steps.length,
        );
  }

  /// Starts the game of the step [date] is on; returns the game's id.
  Future<String> startStep(GameSession date, DateTheme theme) {
    final (coupleId, uid) = _who();
    final step = theme.steps[date.step];
    if (step is! DateGame) throw StateError('Not a game step');
    return _ref
        .read(gameRepositoryProvider)
        .startDateStep(
          coupleId: coupleId,
          dateId: date.id,
          step: date.step,
          uid: uid,
          kind: step.kind,
          packId: step.packId,
          promptIds: step.promptIds,
          roundCount: step.roundCount,
        );
  }

  /// On to the next step (or done, after the last one). Also how a step is skipped.
  Future<void> next(GameSession date, DateTheme theme) {
    final (coupleId, _) = _who();
    return _ref
        .read(gameRepositoryProvider)
        .advanceDate(
          coupleId: coupleId,
          dateId: date.id,
          from: date.step,
          finishing: date.step + 1 >= theme.steps.length,
        );
  }

  /// Adds the date to the relationship timeline (only when one of us asks).
  Future<void> saveToTimeline(DateTheme theme) {
    final (coupleId, uid) = _who();
    return _ref
        .read(timelineRepositoryProvider)
        .add(
          coupleId,
          uid,
          title: 'Date night: ${theme.title}',
          date: DateTime.now(),
        );
  }
}

final dateActionsProvider = Provider<DateActions>(DateActions.new);

/// Whether a date's step game is over (finished by both of us, ended or expired), live. Null while it loads;
/// a game that was withdrawn counts as over.
final dateChildOverProvider = Provider.autoDispose.family<bool?, String>((
  ref,
  childId,
) {
  final child = ref.watch(gameSessionProvider(childId));
  final s = child.value;
  if (s == null) return child.isLoading ? null : true;
  final phase = phaseFor(
    s,
    ref.watch(currentUidProvider) ?? '',
    ref.watch(clockProvider).value ?? DateTime.now(),
  );
  return phase == GamePhase.finished ||
      phase == GamePhase.ended ||
      phase == GamePhase.expired;
});
