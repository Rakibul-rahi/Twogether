import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/game_theme.dart';
import '../theme/mood_theme.dart';

/// How long a soft banner stays up.
const softBannerDuration = Duration(seconds: 5);

OverlayEntry? _current;

/// Slides a soft banner in from the top ("Sara sent you a quiz", "Sara: miss you") for [softBannerDuration]. Tapping it runs
/// [onTap] and dismisses it; swiping up just dismisses it. A new one replaces any banner still showing.
/// [game]: it is about a game, so it keeps the games' look instead of the mood's.
void showSoftBanner(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String subtitle,
  required VoidCallback onTap,
  bool game = false,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _current?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _themed(
      game: game,
      child: SoftBanner(
        icon: icon,
        title: title,
        subtitle: subtitle,
        onTap: onTap,
        onRemoved: () {
          if (entry.mounted) entry.remove();
          if (_current == entry) _current = null;
        },
      ),
    ),
  );
  _current = entry;
  overlay.insert(entry);
}

Widget _themed({required bool game, required Widget child}) =>
    game ? GameTheme(child: child) : child;

/// The banner itself: mood-coloured, with a title and a line, dismissed by timer, tap or swipe.
class SoftBanner extends StatefulWidget {
  const SoftBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.onRemoved,
    this.duration = softBannerDuration,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final VoidCallback onRemoved;
  final Duration duration;

  @override
  State<SoftBanner> createState() => _SoftBannerState();
}

class _SoftBannerState extends State<SoftBanner> {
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
    if (!mounted || _removeTimer != null) return;
    setState(() => _visible = false);
    _removeTimer = Timer(AppMotion.calm, widget.onRemoved);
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
    final reduce = MediaQuery.disableAnimationsOf(context);
    final duration = reduce ? Duration.zero : AppMotion.calm;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxContentWidth,
              ),
              child: AnimatedSlide(
                offset: _visible ? Offset.zero : const Offset(0, -1.6),
                duration: duration,
                curve: AppMotion.curve,
                child: AnimatedOpacity(
                  opacity: _visible ? 1 : 0,
                  duration: duration,
                  child: Semantics(
                    liveRegion: true,
                    button: true,
                    label: '${widget.title}. ${widget.subtitle}',
                    excludeSemantics: true,
                    onTap: () {
                      widget.onTap();
                      _dismiss();
                    },
                    child: GestureDetector(
                      onTap: () {
                        widget.onTap();
                        _dismiss();
                      },
                      onVerticalDragEnd: (d) {
                        if ((d.primaryVelocity ?? 0) < 0) _dismiss();
                      },
                      child: Material(
                        color: Colors.transparent,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: gradient,
                            borderRadius: BorderRadius.circular(AppRadius.card),
                            boxShadow: [
                              BoxShadow(
                                color: mood.accentFor(b).withValues(alpha: 0.4),
                                blurRadius: 32,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Row(
                              children: [
                                Icon(widget.icon, color: fg, size: 26),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.title,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(color: fg),
                                      ),
                                      Text(
                                        widget.subtitle,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: fg.withValues(alpha: 0.9),
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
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
