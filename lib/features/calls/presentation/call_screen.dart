import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/soft_avatar.dart';
import '../../couple/application/couple_providers.dart';
import '../application/call_controller.dart';
import '../application/call_media.dart';
import '../domain/call.dart';
import 'call_format.dart';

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

/// Whether the call screen shows connection details, and keeps a dropped call on screen so they can be read.
/// Off: the QA that needed them is done. Set to `!appEnv.isProd` to bring them back in dev builds.
final callDiagnosticsVisibleProvider = Provider<bool>((ref) => false);

/// Whether the screen stays until closed: an error has to be read, and in dev builds so does the connection
/// detail of a call that dropped.
bool callEndedStaysOpen(CallSession s, {required bool diagnostics}) =>
    s.error != null || (diagnostics && s.endReason == CallEndReason.network);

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
      unawaited(_keepOn(next.isActive && next.isVideo));
    }
    if (next.phase == CallPhase.ended &&
        !callEndedStaysOpen(
          next,
          diagnostics: ref.read(callDiagnosticsVisibleProvider),
        ) &&
        _close == null) {
      _close = Timer(callEndedLinger, _leave);
    }
    if (next.phase == CallPhase.idle) _pop();
  }

  void _leave() {
    ref.read(callControllerProvider.notifier).dismiss();
  }

  void _pop() {
    if (mounted && context.canPop()) context.pop();
  }

  static const _smallSize = Size(110, 160);

  /// Where the top-left of the small window may be: inside the screen, below the status bar and above the
  /// buttons.
  Rect _smallArea(BuildContext context, Size screen) {
    final inset = MediaQuery.paddingOf(context);
    const m = AppSpacing.md;
    const controls = 230.0;
    final left = m;
    final right = (screen.width - _smallSize.width - m).clamp(left, 1e9);
    final top = inset.top + m;
    final bottom = (screen.height - _smallSize.height - controls).clamp(
      top,
      1e9,
    );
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
    final showDetails = ref.watch(callDiagnosticsVisibleProvider);
    final showVideo = s.isVideo && media != null && s.phase != CallPhase.ended;
    // Swapping needs my camera on: with it off there is nothing to put on the big screen.
    final swapped = showVideo && s.cameraOn && _swapped;

    return PopScope(
      // The back button doesn't leave a call: hang up, or wait for the ended screen to close.
      canPop: !s.isActive,
      child: Scaffold(
        backgroundColor: AppColors.brandNight,
        body: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (showVideo)
                swapped
                    ? _localVideo(media, s)
                    : _RemoteVideo(key: _remoteKey, media: media),
              SafeArea(
                child: Column(
                  children: [
                    const SizedBox(height: AppSpacing.xl),
                    _Header(
                      name: name,
                      photoUrl: partner?.photoUrl,
                      status: callStatusText(s, elapsed: elapsed),
                      compact: showVideo && s.phase == CallPhase.connected,
                      ringing:
                          s.phase == CallPhase.outgoing ||
                          s.phase == CallPhase.incoming,
                    ),
                    if (showDetails && s.diagnostics != null)
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.md,
                          // Clear of my own preview in the corner.
                          showVideo && s.cameraOn ? 134 : AppSpacing.md,
                          0,
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black45,
                            borderRadius: BorderRadius.circular(
                              AppRadius.input,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: SelectableText(
                              s.diagnostics!.summary,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                height: 1.35,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ),
                      ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        0,
                        AppSpacing.lg,
                        AppSpacing.xl,
                      ),
                      child: _Controls(
                        showDetails: showDetails,
                        session: s,
                        controller: controller,
                        onClose: _leave,
                      ),
                    ),
                  ],
                ),
              ),
              if (showVideo && s.cameraOn)
                Positioned.fill(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final area = _smallArea(context, box.biggest);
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
                                  () => _smallAt = _clampTo(at + d.delta, area),
                                ),
                                // Settle against the nearer side, so it never hides in the middle.
                                onPanEnd: (_) => setState(
                                  () => _smallAt = Offset(
                                    at.dx + _smallSize.width / 2 <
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
                                    size: _smallSize,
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
            ],
          ),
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
  });

  final String name;
  final String? photoUrl;
  final String status;
  final bool compact;
  final bool ringing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shadow = [const Shadow(blurRadius: 8, color: Colors.black54)];
    return Semantics(
      liveRegion: true,
      child: Column(
        children: [
          if (!compact) ...[
            SoftAvatar(
              name: name,
              imageUrl: photoUrl,
              size: 120,
              breathing: ringing,
              glowColor: AppColors.brandHeart,
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          Text(
            name,
            style:
                (compact
                        ? theme.textTheme.titleMedium
                        : theme.textTheme.headlineMedium)
                    ?.copyWith(color: Colors.white, shadows: shadow),
          ),
          const SizedBox(height: AppSpacing.xs),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Text(
              status,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: Colors.white70,
                shadows: shadow,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.session,
    required this.controller,
    required this.onClose,
    required this.showDetails,
  });

  final bool showDetails;

  final CallSession session;
  final CallController controller;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final s = session;
    switch (s.phase) {
      case CallPhase.idle:
        return const SizedBox.shrink();
      case CallPhase.ended:
        // Errors stay until closed (the message has to be read); a normal end closes itself.
        return callEndedStaysOpen(s, diagnostics: showDetails)
            ? FilledButton(onPressed: onClose, child: const Text('Close'))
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
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: [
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
                  icon: s.speakerOn
                      ? Icons.volume_up_rounded
                      : Icons.hearing_rounded,
                  label: s.speakerOn ? 'Speaker' : 'Phone',
                  selected: s.speakerOn,
                  onPressed: controller.toggleSpeaker,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            _RoundButton(
              icon: Icons.call_end_rounded,
              label: 'End',
              color: AppColors.error,
              onPressed: controller.hangUp,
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
          child: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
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
