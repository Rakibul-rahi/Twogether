import 'dart:io';
import 'dart:math';

import 'package:couple/core/theme/contrast.dart';
import 'package:couple/core/widgets/gradient_button.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The app's fonts. [icons]: also the icon font, for looking at the renders.
Future<void> loadFonts({required bool icons}) async {
  for (final (family, asset) in [
    ('Fraunces', 'assets/fonts/Fraunces.ttf'),
    ('Inter', 'assets/fonts/Inter.ttf'),
    ('Noto Serif Bengali', 'assets/fonts/NotoSerifBengali.ttf'),
    ('Noto Sans Bengali', 'assets/fonts/NotoSansBengali.ttf'),
  ]) {
    await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
  }
  const path =
      'E:/Softwares/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf';
  if (icons && File(path).existsSync()) {
    final bytes = ByteData.sublistView(File(path).readAsBytesSync());
    await (FontLoader('MaterialIcons')..addFont(Future.value(bytes))).load();
  }
}

/// Whether [area], on [box], is outside a scroll view it sits in (so not drawn), or cut by its edge (a
/// half-hidden label has the bar behind it in the ring that is measured; every label shows whole on some page).
bool _scrolledAway(RenderObject box, Rect area) {
  for (RenderObject? r = box.parent; r != null; r = r.parent) {
    if (r is RenderAbstractViewport && r is RenderBox) {
      final view = r as RenderBox;
      final visible = view.localToGlobal(Offset.zero) & view.size;
      if (!visible.contains(area.center)) return true;
      final cut =
          !visible.contains(area.topLeft) ||
          !visible.contains(area.bottomRight);
      if (cut && area.height < visible.height) return true;
    }
  }
  return false;
}

/// Text (and icons) that is hard to read: the colour it is painted in against what is really behind it.
List<String> hardToRead(WidgetTester tester, ByteData px, int w, int h) {
  final bad = <String>[];
  // App bars a page scrolls under: a label sliding beneath one has the bar in its ring, like a label cut by the
  // edge of its scroll view (see [_scrolledAway]); it shows whole on another page.
  final bars = [
    for (final b in find.byType(AppBar).evaluate())
      if (b.renderObject case final RenderBox r when r.attached && r.hasSize)
        r.localToGlobal(Offset.zero) & r.size,
  ];
  for (final e in find.byType(RichText).evaluate()) {
    final box = e.renderObject;
    if (box is! RenderParagraph || !box.attached || !box.hasSize) continue;
    final text = box.text.toPlainText().trim();
    final style = box.text.style;
    final color = style?.color;
    if (text.isEmpty || color == null) continue;
    // Disabled controls are meant to be faint.
    var disabled = false, onButton = false, inBar = false;
    e.visitAncestorElements((a) {
      final v = a.widget;
      if (v is AppBar) inBar = true;
      if (v is GradientButton || v is FilledButton) onButton = true;
      if (v is AnimatedOpacity && v.opacity < 1) disabled = true;
      if (v is IconButton && v.onPressed == null) disabled = true;
      if (v is Offstage && v.offstage) disabled = true;
      return !disabled;
    });
    // Nor is what lies under an open sheet.
    if (disabled || ModalRoute.of(e)?.isCurrent == false) continue;
    // What is behind it: the average of a thin ring just outside the text (a gradient has no single colour).
    final inner = box.localToGlobal(Offset.zero) & box.size;
    if (_scrolledAway(box, inner)) continue;
    if (!inBar && bars.any((bar) => bar.overlaps(inner.inflate(2)))) continue;
    final ring = inner.inflate(2);
    var n = 0, red = 0, green = 0, blue = 0;
    for (
      var y = max(0, ring.top.floor());
      y < min(h, ring.bottom.ceil());
      y++
    ) {
      for (
        var x = max(0, ring.left.floor());
        x < min(w, ring.right.ceil());
        x++
      ) {
        if (inner.contains(Offset(x + 0.5, y + 0.5))) continue;
        final at = (y * w + x) * 4;
        red += px.getUint8(at);
        green += px.getUint8(at + 1);
        blue += px.getUint8(at + 2);
        n++;
      }
    }
    if (n == 0) continue;
    final back = Color.fromARGB(255, red ~/ n, green ~/ n, blue ~/ n);
    final icon = style?.fontFamily?.contains('MaterialIcons') ?? false;
    final size = style?.fontSize ?? 14;
    final bold = (style?.fontWeight ?? FontWeight.w400).value >= 600;
    // The bold label of the main button: 3, as for every accent button (quiz_theme_test).
    final need = icon || onButton || size >= 20 || (bold && size >= 18.6)
        ? 3.0
        : 4.5;
    final got = contrastRatio(Color.alphaBlend(color, back), back);
    if (got < need) {
      final name = icon
          ? 'icon ${text.runes.first.toRadixString(16)}'
          : '"${text.length > 40 ? text.substring(0, 40) : text}"';
      bad.add('$name ${got.toStringAsFixed(1)} < $need');
    }
  }
  return bad;
}
