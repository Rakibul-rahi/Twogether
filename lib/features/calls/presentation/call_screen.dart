import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/config/app_env.dart';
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

/// Whether the call screen shows connection details (dev builds only), and keeps a dropped call on screen so
/// they can be read.
final callDiagnosticsVisibleProvider = Provider<bool>((ref) => !appEnv.isProd);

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
              if (showVideo) _RemoteVideo(media: media),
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
                Positioned(
                  top: MediaQuery.paddingOf(context).top + AppSpacing.md,
                  right: AppSpacing.md,
                  child: _LocalPreview(
                    stream: media.localStream,
                    mirror: s.frontCamera,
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
  const _RemoteVideo({required this.media});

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

/// My own camera, small, in the corner.
class _LocalPreview extends StatelessWidget {
  const _LocalPreview({required this.stream, required this.mirror});

  final MediaStream? stream;
  final bool mirror;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(AppRadius.input),
    child: Container(
      width: 110,
      height: 160,
      color: Colors.black38,
      child: stream == null
          ? null
          : _StreamView(
              stream: stream!,
              mirror: mirror,
              fit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
            ),
    ),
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
