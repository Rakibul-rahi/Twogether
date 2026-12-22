import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/screen_body.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../application/doodle_providers.dart';
import '../domain/doodle_canvas.dart';

/// Draw with a finger and send it: it appears on the partner's home-screen widget.
class DoodleScreen extends ConsumerStatefulWidget {
  const DoodleScreen({super.key, this.controller});

  /// Tests pass their own; the app lets the screen create it.
  final DoodleController? controller;

  @override
  ConsumerState<DoodleScreen> createState() => _DoodleScreenState();
}

class _DoodleScreenState extends ConsumerState<DoodleScreen> {
  late final DoodleController _doodle = widget.controller ?? DoodleController();
  final _caption = TextEditingController();
  bool _busy = false;
  bool _drawing =
      false; // while a finger is on the canvas the page must not scroll

  @override
  void dispose() {
    if (widget.controller == null) _doodle.dispose();
    _caption.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final coupleId = ref.read(currentCoupleIdProvider);
    final uid = ref.read(currentUidProvider);
    if (coupleId == null || uid == null || _doodle.isEmpty) return;
    final partner =
        ref.read(partnerProfileProvider).value?.firstName ?? 'your partner';
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.maybeOf(context);
    final nav = Navigator.of(context);
    HapticFeedback.mediumImpact();
    setState(() => _busy = true);
    File? file;
    final ok = await guarded(context, () async {
      final png = await _doodle.toPng();
      file = File(
        '${Directory.systemTemp.path}/doodle_${DateTime.now().microsecondsSinceEpoch}.png',
      )..writeAsBytesSync(png);
      await ref
          .read(doodleRepositoryProvider)
          .send(
            coupleId: coupleId,
            uid: uid,
            png: file!,
            caption: _caption.text,
          );
    }, action: 'send your doodle');
    try {
      file?.deleteSync();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    ref.read(analyticsProvider).doodleSent();
    messenger.showSnackBar(
      SnackBar(content: Text('Sent. It\'s on $partner\'s home screen.')),
    );
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      nav.maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final screen = MediaQuery.sizeOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Draw a doodle')),
      body: ScreenBody(
        physics: _drawing ? const NeverScrollableScrollPhysics() : null,
        children: [
          Text(
            'It appears on $partner\'s home-screen widget.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ListenableBuilder(
            listenable: _doodle,
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Never higher than the screen: the page doesn't scroll while a finger is on the paper.
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: max(200, screen.height - 200),
                    ),
                    child: _Board(
                      controller: _doodle,
                      onTouch: (down) => setState(() => _drawing = down),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _Tools(controller: _doodle),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _caption,
            maxLength: 80,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Add a few words (optional)',
              hintMaxLines: 2,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          ListenableBuilder(
            listenable: _doodle,
            builder: (context, _) => GradientButton(
              label: 'Send to $partner',
              icon: Icons.send_rounded,
              loading: _busy,
              onPressed: _doodle.isEmpty ? null : _send,
            ),
          ),
        ],
      ),
    );
  }
}

class _Board extends StatelessWidget {
  const _Board({required this.controller, required this.onTouch});

  final DoodleController controller;
  final ValueChanged<bool> onTouch;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return DecoratedBox(
      // A hairline over the board's edge, not a shadow.
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.hero),
        border: Border.all(
          color: brightness == Brightness.dark
              ? AppColors.darkLineStrong
              : AppColors.lightLine,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.hero),
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, box) {
              Offset frac(Offset p) =>
                  Offset(p.dx / box.maxWidth, p.dy / box.maxHeight);
              // Raw pointer events: a stroke starts the instant the finger lands (a tap leaves a dot) and
              // the page never scrolls under it.
              return Semantics(
                label: 'Drawing area',
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) {
                    onTouch(true);
                    controller.start(frac(e.localPosition));
                  },
                  onPointerMove: (e) =>
                      controller.extend(frac(e.localPosition)),
                  onPointerUp: (_) => onTouch(false),
                  onPointerCancel: (_) => onTouch(false),
                  child: CustomPaint(
                    painter: _BoardPainter(
                      controller.strokes,
                      controller.strokes.length,
                      controller.strokes.fold(0, (n, s) => n + s.points.length),
                    ),
                    size: Size.infinite,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.strokes, this.strokeCount, this.pointCount);

  final List<Stroke> strokes;
  final int strokeCount;
  final int pointCount;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = doodlePaper);
    paintStrokes(canvas, size, strokes);
  }

  @override
  bool shouldRepaint(_BoardPainter old) =>
      old.strokeCount != strokeCount || old.pointCount != pointCount;
}

class _Tools extends StatelessWidget {
  const _Tools({required this.controller});

  final DoodleController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final c in doodleColors)
              Semantics(
                button: true,
                selected: controller.color == c,
                label: 'Ink colour',
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    controller.setColor(c);
                  },
                  child: AnimatedContainer(
                    duration: AppMotion.press,
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c,
                      border: Border.all(
                        color: controller.color == c
                            ? theme.colorScheme.onSurface
                            : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            for (final (i, w) in doodleWidths.indexed)
              Semantics(
                button: true,
                selected: controller.width == w,
                label: const ['Thin pen', 'Medium pen', 'Thick pen'][i],
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    controller.setWidth(w);
                  },
                  child: AnimatedContainer(
                    duration: AppMotion.press,
                    width: 44,
                    height: 44,
                    margin: const EdgeInsets.only(right: AppSpacing.xs),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: controller.width == w
                          ? theme.colorScheme.primary.withValues(alpha: 0.16)
                          : Colors.transparent,
                    ),
                    // A dot as big as the pen itself.
                    child: Container(
                      width: 6.0 + i * 7,
                      height: 6.0 + i * 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: controller.color,
                      ),
                    ),
                  ),
                ),
              ),
            const Spacer(),
            IconButton(
              tooltip: 'Undo',
              onPressed: controller.isEmpty ? null : controller.undo,
              icon: const Icon(Icons.undo_rounded),
            ),
            IconButton(
              tooltip: 'Clear',
              onPressed: controller.isEmpty ? null : controller.clear,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
          ],
        ),
      ],
    );
  }
}
