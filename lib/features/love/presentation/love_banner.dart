import 'dart:async';

import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/mood_theme.dart';

const loveBannerDuration = Duration(seconds: 5);

OverlayEntry? _current;

/// Slides a love banner in from the top and removes it after [loveBannerDuration]
/// (or when tapped / swiped up). A new one replaces any banner still showing.
void showLoveBanner(BuildContext context, String message, {Duration duration = loveBannerDuration}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _current?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => LoveBanner(
      message: message,
      duration: duration,
      onRemoved: () {
        if (entry.mounted) entry.remove();
        if (_current == entry) _current = null;
      },
    ),
  );
  _current = entry;
  overlay.insert(entry);
}

class LoveBanner extends StatefulWidget {
  const LoveBanner({super.key, required this.message, required this.onRemoved, this.duration = loveBannerDuration});

  final String message;
  final VoidCallback onRemoved;
  final Duration duration;

  @override
  State<LoveBanner> createState() => _LoveBannerState();
}

class _LoveBannerState extends State<LoveBanner> {
  bool _visible = false;
  Timer? _hideTimer;
  Timer? _removeTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _visible = true);
    });
    _hideTimer = Timer(widget.duration, _dismiss);
  }

  void _dismiss() {
    _hideTimer?.cancel();
    if (!mounted || !_visible && _removeTimer != null) return;
    setState(() => _visible = false);
    _removeTimer ??= Timer(AppMotion.calm, widget.onRemoved);
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _removeTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = theme.brightness;
    final mood = MoodTheme.of(context);
    final (:gradient, text: fg) = mood.textFill(b);

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, 0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
              child: AnimatedSlide(
                offset: _visible ? Offset.zero : const Offset(0, -1.6),
                duration: AppMotion.calm,
                curve: AppMotion.curve,
                child: AnimatedOpacity(
                  opacity: _visible ? 1 : 0,
                  duration: AppMotion.calm,
                  child: Semantics(
                    liveRegion: true,
                    label: widget.message,
                    child: GestureDetector(
                      onTap: _dismiss,
                      onVerticalDragEnd: (d) {
                        if ((d.primaryVelocity ?? 0) < 0) _dismiss();
                      },
                      child: Material(
                        color: Colors.transparent,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: gradient,
                            borderRadius: BorderRadius.circular(AppRadius.card),
                            boxShadow: [BoxShadow(color: mood.accentFor(b).withValues(alpha: 0.4), blurRadius: 32, offset: const Offset(0, 12))],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
                            child: Row(
                              children: [
                                Icon(Icons.favorite_rounded, color: fg, size: 26)
                                    .animate(onPlay: (c) => c.repeat(reverse: true))
                                    .scale(end: const Offset(1.22, 1.22), duration: const Duration(milliseconds: 650), curve: Curves.easeInOut),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(child: Text(widget.message, style: theme.textTheme.titleLarge?.copyWith(color: fg))),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
