import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../doodle/domain/doodle_canvas.dart';

/// The drawing area of Draw & Guess: paper plus strokes. With a [controller] and the callbacks it takes
/// the drawer's finger; without them it only shows [strokes] (the guesser's view, and every round once over).
class DrawBoard extends StatefulWidget {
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
  State<DrawBoard> createState() => _DrawBoardState();
}

class _DrawBoardState extends State<DrawBoard> {
  /// The finger that is drawing. Others (a palm, a second finger) are ignored, or their points would be
  /// mixed into its stroke.
  int? _pointer;

  void _lift(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    widget.onTouch?.call(false);
    widget.onStrokeEnd?.call();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ctl = widget.controller;
    final strokes = widget.strokes;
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
                    if (_pointer != null) return;
                    _pointer = e.pointer;
                    widget.onTouch?.call(true);
                    ctl.start(frac(e.localPosition));
                  },
                  onPointerMove: (e) {
                    if (e.pointer == _pointer) {
                      ctl.extend(frac(e.localPosition));
                    }
                  },
                  onPointerUp: _lift,
                  onPointerCancel: _lift,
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
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: AppSpacing.xxs,
          runSpacing: AppSpacing.xxs,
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
                            // the dark ink would vanish on a dark background
                            : theme.colorScheme.outline,
                        width: controller.color == c ? 2.5 : 1,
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
            for (final (i, w) in doodleWidths.indexed) ...[
              if (i > 0) const SizedBox(width: AppSpacing.xs),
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
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: controller.width == w
                            ? theme.colorScheme.onSurface
                            : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                    // On paper, like the drawing: every ink shows, in light and dark mode.
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: doodlePaper,
                        border: Border.all(color: theme.colorScheme.outline),
                      ),
                      child: Center(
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
                ),
              ),
            ],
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
