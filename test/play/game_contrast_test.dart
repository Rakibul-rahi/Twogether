// Every game screen, in light and dark mode and under every mood: is the text readable on what is behind it?
// To look at them: flutter test test/play/game_contrast_test.dart --dart-define=OUT=<dir>
import 'dart:io';
import 'dart:ui' as ui;

import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../contrast_helper.dart';
import '../scenes/game_scenes.dart';

const _out = String.fromEnvironment('OUT');

void main() {
  setUpAll(() => loadFonts(icons: _out.isNotEmpty));

  for (final brightness in Brightness.values) {
    for (final MapEntry(key: name, value: scene) in gameScenes.entries) {
      testWidgets('$name is readable in ${brightness.name} mode', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(780, 1688);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final problems = <String>[];
        for (final mood in <Mood?>[null, ...Mood.values]) {
          final look = MoodTheme.forMood(mood);
          final key = await pumpGameScene(
            tester,
            scene,
            brightness: brightness,
            mood: mood,
          );
          Future<void> settle() async {
            for (var i = 0; i < 12; i++) {
              await tester.pump(const Duration(milliseconds: 350));
            }
          }

          await settle();
          if (scene.act != null) {
            await scene.act!(tester);
            await settle();
          }
          await tester.runAsync(() async {
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final px = (await image.toByteData())!;
            for (final p in hardToRead(tester, px, image.width, image.height)) {
              problems.add('${look.label}: $p');
            }
            image.dispose();
            if (_out.isNotEmpty && (mood == null || mood == Mood.calm)) {
              final big = await boundary.toImage(pixelRatio: 1.2);
              final png = await big.toByteData(format: ui.ImageByteFormat.png);
              File('$_out/${name}_${brightness.name}_${look.label}.png')
                  .writeAsBytesSync(png!.buffer.asUint8List());
              big.dispose();
            }
          });
        }
        await tester.pumpWidget(const SizedBox());
        expect(problems, isEmpty, reason: problems.join('\n'));
      });
    }
  }
}
