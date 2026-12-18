import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../doodle/domain/doodle_canvas.dart';

/// The drawing area of Draw & Guess: paper plus strokes. With a [controller] and the callbacks it takes
/// the drawer's finger; without them it only shows [strokes] (the guesser's view, and every round once over).
class DrawBoard extends StatelessWidget {
  const DrawBoard({
    super.key,
    required this.strokes,
    this.controller,
    this.onStrokeEnd,
    this.onTouch,
  });

  final List<Stroke> strokes;

  /// Set for the drawer while the round runs.
  final DoodleController? controller;
  final VoidCallback? onStrokeEnd;
  final ValueChanged<bool>? onTouch;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ctl = controller;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.hero),
        boxShadow: AppShadows.soft(brightness),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.hero),
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, box) {
              Offset frac(Offset p) =>
                  Offset(p.dx / box.maxWidth, p.dy / box.maxHeight);
              final paint = CustomPaint(
                painter: _BoardPainter(
                  strokes,
                  strokes.length,
                  strokes.fold(0, (n, s) => n + s.points.length),
                ),
                size: Size.infinite,
              );
              if (ctl == null) {
                return Semantics(label: 'The drawing', child: paint);
              }
              // Raw pointer events, as in Doodles: a stroke starts the instant the finger lands (a tap
              // leaves a dot) and the page never scrolls under it.
              return Semantics(
                label: 'Drawing area',
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) {
                    onTouch?.call(true);
                    ctl.start(frac(e.localPosition));
                  },
                  onPointerMove: (e) => ctl.extend(frac(e.localPosition)),
                  onPointerUp: (_) {
                    onTouch?.call(false);
                    onStrokeEnd?.call();
                  },
                  onPointerCancel: (_) {
                    onTouch?.call(false);
                    onStrokeEnd?.call();
                  },
                  child: paint,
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

/// The drawer's pen: colour, width, undo and clear.
class DrawTools extends StatelessWidget {
  const DrawTools({
    super.key,
    required this.controller,
    required this.onUndo,
    required this.onClear,
  });

  final DoodleController controller;
  final VoidCallback onUndo;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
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
                  child: Container(
                    width: 34,
                    height: 34,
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
        const SizedBox(height: AppSpacing.xxs),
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
                  child: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: controller.width == w
                          ? theme.colorScheme.primary.withValues(alpha: 0.16)
                          : Colors.transparent,
                    ),
                    child: Container(
                      width: 5.0 + i * 5,
                      height: 5.0 + i * 5,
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
              onPressed: controller.isEmpty ? null : onUndo,
              icon: const Icon(Icons.undo_rounded),
            ),
            IconButton(
              tooltip: 'Clear',
              onPressed: controller.isEmpty ? null : onClear,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
          ],
        ),
      ],
    );
  }
}
