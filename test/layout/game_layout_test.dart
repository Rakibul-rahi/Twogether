// Every state of the games on every kind of phone and tablet; see app_layout_test.dart.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../contrast_helper.dart';
import '../layout_helper.dart';
import '../scenes/game_scenes.dart';
import 'shots.dart';

void main() {
  setUpAll(() => loadFonts(icons: true));
  for (final MapEntry(key: name, value: scene) in gameScenes.entries) {
    if (!name.contains(only)) continue;
    testWidgets('$name fits every screen', (tester) async {
      final problems = <String>[];
      for (final d in devices) {
        d.apply(tester);
        Future<void> settle() async {
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 350));
          }
        }

        var skipped = false;
        final found = <String>[];
        found.addAll(
          await collectOverflows(() async {
            final key = await pumpGameScene(
              tester,
              scene,
              // this one taps the name
              partner: name == 'question_selected' ? 'Sara' : 'Maximiliana',
            );
            await settle();
            if (scene.act != null) {
              await scene.act!(tester);
              await settle();
            }
            if (skipped = !applies(d)) return;
            found.addAll(
              await badLayoutAllTheWayDown(
                tester,
                settle,
                shot: (p) => shoot(tester, key, 'game_${name}_${d.name}_$p'),
              ),
            );
          }),
        );
        if (!skipped) {
          problems.addAll(found.toSet().map((p) => '${d.name}: $p'));
        }
      }
      await tester.pumpWidget(const SizedBox());
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}
