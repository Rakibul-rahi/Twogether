import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../app/router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/game_theme.dart';
import '../../../core/widgets/soft_avatar.dart';
import '../../couple/application/couple_providers.dart';
import '../../play/application/game_providers.dart';
import '../../play/domain/game_session.dart';
import '../application/call_controller.dart';
import '../application/call_games.dart';
import '../application/call_media.dart';
import '../../../core/widgets/adaptive.dart';
import 'call_format.dart';
import 'call_games_panel.dart';

/// Keeps the screen on (a seam so widget tests don't need the plugin).
final keepScreenOnProvider = Provider<Future<void> Function(bool on)>(
  (ref) => (on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (e) {
      debugPrint('Wakelock failed: $e');
    }
  },
);

/// Whether the screen stays until closed: an error has to be read.
bool callEndedStaysOpen(CallSession s) => s.error != null;

/// How long "Call ended" stays on screen before it closes itself.
const callEndedLinger = Duration(seconds: 2);

/// The one call screen: ringing (both sides), connecting, the call itself, and how it ended.
/// Opened and closed by [callNavigationProvider]; the call keeps running if the screen is rebuilt.
class CallScreen extends ConsumerStatefulWidget {
  const CallScreen({super.key});

  @override
  ConsumerState<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends ConsumerState<CallScreen> {
  Timer? _tick;
  Timer? _close;
  late final Future<void> Function(bool on) _keepOn;

  // The two videos keep their renderers when they trade places (a key moves the state with the widget).
  final _remoteKey = GlobalKey();
  final _localKey = GlobalKey();

  /// My camera fills the screen and the partner is the small window.
  var _swapped = false;

  /// Top-left of the small window; null until it is first moved (then it sits top right).
  Offset? _smallAt;

  // Games during the call. Once opened the panel stays alive behind the video, so a game is never lost by
  // looking at each other for a moment.
  final _games = GlobalKey<CallGamesPanelState>();
  var _gamesOpen = false;
  var _gamesMade = false;
  String? _firstGame;

  /// Invites that were already waiting when the call screen opened, or that I answered or waved away.
  Set<String>? _oldInvites;

  @override
  void initState() {
    super.initState();
    _keepOn = ref.read(keepScreenOnProvider);
    // Redraws the call timer.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted &&
          ref.read(callControllerProvider).phase == CallPhase.connected) {
        setState(() {});
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _follow(null, ref.read(callControllerProvider));
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _close?.cancel();
    unawaited(_keepOn(false));
    super.dispose();
  }

  void _follow(CallSession? prev, CallSession next) {
    if (prev?.isActive != next.isActive || prev?.isVideo != next.isVideo) {
      unawaited(_keepOn(next.isActive && (next.isVideo || _gamesOpen)));
    }
    if (_canPlay(next)) _takeRequest(ref.read(callGameRequestProvider));
    if (!next.isActive) ref.read(callGameRequestProvider.notifier).clear();
    if (next.phase == CallPhase.ended &&
        !callEndedStaysOpen(next) &&
        _close == null) {
      _close = Timer(callEndedLinger, _leave);
    }
    if (next.phase == CallPhase.idle) _pop();
  }

  void _leave() {
    ref.read(callControllerProvider.notifier).dismiss();
  }

  /// The call is over. A game that was open carries on full screen: it doesn't need the call.
  void _pop() {
    if (!mounted || !context.canPop()) return;
    final game = _gamesOpen ? _games.currentState?.currentGameId : null;
    final router = GoRouter.of(context);
    final pages = router.routerDelegate.currentConfiguration.matches;
    final under = pages.length < 2
        ? null
        : pages[pages.length - 2].matchedLocation;
    if (game == null || under == Routes.playGame(game)) {
      context.pop();
    } else {
      context.pushReplacement(Routes.playGame(game));
    }
  }

  // ── Games ──────────────────────────────────────────────────────────────────────────────────────

  static bool _canPlay(CallSession s) =>
      s.phase == CallPhase.connected || s.phase == CallPhase.reconnecting;

  void _openGames([String? gameId]) {
    if (gameId != null) {
      _oldInvites = {...?_oldInvites, gameId};
      _games.currentState == null
          ? _firstGame = gameId
          : _games.currentState!.open(gameId);
    }
    setState(() => _gamesOpen = _gamesMade = true);
    unawaited(_keepOn(true));
  }

  void _closeGames() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _gamesOpen = false);
    unawaited(_keepOn(ref.read(callControllerProvider).isVideo));
  }

  void _takeRequest(String? gameId) {
    if (gameId == null) return;
    // Not while providers are still telling their listeners.
    scheduleMicrotask(() {
      if (!mounted || ref.read(callGameRequestProvider) != gameId) return;
      ref.read(callGameRequestProvider.notifier).clear();
      _openGames(gameId);
    });
  }

  /// The newest game my partner started during this call, if I haven't opened or waved it away.
  GameSession? _invite() {
    final loaded = ref.watch(gameSessionsProvider).hasValue;
    final open = ref.watch(incomingGameInvitesProvider);
    if (!loaded) return null;
    final old = _oldInvites ??= {for (final g in open) g.id};
    return open.where((g) => !old.contains(g.id)).firstOrNull;
  }

  void _dismissInvite(String id) =>
      setState(() => _oldInvites = {...?_oldInvites, id});

  /// The system back button: one screen back in the games, then back to the video. It never leaves a call.
  void _back() {
    if (_gamesOpen && !(_games.currentState?.back() ?? false)) _closeGames();
  }

  /// How much of the screen the call keeps while a game is open.
  double _stripHeight(
    Size screen,
    EdgeInsets inset, {
    required bool video,
    required bool typing,
  }) =>
      inset.top +
      // While the keyboard is up the call shrinks to one thin row: the game needs the room.
      (typing
          ? _CallStrip.compactHeight
          : video
          ? (screen.height * 0.3).clamp(132.0, 260.0)
          : _CallStrip.minHeight);

  static const _smallSize = Size(110, 160);

  /// On a small phone, or on its side.
  static const _smallSizeLow = Size(72, 104);

  /// Where the top-left of the small window may be: inside the screen, below the status bar and above the
  /// buttons.
  Rect _smallArea(
    BuildContext context,
    Size screen,
    Size small, {
    required bool side,
  }) {
    final inset = MediaQuery.paddingOf(context);
    const m = AppSpacing.md;
    final controls = side ? 120.0 : 230.0;
    final left = inset.left + m;
    final right = (screen.width - small.width - inset.right - m).clamp(
      left,
      1e9,
    );
    final top = inset.top + m;
    final bottom = (screen.height - small.height - controls).clamp(top, 1e9);
    return Rect.fromLTRB(left, top, right, bottom);
  }

  Offset _clampTo(Offset o, Rect area) => Offset(
    o.dx.clamp(area.left, area.right),
    o.dy.clamp(area.top, area.bottom),
  );

  Widget _localVideo(CallMedia media, CallSession s) => _LocalVideo(
    key: _localKey,
    stream: media.localStream,
    mirror: s.frontCamera,
  );

  @override
  Widget build(BuildContext context) {
    ref.listen(callControllerProvider, _follow);
    final s = ref.watch(callControllerProvider);
    final controller = ref.read(callControllerProvider.notifier);
    final partner = ref.watch(partnerProfileProvider).value;
    final name = partner?.firstName ?? 'Your partner';
    final elapsed = s.connectedAt == null
        ? Duration.zero
        : ref.read(callNowProvider)().difference(s.connectedAt!);
    final media = s.mediaOpen ? controller.media : null;
    final showVideo = s.isVideo && media != null && s.phase != CallPhase.ended;
    // Swapping needs my camera on: with it off there is nothing to put on the big screen.
    // The keyboard is read here, above the Scaffold, which hands its body a screen without it.
    final typing = _gamesOpen && MediaQuery.viewInsetsOf(context).bottom > 0;
    final swapped = showVideo && s.cameraOn && _swapped && !_gamesOpen;
    final canPlay = _canPlay(s);
    if (canPlay) {
      ref.listen(callGameRequestProvider, (_, id) => _takeRequest(id));
    }
    final invite = canPlay ? _invite() : null;

    return PopScope(
      // The back button doesn't leave a call: hang up, or wait for the ended screen to close.
      canPop: !s.isActive,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: AppColors.brandNight,
        body: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: LayoutBuilder(
            builder: (context, screen) {
              final side = isShortLandscape(context);
              final inset = MediaQuery.paddingOf(context);
              // While a game is open the call keeps the top of the screen, or the left on a phone on its side.
              final callArea = side
                  ? Rect.fromLTWH(
                      0,
                      0,
                      inset.left + _CallStrip.sideWidth,
                      screen.maxHeight,
                    )
                  : Rect.fromLTWH(
                      0,
                      0,
                      screen.maxWidth,
                      _stripHeight(
                        screen.biggest,
                        inset,
                        video: showVideo,
                        typing: typing,
                      ),
                    );
              final smallSize = side || screen.maxWidth < 400
                  ? _smallSizeLow
                  : _smallSize;
              final smallVideo = showVideo && s.cameraOn;
              return Stack(
                fit: StackFit.expand,
                children: [
                  if (showVideo)
                    Positioned.fromRect(
                      rect: _gamesOpen
                          ? callArea
                          : Offset.zero & screen.biggest,
                      child: swapped
                          ? _localVideo(media, s)
                          : _RemoteVideo(key: _remoteKey, media: media),
                    ),
                  if (!_gamesOpen)
                    SafeArea(
                      child: _FillOrScroll(
                        children: [
                          SizedBox(
                            height: side ? AppSpacing.sm : AppSpacing.xl,
                          ),
                          _Header(
                            name: name,
                            photoUrl: partner?.photoUrl,
                            status: callStatusText(s, elapsed: elapsed),
                            compact:
                                showVideo && s.phase == CallPhase.connected,
                            side: side,
                            // My own picture is at the top right.
                            clearRight: smallVideo
                                ? smallSize.width + AppSpacing.md
                                : 0,
                            ringing:
                                s.phase == CallPhase.outgoing ||
                                s.phase == CallPhase.incoming,
                          ),
                          const Spacer(),
                          if (invite != null)
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                AppSpacing.lg,
                                AppSpacing.sm,
                                // On its side my own picture reaches down to here.
                                AppSpacing.lg +
                                    (side && smallVideo ? smallSize.width : 0),
                                side ? 0 : AppSpacing.md,
                              ),
                              child: _GameInvite(
                                text:
                                    '$name wants to play ${invite.kind.title}',
                                onJoin: () => _openGames(invite.id),
                                onDismiss: () => _dismissInvite(invite.id),
                              ),
                            ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              AppSpacing.sm,
                              AppSpacing.md,
                              side ? AppSpacing.sm : AppSpacing.xl,
                            ),
                            child: _Controls(
                              oneRow: side,
                              session: s,
                              controller: controller,
                              onClose: _leave,
                              onPlay: canPlay ? _openGames : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (smallVideo && !_gamesOpen)
                    Positioned.fill(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final area = _smallArea(
                            context,
                            box.biggest,
                            smallSize,
                            side: side,
                          );
                          final at = _clampTo(
                            _smallAt ?? Offset(area.right, area.top),
                            area,
                          );
                          return Stack(
                            children: [
                              Positioned(
                                left: at.dx,
                                top: at.dy,
                                child: Semantics(
                                  label: swapped
                                      ? 'Partner video. Double tap to swap, drag to move'
                                      : 'Your video. Double tap to swap, drag to move',
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () =>
                                        setState(() => _swapped = !_swapped),
                                    onPanUpdate: (d) => setState(
                                      () => _smallAt = _clampTo(
                                        at + d.delta,
                                        area,
                                      ),
                                    ),
                                    // Settle against the nearer side, so it never hides in the middle.
                                    onPanEnd: (_) => setState(
                                      () => _smallAt = Offset(
                                        at.dx + smallSize.width / 2 <
                                                box.maxWidth / 2
                                            ? area.left
                                            : area.right,
                                        at.dy,
                                      ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.input,
                                      ),
                                      child: SizedBox.fromSize(
                                        size: smallSize,
                                        child: ColoredBox(
                                          color: Colors.black38,
                                          child: swapped
                                              ? _RemoteVideo(
                                                  key: _remoteKey,
                                                  media: media,
                                                )
                                              : _localVideo(media, s),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  if (_gamesOpen)
                    Positioned.fromRect(
                      rect: callArea,
                      child: _CallStrip(
                        name: name,
                        status: callStatusText(s, elapsed: elapsed),
                        session: s,
                        controller: controller,
                        onShowVideo: s.isActive ? _closeGames : null,
                        onClose: _leave,
                        compact: typing && !side,
                        tall: side,
                        preview: showVideo && s.cameraOn
                            ? _localVideo(media, s)
                            : null,
                      ),
                    ),
                  if (_gamesMade)
                    Positioned.fromRect(
                      rect: side
                          ? Rect.fromLTRB(
                              callArea.right,
                              0,
                              screen.maxWidth,
                              screen.maxHeight,
                            )
                          : Rect.fromLTRB(
                              0,
                              callArea.bottom,
                              screen.maxWidth,
                              screen.maxHeight,
                            ),
                      child: Offstage(
                        offstage: !_gamesOpen,
                        child: Column(
                          children: [
                            if (invite != null &&
                                invite.id != _games.currentState?.currentGameId)
                              _GameInvite(
                                text:
                                    '$name wants to play ${invite.kind.title}',
                                onJoin: () => _openGames(invite.id),
                                onDismiss: () => _dismissInvite(invite.id),
                              ),
                            Expanded(
                              // The call has the status bar; the game starts right under the video.
                              child: MediaQuery.removePadding(
                                context: context,
                                removeTop: !side,
                                removeLeft: side,
                                child: CallGamesPanel(
                                  key: _games,
                                  initialGameId: _firstGame,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// "Sam wants to play …", during the call.
class _GameInvite extends StatelessWidget {
  const _GameInvite({
    required this.text,
    required this.onJoin,
    required this.onDismiss,
  });

  final String text;
  final VoidCallback onJoin;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) =>
      GameTheme(child: Builder(builder: _bar));

  Widget _bar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Material(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(color: scheme.onPrimaryContainer),
                ),
              ),
              TextButton(onPressed: onJoin, child: const Text('Join')),
              IconButton(
                tooltip: 'Not now',
                onPressed: onDismiss,
                icon: const Icon(Icons.close_rounded, size: 20),
                color: scheme.onPrimaryContainer,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The call while a game is open: who and how long, the buttons that matter, and my own picture.
class _CallStrip extends StatelessWidget {
  const _CallStrip({
    required this.name,
    required this.status,
    required this.session,
    required this.controller,
    required this.onShowVideo,
    required this.onClose,
    required this.preview,
    this.compact = false,
    this.tall = false,
  });

  static const minHeight = 108.0;
  static const compactHeight = 48.0;

  /// Its width at the side of the games, on a phone on its side.
  static const sideWidth = 224.0;

  /// At the side of the games: name at the top, my picture, the buttons at the bottom.
  final bool tall;

  /// Only the line with the name and the End button (the keyboard is up).
  final bool compact;

  final String name;
  final String status;
  final CallSession session;
  final CallController controller;

  /// Back to the full call screen; null once the call is over.
  final VoidCallback? onShowVideo;
  final VoidCallback onClose;
  final Widget? preview;

  @override
  Widget build(BuildContext context) {
    final s = session;
    const shadows = [Shadow(blurRadius: 8, color: Colors.black87)];
    Widget button(
      IconData icon,
      String label,
      VoidCallback? onPressed, {
      Color? color,
      bool selected = false,
    }) => IconButton.filled(
      tooltip: label,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: color ?? (selected ? Colors.white : Colors.black45),
        foregroundColor: selected && color == null
            ? AppColors.brandNight
            : Colors.white,
      ),
      icon: Icon(icon, size: 22),
    );
    if (compact) {
      return SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '$name · $status',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    shadows: shadows,
                  ),
                ),
              ),
              if (s.isActive)
                IconButton(
                  tooltip: 'End',
                  onPressed: controller.hangUp,
                  icon: const Icon(Icons.call_end_rounded, size: 20),
                  color: Colors.white,
                  style: IconButton.styleFrom(backgroundColor: AppColors.error),
                ),
            ],
          ),
        ),
      );
    }
    final title = Text(
      '$name · $status',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w600,
        shadows: shadows,
      ),
    );
    final buttons = Row(
      children: [
        if (s.isActive) ...[
          button(
            s.micOn ? Icons.mic_rounded : Icons.mic_off_rounded,
            s.micOn ? 'Mute' : 'Unmute',
            controller.toggleMic,
            selected: !s.micOn,
          ),
          if (s.isVideo)
            button(
              s.cameraOn ? Icons.videocam_rounded : Icons.videocam_off_rounded,
              s.cameraOn ? 'Camera off' : 'Camera on',
              controller.toggleCamera,
              selected: !s.cameraOn,
            ),
          button(Icons.open_in_full_rounded, 'Back to the call', onShowVideo),
          button(
            Icons.call_end_rounded,
            'End',
            controller.hangUp,
            color: AppColors.error,
          ),
        ] else
          button(Icons.close_rounded, 'Close', onClose),
      ],
    );
    final small = preview == null
        ? null
        : ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.input),
            child: SizedBox(
              width: 72,
              height: 104,
              child: ColoredBox(color: Colors.black38, child: preview),
            ),
          );
    if (tall) {
      return SafeArea(
        right: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xs),
          child: _FillOrScroll(
            children: [
              title,
              const SizedBox(height: AppSpacing.xs),
              ?small,
              const Spacer(),
              buttons,
            ],
          ),
        ),
      );
    }
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [title, buttons],
              ),
            ),
            ?small,
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.name,
    required this.status,
    required this.compact,
    required this.ringing,
    this.photoUrl,
    this.side = false,
    this.clearRight = 0,
  });

  /// On a phone on its side: the photo beside the name, not above it.
  final bool side;

  /// Room kept free at the right.
  final double clearRight;

  final String name;
  final String? photoUrl;
  final String status;
  final bool compact;
  final bool ringing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shadow = [const Shadow(blurRadius: 8, color: Colors.black54)];
    final left = side || compact;
    final avatar = compact
        ? null
        : SoftAvatar(
            name: name,
            imageUrl: photoUrl,
            size: side ? 72 : 120,
            breathing: ringing,
            glowColor: AppColors.brandHeart,
          );
    final texts = Column(
      crossAxisAlignment: left
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Text(
          name,
          textAlign: left ? null : TextAlign.center,
          style:
              (compact
                      ? theme.textTheme.titleMedium
                      : theme.textTheme.headlineMedium)
                  ?.copyWith(color: Colors.white, shadows: shadow),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          status,
          textAlign: left ? null : TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: Colors.white70,
            shadows: shadow,
          ),
        ),
      ],
    );
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          left ? AppSpacing.lg + clearRight : AppSpacing.lg,
          0,
        ),
        child: side
            ? Row(
                children: [
                  if (avatar != null) ...[
                    avatar,
                    const SizedBox(width: AppSpacing.md),
                  ],
                  Expanded(child: texts),
                ],
              )
            : SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: left
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.center,
                  children: [
                    if (avatar != null) ...[
                      avatar,
                      const SizedBox(height: AppSpacing.lg),
                    ],
                    texts,
                  ],
                ),
              ),
      ),
    );
  }
}

