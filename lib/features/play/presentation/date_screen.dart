import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/clock.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/premium_card.dart';
import '../../calls/application/call_games.dart';
import '../../calls/domain/call.dart';
import '../../calls/presentation/call_actions.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../application/date_providers.dart';
import '../application/draw_providers.dart';
import '../application/game_providers.dart';
import '../domain/date_theme.dart';
import '../domain/game_session.dart';
import '../../../core/widgets/screen_body.dart';
import 'play_nav.dart';
import 'widgets/game_notice.dart';

/// Shows the date-night themes; picking one starts it and opens it.
Future<void> showDateThemePicker(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ThemePicker(),
    );

class _ThemePicker extends ConsumerStatefulWidget {
  const _ThemePicker();

  @override
  ConsumerState<_ThemePicker> createState() => _ThemePickerState();
}

class _ThemePickerState extends ConsumerState<_ThemePicker> {
  String? _starting;

  Future<void> _start(DateTheme theme) async {
    final sheet = Navigator.of(context);
    final nav = PlayNav.of(context);
    if (!nav.mayOpen()) return;
    setState(() => _starting = theme.id);
    String? id;
    final ok = await guarded(context, () async {
      id = await ref.read(dateActionsProvider).start(theme);
    }, action: 'start the date');
    if (!mounted) return;
    setState(() => _starting = null);
    if (!ok || id == null) return;
    ref.read(analyticsProvider).dateStarted(theme: theme.id);
    sheet.pop();
    nav.open(id!);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xs,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Pick your date night', style: theme.textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'An evening of games and little moments, one step at a time.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            for (final t in dateThemes)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: PremiumCard(
                  onTap: _starting == null ? () => _start(t) : null,
                  semanticLabel: 'Start ${t.title}',
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.title, style: theme.textTheme.titleMedium),
                            Text(
                              t.blurb,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${t.steps.length} steps · about ${t.minutes} minutes',
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                      if (_starting == t.id)
                        const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        Icon(
                          Icons.chevron_right_rounded,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A date night on screen: where we are, the step to do now, and the steps behind and ahead.
class DateNightView extends ConsumerStatefulWidget {
  const DateNightView({super.key, required this.session, required this.onEnd});

  final GameSession session;
  final VoidCallback onEnd;

  @override
  ConsumerState<DateNightView> createState() => _DateNightViewState();
}

class _DateNightViewState extends ConsumerState<DateNightView> {
  bool _busy = false;
  bool _saved = false;

  Future<void> _run(Future<void> Function() task, String action) async {
    setState(() => _busy = true);
    await guarded(context, task, action: action);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _next(DateTheme theme) async {
    final finishing = widget.session.step + 1 >= theme.steps.length;
    setState(() => _busy = true);
    final ok = await guarded(
      context,
      () => ref.read(dateActionsProvider).next(widget.session, theme),
      action: finishing ? 'finish the date' : 'move on',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok && finishing) {
      ref.read(analyticsProvider).dateCompleted(theme: theme.id);
    }
  }

  Future<void> _startStep(DateTheme theme) async {
    final nav = PlayNav.of(context);
    setState(() => _busy = true);
    String? id;
    final ok = await guarded(context, () async {
      id = await ref.read(dateActionsProvider).startStep(widget.session, theme);
    }, action: 'start this step');
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok && id != null) nav.open(id!);
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    ref.watch(datePresenceProvider(session.id));
    final theme = dateThemeById(session.packId);
    if (theme == null) {
      return GameNotice(
        icon: Icons.system_update_rounded,
        title: 'Update to open this date',
        text: "This date night isn't in this version of the app yet.",
        action: GradientButton(
          label: 'Back',
          expanded: false,
          onPressed: () => PlayNav.of(context).back(),
        ),
      );
    }
    if (session.status == GameStatus.ended) {
      return GameNotice(
        icon: Icons.flag_rounded,
        title: 'This date night was ended',
        text: 'Pick another one from Play together whenever you like.',
        action: GradientButton(
          label: 'Back',
          expanded: false,
          onPressed: () => PlayNav.of(context).back(),
        ),
      );
    }
    final uid = ref.watch(currentUidProvider) ?? '';
    final partnerId = ref.watch(partnerIdProvider) ?? '';
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final offline = ref.watch(gameOfflineProvider(session.id)).value ?? false;
    final here =
        !offline && !partnerSeemsAway(session, uid, partnerId, now);
    final childId = dateChildFor(session, session.step);
    final childOver = childId == null
        ? false
        : (ref.watch(dateChildOverProvider(childId)) ?? false);
    final state = dateStepState(
      session,
      theme,
      hasChild: childId != null,
      childOver: childOver,
    );
    final finished = state == DateStepState.finished;
    final t = Theme.of(context);

    return ScreenBody(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      children: [
        Text(theme.title, style: t.textTheme.headlineMedium),
        Text(
          theme.blurb,
          style: t.textTheme.bodyMedium?.copyWith(
            color: t.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Icon(
              Icons.circle,
              size: 10,
              color: here ? t.colorScheme.primary : t.colorScheme.outline,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                offline
                    ? "Can't tell if $partner is here"
                    : here
                    ? '$partner is here'
                    : "$partner isn't here right now",
                style: t.textTheme.bodyMedium,
              ),
            ),
            // Already in the call: nothing to start.
            if (!finished && !PlayNav.of(context).inCall)
              IconButton.filledTonal(
                tooltip: 'Start a video call',
                // The date carries on inside the call once it connects.
                onPressed: () {
                  ref.read(callGameRequestProvider.notifier).ask(session.id);
                  startCallFromUi(context, ref, CallType.video);
                },
                icon: const Icon(Icons.videocam_rounded),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (finished)
          _Finished(
            theme: theme,
            saved: _saved,
            busy: _busy,
            onSave: () async {
              setState(() => _busy = true);
              final ok = await guarded(
                context,
                () => ref.read(dateActionsProvider).saveToTimeline(theme),
                action: 'add it to your timeline',
              );
              if (!mounted) return;
              setState(() {
                _busy = false;
                _saved = _saved || ok;
              });
            },
          )
        else ...[
          Text(
            'STEP ${session.step + 1} OF ${theme.steps.length}',
            style: t.textTheme.labelSmall?.copyWith(letterSpacing: 1.4),
          ),
          const SizedBox(height: AppSpacing.xxs),
          LinearProgressIndicator(
            value: session.step / theme.steps.length,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(height: AppSpacing.md),
          _StepCard(
            step: theme.steps[session.step],
            state: state,
            busy: _busy,
            last: session.step + 1 >= theme.steps.length,
            partner: partner,
            onDone: () => _next(theme),
            onStart: () => _startStep(theme),
            onOpen: childId == null
                ? null
                : () => PlayNav.of(context).open(childId),
            onSkip: () => _run(
              () => ref.read(dateActionsProvider).next(session, theme),
              'skip this step',
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        for (final (i, s) in theme.steps.indexed)
          _StepRow(
            index: i,
            step: s,
            done: i < session.step || finished,
            current: i == session.step && !finished,
          ),
        if (!finished) ...[
          const SizedBox(height: AppSpacing.md),
          TextButton(
            onPressed: _busy ? null : widget.onEnd,
            child: const Text('End the date'),
          ),
        ],
      ],
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.step,
    required this.state,
    required this.busy,
    required this.last,
    required this.partner,
    required this.onDone,
    required this.onStart,
    required this.onOpen,
    required this.onSkip,
  });

  final DateStep step;
  final DateStepState state;
  final bool busy;
  final bool last;
  final String partner;
  final VoidCallback onDone;
  final VoidCallback onStart;
  final VoidCallback? onOpen;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = step;
    final what = switch (s) {
      DateActivity(:final text) => text,
      DateGame(kind: GameKind.draw, :final drawRounds) =>
        'Draw & Guess · $drawRounds rounds, live: you both need to be here.',
      DateGame(:final kind, :final promptIds) =>
        '${kind.title} · ${promptIds.length} ${promptIds.length == 1 ? 'question' : 'rounds'}',
    };
    final status = switch (state) {
      DateStepState.playing => 'In progress. Open it to play your part.',
      DateStepState.gameOver => 'Done! Ready when you are.',
      _ => null,
    };
    return PremiumCard(
      hero: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.title, style: t.textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(what, style: t.textTheme.bodyLarge),
          if (status != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              status,
              style: t.textTheme.bodyMedium?.copyWith(
                color: t.colorScheme.primary,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          switch (state) {
            DateStepState.activity => GradientButton(
              label: last ? 'Done: finish the date' : 'Done',
              loading: busy,
              onPressed: onDone,
            ),
            DateStepState.notStarted => GradientButton(
              label: 'Start',
              icon: Icons.play_arrow_rounded,
              loading: busy,
              onPressed: onStart,
            ),
            DateStepState.playing => GradientButton(
              label: 'Open the game',
              loading: busy,
              onPressed: onOpen,
            ),
            DateStepState.gameOver => GradientButton(
              label: last ? 'Finish the date' : 'Next step',
              loading: busy,
              onPressed: onDone,
            ),
            DateStepState.finished => const SizedBox.shrink(),
          },
          if (state == DateStepState.notStarted ||
              state == DateStepState.playing)
            TextButton(
              onPressed: busy ? null : onSkip,
              child: const Text('Skip this step'),
            ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.index,
    required this.step,
    required this.done,
    required this.current,
  });

  final int index;
  final DateStep step;
  final bool done;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final color = done || current
        ? t.colorScheme.primary
        : t.colorScheme.onSurfaceVariant;
    return Semantics(
      label:
          'Step ${index + 1}, ${step.title}, ${done
              ? 'done'
              : current
              ? 'now'
              : 'coming up'}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
        child: Row(
          children: [
            Icon(
              done
                  ? Icons.check_circle_rounded
                  : current
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: color,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                step.title,
                style: t.textTheme.bodyLarge?.copyWith(
                  fontWeight: current ? FontWeight.w600 : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Finished extends StatelessWidget {
  const _Finished({
    required this.theme,
    required this.saved,
    required this.busy,
    required this.onSave,
  });

  final DateTheme theme;
  final bool saved;
  final bool busy;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return PremiumCard(
      hero: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.favorite_rounded, size: 36, color: t.colorScheme.primary),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'What a night',
            style: t.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          Text(
            'You finished ${theme.title} together.',
            textAlign: TextAlign.center,
            style: t.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          if (saved)
            Text(
              'Added to your timeline',
              textAlign: TextAlign.center,
              style: t.textTheme.titleMedium?.copyWith(
                color: t.colorScheme.primary,
              ),
            )
          else
            GradientButton(
              label: 'Add to our timeline',
              icon: Icons.timeline_rounded,
              loading: busy,
              onPressed: onSave,
            ),
        ],
      ),
    );
  }
}
