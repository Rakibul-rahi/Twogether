// Every screen outside the games, in light and dark mode and under every mood: is the text readable on what is
// behind it? (The games: test/play/game_contrast_test.dart.)
// To look at them: flutter test test/presentation/app_contrast_test.dart --dart-define=OUT=<dir>
import 'dart:io';
import 'dart:ui' as ui;

import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/widgets/access_gate.dart';
import 'package:couple/core/widgets/network_photo.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../contrast_helper.dart';
import '../scenes/app_scenes.dart';

const _out = String.fromEnvironment('OUT');

void main() {
  setUpAll(() => loadFonts(icons: _out.isNotEmpty));

  for (final brightness in Brightness.values) {
    for (final MapEntry(key: name, value: scene) in appScenes.entries) {
      testWidgets('$name is readable in ${brightness.name} mode', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({});
        NetworkPhoto.testMode = true;
        addTearDown(() => NetworkPhoto.testMode = false);
        tester.view.physicalSize = const Size(780, 1688);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final problems = <String>{};
        final paired = scene.access == Access.paired;
        // Without a partner there is no partner's mood, so the app has the neutral look.
        for (final mood in <Mood?>[null, if (paired) ...Mood.values]) {
          final look = MoodTheme.forMood(mood);
          final key = await pumpAppScene(
            tester,
            scene,
            brightness: brightness,
            mood: mood,
          );
          Future<void> settle(int ms) async {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 5)),
            );
            for (var i = 0; i < ms ~/ 350; i++) {
              await tester.pump(const Duration(milliseconds: 350));
            }
          }

          Future<void> measure(String part) => tester.runAsync(() async {
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final px = (await image.toByteData())!;
            for (final p in hardToRead(tester, px, image.width, image.height)) {
              problems.add('${look.label}$part: $p');
            }
            image.dispose();
            if (_out.isNotEmpty && (mood == null || mood == Mood.calm)) {
              final big = await boundary.toImage(pixelRatio: 1.2);
              final png = await big.toByteData(format: ui.ImageByteFormat.png);
              File('$_out/$name${part}_${brightness.name}_${look.label}.png')
                  .writeAsBytesSync(png!.buffer.asUint8List());
              big.dispose();
            }
          });

          await settle(4200);
          if (scene.act != null) {
            await scene.act!(tester);
            await settle(1400); // banners are still up
          }
          expect(
            find.text('Try again'),
            findsNothing,
            reason: 'this scene should load',
          );
          expect(
            find.byType(CircularProgressIndicator),
            findsNothing,
            reason: 'this scene should load',
          );
          await measure('');
          // The rest of a long page.
          final lists = find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          );
          for (var page = 2; page <= 4 && lists.evaluate().isNotEmpty; page++) {
            final at = tester.state<ScrollableState>(lists.first).position;
            if (at.pixels >= at.maxScrollExtent - 1) break;
            at.jumpTo((at.pixels + 600).clamp(0, at.maxScrollExtent));
            await settle(2100);
            await measure('_$page');
          }
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(minutes: 1));
        expect(problems, isEmpty, reason: problems.join('\n'));
      });
    }
  }
}