/// A column that fills the height there is (so a [Spacer] works) and scrolls when that isn't enough.
class _FillOrScroll extends StatelessWidget {
  const _FillOrScroll({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverFillRemaining(
        hasScrollBody: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    ],
  );
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.session,
    required this.controller,
    required this.onClose,
    this.onPlay,
    this.oneRow = false,
  });

  final CallSession session;
  final CallController controller;
  final VoidCallback onClose;

  /// Everything in a single row (a phone on its side), instead of End under the others.
  final bool oneRow;

  /// Opens the games; null until we're connected.
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final s = session;
    switch (s.phase) {
      case CallPhase.idle:
        return const SizedBox.shrink();
      case CallPhase.ended:
        // Errors stay until closed (the message has to be read); a normal end closes itself.
        return callEndedStaysOpen(s)
            ? Center(
                child: FilledButton(
                  onPressed: onClose,
                  child: const Text('Close'),
                ),
              )
            : const SizedBox(height: _RoundButton.size);
      case CallPhase.incoming:
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _RoundButton(
              icon: Icons.call_end_rounded,
              label: 'Decline',
              color: AppColors.error,
              onPressed: controller.decline,
            ),
            _RoundButton(
              icon: s.isVideo ? Icons.videocam_rounded : Icons.call_rounded,
              label: 'Accept',
              color: const Color(0xFF2E9E5B),
              onPressed: controller.accept,
            ),
          ],
        );
      case CallPhase.outgoing ||
          CallPhase.connecting ||
          CallPhase.connected ||
          CallPhase.reconnecting:
        final tools = [
          _RoundButton(
            icon: s.micOn ? Icons.mic_rounded : Icons.mic_off_rounded,
            label: s.micOn ? 'Mute' : 'Unmute',
            selected: !s.micOn,
            onPressed: controller.toggleMic,
          ),
          if (s.isVideo)
            _RoundButton(
              icon: s.cameraOn
                  ? Icons.videocam_rounded
                  : Icons.videocam_off_rounded,
              label: s.cameraOn ? 'Camera off' : 'Camera on',
              selected: !s.cameraOn,
              onPressed: controller.toggleCamera,
            ),
          if (s.isVideo)
            _RoundButton(
              icon: Icons.cameraswitch_rounded,
              label: 'Flip',
              onPressed: s.cameraOn ? controller.switchCamera : null,
            ),
          _RoundButton(
            icon: s.speakerOn ? Icons.volume_up_rounded : Icons.hearing_rounded,
            label: s.speakerOn ? 'Speaker' : 'Phone',
            selected: s.speakerOn,
            onPressed: controller.toggleSpeaker,
          ),
        ];
        final end = [
          if (onPlay != null)
            _RoundButton(
              icon: Icons.sports_esports_rounded,
              label: 'Play',
              onPressed: onPlay,
            ),
          _RoundButton(
            icon: Icons.call_end_rounded,
            label: 'End',
            color: AppColors.error,
            onPressed: controller.hangUp,
          ),
        ];
        if (oneRow) {
          return SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              children: [...tools, ...end],
            ),
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: MediaQuery.sizeOf(context).width < 400
                  ? 0
                  : AppSpacing.xs,
              runSpacing: AppSpacing.md,
              children: tools,
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: end,
            ),
          ],
        );
    }
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    this.onPressed,
    this.color,
    this.selected = false,
  });

  static const size = 64.0;

  /// With its label: four fit next to each other on the smallest phones.
  static const width = 72.0;

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final background =
        color ??
        (selected ? Colors.white : Colors.white.withValues(alpha: 0.18));
    final foreground = color != null
        ? Colors.white
        : (selected ? AppColors.brandNight : Colors.white);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: size,
          child: IconButton.filled(
            tooltip: label,
            onPressed: onPressed,
            style: IconButton.styleFrom(
              backgroundColor: background,
              foregroundColor: foreground,
              disabledBackgroundColor: Colors.white.withValues(alpha: 0.08),
            ),
            icon: Icon(icon, size: 28),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        ExcludeSemantics(
          child: SizedBox(
            width: width,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The partner's video, filling the screen.
class _RemoteVideo extends StatefulWidget {
  const _RemoteVideo({super.key, required this.media});

  final CallMedia media;

  @override
  State<_RemoteVideo> createState() => _RemoteVideoState();
}

class _RemoteVideoState extends State<_RemoteVideo> {
  StreamSubscription<MediaStream?>? _sub;
  MediaStream? _stream;

  /// Counts every announcement of the partner's stream, also repeats of the same stream: the audio track is
  /// announced first and the video track a moment later, and the picture only appears if the renderer is
  /// attached again when the video track is there.
  var _announcements = 0;

  @override
  void initState() {
    super.initState();
    _sub = widget.media.remoteStream.listen((s) {
      if (!mounted) return;
      setState(() {
        _stream = s;
        _announcements++;
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _stream == null
      ? const SizedBox.shrink()
      : _StreamView(
          stream: _stream!,
          version: _announcements,
          fit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
        );
}

/// My own camera; it fills whatever space it is given (the small window, or the whole screen when swapped).
class _LocalVideo extends StatelessWidget {
  const _LocalVideo({super.key, required this.stream, required this.mirror});

  final MediaStream? stream;
  final bool mirror;

  @override
  Widget build(BuildContext context) => stream == null
      ? const ColoredBox(color: Colors.black38)
      : _StreamView(
          stream: stream!,
          mirror: mirror,
          fit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
        );
}

/// Shows one media stream through its own renderer.
class _StreamView extends StatefulWidget {
  const _StreamView({
    required this.stream,
    required this.fit,
    this.version = 0,
    this.mirror = false,
  });

  final MediaStream stream;

  /// Changes whenever the stream is announced again (see `_RemoteVideoState`): the renderer is attached again.
  final int version;
  final RTCVideoViewObjectFit fit;
  final bool mirror;

  @override
  State<_StreamView> createState() => _StreamViewState();
}

class _StreamViewState extends State<_StreamView> {
  final _renderer = RTCVideoRenderer();
  var _ready = false;

  @override
  void initState() {
    super.initState();
    _renderer.initialize().then((_) {
      if (!mounted) return;
      _renderer.srcObject = widget.stream;
      setState(() => _ready = true);
    });
  }

  @override
  void didUpdateWidget(_StreamView old) {
    super.didUpdateWidget(old);
    if (_ready &&
        (old.stream != widget.stream || old.version != widget.version)) {
      _renderer.srcObject = widget.stream;
    }
  }

  @override
  void dispose() {
    _renderer.srcObject = null;
    unawaited(_renderer.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ready
      ? RTCVideoView(_renderer, objectFit: widget.fit, mirror: widget.mirror)
      : const SizedBox.shrink();
}
