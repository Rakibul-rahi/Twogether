import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// One pen stroke. Points and width are stored as fractions of the canvas side, so the same
/// drawing renders identically on screen and in the exported image, at any size.
class Stroke {
  Stroke({required this.color, required this.width, List<Offset>? points})
    : points = points ?? [];

  final Color color;

  /// Fraction of the canvas side.
  final double width;
  final List<Offset> points;
}

/// Pen widths as a fraction of the canvas side: thin, medium, thick.
const doodleWidths = [0.007, 0.015, 0.03];

/// Soft ink colours: ink, rose, orange, green, blue, purple.
const doodleColors = [
  Color(0xFF2A2220),
  Color(0xFFD4476F),
  Color(0xFFEE5C3B),
  Color(0xFF3D9B89),
  Color(0xFF5A79A4),
  Color(0xFF6B66C0),
];

const doodlePaper = Color(0xFFFFFDF9);

/// The drawing state: strokes, current pen, undo and clear. Notifies as the drawing changes.
class DoodleController extends ChangeNotifier {
  final List<Stroke> strokes = [];
  Color color = doodleColors.first;
  double width = doodleWidths[1];

  bool get isEmpty => strokes.isEmpty;

  void setColor(Color c) {
    color = c;
    notifyListeners();
  }

  void setWidth(double w) {
    width = w;
    notifyListeners();
  }

  /// [at] is a fraction of the canvas (0..1 on both axes); anything outside is clamped onto it.
  void start(Offset at) {
    strokes.add(Stroke(color: color, width: width, points: [_clamp(at)]));
    notifyListeners();
  }

  void extend(Offset at) {
    if (strokes.isEmpty) return;
    strokes.last.points.add(_clamp(at));
    notifyListeners();
  }

  void undo() {
    if (strokes.isEmpty) return;
    strokes.removeLast();
    notifyListeners();
  }

  void clear() {
    if (strokes.isEmpty) return;
    strokes.clear();
    notifyListeners();
  }

  static Offset _clamp(Offset o) =>
      Offset(o.dx.clamp(0.0, 1.0), o.dy.clamp(0.0, 1.0));

  /// Renders the drawing on paper as a square PNG [side] pixels wide.
  Future<Uint8List> toPng({int side = 900}) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Size.square(side.toDouble());
    canvas.drawRect(Offset.zero & size, Paint()..color = doodlePaper);
    paintStrokes(canvas, size, strokes);
    final image = await recorder.endRecording().toImage(side, side);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  }
}

/// Draws [strokes] smoothly (quadratic curves through midpoints); a single tap becomes a dot.
void paintStrokes(Canvas canvas, Size size, List<Stroke> strokes) {
  for (final s in strokes) {
    final w = s.width * size.width;
    final paint = Paint()
      ..color = s.color
      ..strokeWidth = w
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final pts = [
      for (final p in s.points) Offset(p.dx * size.width, p.dy * size.height),
    ];
    if (pts.length < 2) {
      canvas.drawCircle(pts.first, w / 2, paint..style = PaintingStyle.fill);
      continue;
    }
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length - 1; i++) {
      final mid = Offset(
        (pts[i].dx + pts[i + 1].dx) / 2,
        (pts[i].dy + pts[i + 1].dy) / 2,
      );
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    canvas.drawPath(path, paint);
  }
}
