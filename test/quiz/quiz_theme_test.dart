import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/quiz/domain/quiz_scoring.dart';
import 'package:couple/core/theme/quiz_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final moods = <MoodTheme>[
    MoodTheme.neutral,
    for (final m in Mood.values) MoodTheme.forMood(m),
  ];

  for (final brightness in Brightness.values) {
    group('QuizTheme (${brightness.name})', () {
      test('has a style for every result band and readable text on every option state, for every mood', () {
        for (final mood in moods) {
          final theme = AppTheme.build(brightness, mood);
          final q = QuizTheme.from(theme, mood);
          final text = theme.colorScheme.onSurface;
          final reason = '${mood.label} ${brightness.name}';
          for (final band in QuizBand.values) {
            expect(q.bands.containsKey(band), isTrue, reason: '$reason $band');
          }
          expect(
            QuizTheme.contrast(text, q.optionFill),
            greaterThanOrEqualTo(4.5),
            reason: '$reason option',
          );
          expect(
            QuizTheme.contrast(text, q.optionSelectedFill),
            greaterThanOrEqualTo(4.5),
            reason: '$reason selected option',
          );
          expect(
            QuizTheme.contrast(text, q.pairFill),
            greaterThanOrEqualTo(4.5),
            reason: '$reason answer row',
          );
          expect(
            QuizTheme.contrast(q.onAccent, q.accent),
            greaterThanOrEqualTo(3),
            reason: '$reason accent button',
          );
          // The picked option must be distinguishable from one at rest without relying on colour alone: border + fill + glow.
          expect(q.optionSelectedBorder, isNot(q.optionBorder), reason: reason);
          expect(q.optionSelectedFill, isNot(q.optionFill), reason: reason);
          expect(q.optionGlow, isNotEmpty);
        }
      });

      test('the band accents stay visible against the card', () {
        for (final mood in moods) {
          final theme = AppTheme.build(brightness, mood);
          final q = QuizTheme.from(theme, mood);
          for (final band in QuizBand.values) {
            expect(
              QuizTheme.contrast(
                q.band(band).accent,
                theme.colorScheme.surfaceContainerLow,
              ),
              greaterThanOrEqualTo(2),
              reason: '${mood.label} $band',
            );
          }
        }
      });
    });
  }

  test('follows the mood: a different mood gives a different accent', () {
    final loved = QuizTheme.from(
      AppTheme.light(MoodTheme.forMood(Mood.loved)),
      MoodTheme.forMood(Mood.loved),
    );
    final calm = QuizTheme.from(
      AppTheme.light(MoodTheme.forMood(Mood.calm)),
      MoodTheme.forMood(Mood.calm),
    );
    expect(loved.accent, isNot(calm.accent));
  });

  testWidgets(
    'QuizTheme.of reads the mood and brightness of the surrounding theme',
    (tester) async {
      late QuizTheme seen;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(MoodTheme.forMood(Mood.loved)),
          home: Builder(
            builder: (context) {
              seen = QuizTheme.of(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(seen.brightness, Brightness.dark);
      expect(
        seen.accent,
        MoodTheme.forMood(Mood.loved).accentFor(Brightness.dark),
      );
    },
  );
}
