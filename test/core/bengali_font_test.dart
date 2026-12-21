// Bangla has no glyphs in Fraunces or Inter: the bundled Noto Bengali faces must take over, serif for the
// headings and sans for the rest.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/app_typography.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../contrast_helper.dart';

const _out = String.fromEnvironment('OUT');
const _bangla = 'ভালোবাসা, তোমার জন্য';

void main() {
  setUpAll(() => loadFonts(icons: false));

  test('every text style falls back to the bundled Bengali faces', () {
    final t = AppTheme.build(Brightness.light).textTheme;
    expect(t.headlineSmall!.fontFamilyFallback, AppTypography.displayFallback);
    expect(t.displayMedium!.fontFamilyFallback, AppTypography.displayFallback);
    expect(t.bodyLarge!.fontFamilyFallback, AppTypography.bodyFallback);
    expect(t.labelLarge!.fontFamilyFallback, AppTypography.bodyFallback);
  });

  testWidgets('Bangla is drawn with them', (tester) async {
    final key = GlobalKey();
    final theme = AppTheme.build(Brightness.light);
    double width(TextStyle s) {
      final p = TextPainter(
        text: TextSpan(text: _bangla, style: s),
        textDirection: TextDirection.ltr,
      )..layout();
      return p.width;
    }

    for (final style in [
      theme.textTheme.headlineSmall!,
      theme.textTheme.bodyLarge!,
    ]) {
      // Without the fallback, the test font draws every character as the same box.
      expect(
        width(style),
        isNot(
          closeTo(width(style.copyWith(fontFamilyFallback: const [])), 0.5),
        ),
        reason: style.fontFamily,
      );
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Builder(
                builder: (context) {
                  final t = Theme.of(context).textTheme;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Feel closer · $_bangla', style: t.headlineSmall),
                      Text('Message Sara · $_bangla', style: t.bodyLarge),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    if (_out.isEmpty) return;
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$_out/bengali.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
