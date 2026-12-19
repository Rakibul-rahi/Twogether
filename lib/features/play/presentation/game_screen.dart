import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/game_theme.dart';
import '../../../core/theme/mood_theme.dart';
import '../../../core/utils/clock.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/premium_card.dart';
import '../../../core/widgets/screen_body.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../application/game_providers.dart';
import '../domain/game_logic.dart';
import '../domain/game_session.dart';
import '../domain/game_round.dart';
import 'date_screen.dart';
import '../application/play_sync.dart';
import 'draw_screen.dart';
import 'play_nav.dart';
import 'widgets/game_notice.dart';
import 'widgets/offline_banner.dart';

/// Playing one Would You Rather game: pick a side each round, see the reveal when you have both picked,
/// then the results. All state lives in Firestore, so leaving and coming back picks up where you were.
class GameScreen extends StatelessWidget {
  const GameScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context) =>
      GameArea(child: _Game(sessionId: sessionId));
}

class _Game extends ConsumerStatefulWidget {
  const _Game({required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<_Game> createState() => _GameState();
}

class _GameState extends ConsumerState<_Game> {
  int? _selected;
  final _text = TextEditingController();

  /// The round whose pick is being saved. Firestore counts my pick locally before the server has it, so
  /// without this the next question would flash up (and my partner's pick be asked for too early).
  int? _sendingRound;

  /// The round whose reveal is on screen (set right after I lock in a pick).
  int? _reveal;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _lockIn(GameSession s) async {
    final choice = _selected;
    final words = _text.text.trim();
    if (s.kind.isFreeText ? words.isEmpty : choice == null) return;
    final round = s.doneBy(ref.read(currentUidProvider) ?? '');
    setState(() => _sendingRound = round);
    final ok = await guarded(
      context,
      () => s.kind.isFreeText
          ? ref.read(gameActionsProvider).pick(s, text: words)
          : ref.read(gameActionsProvider).pick(s, value: choice),
      action: 'save your pick',
    );
    if (!mounted) return;
    setState(() {
      _sendingRound = null;
      if (ok) {
        _selected = null;
        _text.clear();
        _reveal = round;
      }
    });
    if (ok && round + 1 >= s.roundCount) {
      ref.read(analyticsProvider).gameCompleted(kind: s.kind.analyticsLabel);
    }
  }

  Future<void> _end(GameSession s) async {
    final ok = await guarded(
      context,
      () => ref.read(gameActionsProvider).end(s.id),
      action: 'end the game',
    );
    if (ok) {
      ref.read(analyticsProvider).gameAbandoned(kind: s.kind.analyticsLabel);
    }
  }

  Future<void> _again(GameKind kind) async {
    final nav = PlayNav.of(context);
    String? id;
    final ok = await guarded(context, () async {
      id = await ref.read(gameActionsProvider).start(kind);
    }, action: 'start the game');
    if (!ok || id == null || !mounted) return;
    ref.read(analyticsProvider).gameStarted(kind: kind.analyticsLabel);
    nav.replace(id!);
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.sessionId;
    final session = ref.watch(gameSessionProvider(id));
    final uid = ref.watch(currentUidProvider);
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final now = ref.watch(clockProvider).value ?? DateTime.now();

    Widget scaffold(Widget body, {String title = 'Play together'}) => Scaffold(
      appBar: AppBar(title: Text(title)),
      body: body,
    );

    return session.when(
      loading: () => scaffold(const Center(child: CircularProgressIndicator())),
      error: (e, _) => scaffold(
        GameNotice(
          icon: Icons.cloud_off_rounded,
          title: "Couldn't open the game",
          text: friendlyError(e, action: 'open this game'),
          action: GradientButton(
            label: 'Try again',
            expanded: false,
            onPressed: () => ref.invalidate(gameSessionProvider(id)),
          ),
        ),
      ),
      data: (s) {
        if (s == null || uid == null) {
          return scaffold(
            GameNotice(
              icon: Icons.undo_rounded,
              title: 'This game was withdrawn',
              text: 'The invite is no longer there.',
              action: GradientButton(
                label: 'Back',
                expanded: false,
                onPressed: () => PlayNav.of(context).back(),
              ),
            ),
          );
        }
        final dateId = s.partOf;
        Widget titled(Widget body) => scaffold(
          Column(
            children: [
              // Always in the tree, so going offline never rebuilds the game from scratch.
              OfflineBanner(session: s),
              // A game played as a step of a date night: a way back to the date.
              if (dateId != null)
                _DateBar(
                  // Always to the date itself, even when the game was opened from a notification.
                  onBack: () => PlayNav.of(context).backToDate(dateId),
                ),
              Expanded(child: body),
            ],
          ),
          title: s.kind.title,
        );
        if (s.kind == GameKind.date) {
          return titled(DateNightView(session: s, onEnd: () => _end(s)));
        }
        if (s.kind == GameKind.draw) {
          return titled(
            DrawGameView(
              session: s,
              onAgain: () => _again(s.kind),
              onEnd: () => _end(s),
            ),
          );
        }
        final prompts = ref.watch(gameContentProvider(s));
        if (prompts == null) {
          return titled(
            GameNotice(
              icon: Icons.system_update_rounded,
              title: 'Update to open this game',
              text: "This game isn't available in this version of the app yet.",
              action: GradientButton(
                label: 'Back',
                expanded: false,
                onPressed: () => PlayNav.of(context).back(),
              ),
            ),
          );
        }
        final phase = phaseFor(s, uid, now);
        final reveal = _reveal;
        if (reveal != null && reveal < s.roundCount) {
          return titled(
            _RevealView(
              key: ValueKey(
                '${s.id}/$reveal',
              ), // "Don't wait" lasts for one round
              session: s,
              prompt: prompts[reveal],
              round: reveal,
              partner: partner,
              last: reveal + 1 >= s.roundCount,
              onNext: () => setState(() => _reveal = null),
            ),
          );
        }
        final sendingRound = _sendingRound;
        if (sendingRound != null || phase == GamePhase.yourTurn) {
          final round = sendingRound ?? s.doneBy(uid);
          return titled(
            _QuestionView(
              prompt: prompts[round],
              round: round,
              total: s.roundCount,
              selected: _selected,
              controller: _text,
              canLock: s.kind.isFreeText
                  ? _text.text.trim().isNotEmpty
                  : _selected != null,
              onTextChanged: () => setState(() {}),
              sending: sendingRound != null,
              onSelect: (i) => setState(() => _selected = i),
              onLock: () => _lockIn(s),
            ),
          );
        }
        if (s.doneBy(uid) < s.roundCount) {
          // Over (expired or ended) before I finished.
          return titled(
            GameNotice(
              icon: Icons.schedule_rounded,
              title: phase == GamePhase.expired
                  ? 'This game expired'
                  : 'This game was ended',
              text: 'You can start a new one any time.',
              action: GradientButton(
                label: 'Play again',
                expanded: false,
                onPressed: () => _again(s.kind),
              ),
            ),
          );
        }
        return titled(
          _ResultsView(
            session: s,
            prompts: prompts,
            phase: phase,
            partner: partner,
            onAgain: () => _again(s.kind),
            onEnd: () => _end(s),
          ),
        );
      },
    );
  }
}

/// One round: two options, lock in your pick.
class _QuestionView extends StatelessWidget {
  const _QuestionView({
    required this.prompt,
    required this.round,
    required this.total,
    required this.selected,
    required this.controller,
    required this.canLock,
    required this.onTextChanged,
    required this.sending,
    required this.onSelect,
    required this.onLock,
  });

  final GameRound prompt;
  final int round;
  final int total;
  final int? selected;
  final TextEditingController controller;
  final bool canLock;
  final VoidCallback onTextChanged;
  final bool sending;
  final ValueChanged<int> onSelect;
  final VoidCallback onLock;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Semantics(
            label: 'Round ${round + 1} of $total',
            child: LinearProgressIndicator(
              value: (round + 1) / total,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        Expanded(
          child: ScreenBody(
            children: [
              Text(
                'ROUND ${round + 1} OF $total',
                style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.4),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(prompt.question, style: theme.textTheme.headlineSmall),
              if (prompt.detail != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(prompt.detail!, style: theme.textTheme.headlineMedium),
              ],
              const SizedBox(height: AppSpacing.lg),
              if (prompt.freeText)
                TextField(
                  controller: controller,
                  enabled: !sending,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 280,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => onTextChanged(),
                  decoration: const InputDecoration(
                    hintText: 'Your answer stays hidden until you both answer',
                  ),
                )
              else
                for (final (i, option) in prompt.options.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: _ChoiceTile(
                      letter: prompt.letterFor(i),
                      text: option,
                      selected: selected == i,
                      onTap: sending ? null : () => onSelect(i),
                    ),
                  ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: GradientButton(
              label: 'Lock in',
              icon: Icons.lock_rounded,
              loading: sending,
              onPressed: canLock ? onLock : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.letter,
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String letter;
  final String text;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return PremiumCard(
      tint: selected ? MoodTheme.of(context).accentFor(theme.brightness) : null,
      onTap: onTap,
      semanticLabel: 'Option $letter: $text${selected ? ', selected' : ''}',
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: selected
                ? primary
                : primary.withValues(alpha: 0.12),
            foregroundColor: selected ? theme.colorScheme.onPrimary : primary,
            child: Text(letter),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(text, style: theme.textTheme.titleMedium)),
          if (selected) Icon(Icons.check_circle_rounded, color: primary),
        ],
      ),
    );
  }
}

/// Right after locking in: my pick next to my partner's, or a wait line that fills in live.
class _RevealView extends ConsumerStatefulWidget {
  const _RevealView({
    super.key,
    required this.session,
    required this.prompt,
    required this.round,
    required this.partner,
    required this.last,
    required this.onNext,
  });

  final GameSession session;
  final GameRound prompt;
  final int round;
  final String partner;
  final bool last;
  final VoidCallback onNext;

  @override
  ConsumerState<_RevealView> createState() => _RevealViewState();
}

class _RevealViewState extends ConsumerState<_RevealView> {
  /// I chose to carry on without waiting for my partner (this round only).
  bool _dontWait = false;

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final prompt = widget.prompt;
    final round = widget.round;
    final partner = widget.partner;
    final last = widget.last;
    final theme = Theme.of(context);
    final rounds = ref.watch(gameRoundsProvider(session.id));
    final picks = rounds.value?[round];
    final both = picks?.revealed ?? false;
    final mine = picks == null
        ? null
        : _pickLabel(prompt, picks.mine, picks.mineText);
    final theirs = picks == null
        ? null
        : _pickLabel(prompt, picks.theirs, picks.theirsText);
    final noun = prompt.freeText ? 'answer' : 'pick';
    // In a call with "play in sync" on, the next round waits until my partner has answered this one too.
    final waitForPartner = mustWaitForPartner(
      inCall: PlayNav.of(context).inCall,
      sync: ref.watch(playInSyncProvider),
      partnerAnswered: picks?.theirs != null || picks?.theirsText != null,
      dontWait: _dontWait,
    );

    return Column(
      children: [
        Expanded(
          child: ScreenBody(
            children: [
              Text(
                'ROUND ${round + 1} OF ${session.roundCount}',
                style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.4),
              ),
              const SizedBox(height: AppSpacing.md),
              _PickLine(who: prompt.myLabel ?? 'You', text: mine ?? '…'),
              const SizedBox(height: AppSpacing.sm),
              if (theirs != null)
                _PickLine(who: prompt.theirLabel ?? partner, text: theirs)
              else
                PremiumCard(
                  child: Row(
                    children: [
                      Icon(
                        Icons.hourglass_top_rounded,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          "Waiting for $partner's $noun. It shows up here when they lock in.",
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              if (both && !prompt.freeText) ...[
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      picks!.matched
                          ? Icons.favorite_rounded
                          : Icons.compare_arrows_rounded,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      picks.matched
                          ? (prompt.matchedText ?? 'You matched!')
                          : (prompt.missedText ?? 'Different picks'),
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GradientButton(
                  label: waitForPartner
                      ? 'Waiting for $partner…'
                      : (last ? 'See results' : 'Next round'),
                  onPressed: waitForPartner ? null : widget.onNext,
                ),
                if (waitForPartner)
                  TextButton(
                    onPressed: () => setState(() => _dontWait = true),
                    child: const Text("Don't wait"),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PickLine extends StatelessWidget {
  const _PickLine({required this.who, required this.text});

  final String who;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PremiumCard(
      semanticLabel: '$who picked $text',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            who.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.2),
          ),
          const SizedBox(height: 2),
          Text(text, style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}

/// After my last round: the score so far and every round side by side. Fills in as my partner plays.
class _ResultsView extends ConsumerWidget {
  const _ResultsView({
    required this.session,
    required this.prompts,
    required this.phase,
    required this.partner,
    required this.onAgain,
    required this.onEnd,
  });

  final GameSession session;
  final List<GameRound> prompts;
  final GamePhase phase;
  final String partner;
  final VoidCallback onAgain;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final rounds = ref.watch(gameRoundsProvider(session.id));

    if (rounds.hasError && !rounds.hasValue) {
      return GameNotice(
        icon: Icons.cloud_off_rounded,
        title: "Couldn't load the results",
        text: friendlyError(rounds.error!, action: 'load the results'),
        action: GradientButton(
          label: 'Try again',
          expanded: false,
          onPressed: () {
            ref.invalidate(gameSessionProvider(session.id));
            ref.invalidate(gamePickProvider);
          },
        ),
      );
    }
    final list = rounds.value;
    if (list == null) return const Center(child: CircularProgressIndicator());

    final summary = summarize(list);
    final trivia = session.kind == GameKind.trivia;
    final uid = ref.watch(currentUidProvider) ?? '';
    final score = trivia ? triviaScore(session, list, uid) : null;
    final scored = !session.kind.isFreeText && !trivia;
    final percent = scored ? summary.percent : null;
    final waiting = phase == GamePhase.waitingForPartner;

    return ScreenBody(
      children: [
        if (score != null && score.answered > 0) ...[
          Center(
            child: Text(
              'You knew ${score.iKnew} of ${score.iGuessed}',
              style: theme.textTheme.headlineMedium,
            ),
          ),
          Center(
            child: Text(
              '$partner knew ${score.theyKnew} of ${score.theyGuessed}',
              style: theme.textTheme.headlineMedium,
            ),
          ),
        ] else if (percent != null) ...[
          Center(
            child: Text('$percent%', style: theme.textTheme.displayMedium),
          ),
          Center(
            child: Text(
              summary.complete
                  ? matchHeadline(percent)
                  : 'So far, ${summary.matches} of ${summary.revealed} matched',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
          ),
        ] else
          Center(
            child: Text(
              scored || summary.revealed == 0
                  ? 'Waiting for $partner'
                  : (summary.complete ? 'All in' : 'So far'),
              style: theme.textTheme.headlineSmall,
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        Center(
          child: Text(
            switch (phase) {
              GamePhase.waitingForPartner =>
                'Each round shows up as $partner locks it in.',
              GamePhase.ended => 'This game was ended early.',
              GamePhase.expired => 'This game expired.',
              _ => 'Here is every round side by side.',
            },
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        for (final r in list)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _RoundCard(
              picks: r,
              prompt: prompts[r.round],
              partner: partner,
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        if (!waiting) GradientButton(label: 'Play again', onPressed: onAgain),
        if (waiting)
          TextButton(onPressed: onEnd, child: const Text('End this game')),
      ],
    );
  }
}

class _RoundCard extends StatelessWidget {
  const _RoundCard({
    required this.picks,
    required this.prompt,
    required this.partner,
  });

  final RoundPicks picks;
  final GameRound prompt;
  final String partner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final mine = _pickLabel(prompt, picks.mine, picks.mineText);
    final theirs = _pickLabel(prompt, picks.theirs, picks.theirsText);
    final meLabel = prompt.myLabel ?? 'You';
    final themLabel = prompt.theirLabel ?? partner;
    String line(String who, String? answer) => '$who: ${answer ?? 'waiting…'}';
    return PremiumCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      semanticLabel:
          'Round ${picks.round + 1}. ${line(meLabel, mine)}. ${line(themLabel, theirs)}',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  prompt.summary,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(line(meLabel, mine), style: theme.textTheme.bodyMedium),
                Text(
                  line(themLabel, theirs),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          if (picks.revealed && !prompt.freeText)
            Icon(
              picks.matched
                  ? Icons.favorite_rounded
                  : Icons.compare_arrows_rounded,
              color: theme.colorScheme.primary,
            ),
        ],
      ),
    );
  }
}

/// What to show for one person's answer: the chosen option, the written words, or null if not in yet.
String? _pickLabel(GameRound round, int? pick, String? text) =>
    round.freeText ? text : (pick == null ? null : round.optionText(pick));

/// Above a game that is a step of a date night.
class _DateBar extends StatelessWidget {
  const _DateBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xxs,
        ),
        child: Row(
          children: [
            Icon(
              Icons.nightlife_rounded,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                'Part of your date night',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            TextButton(
              onPressed: onBack,
              child: const Text('Back to the date'),
            ),
          ],
        ),
      ),
    );
  }
}
