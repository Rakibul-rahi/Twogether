import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/theme/contrast.dart';
import 'package:couple/features/chat/presentation/widgets/chat_bubble.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final moods = <MoodTheme>[
    MoodTheme.neutral,
    for (final m in Mood.values) MoodTheme.forMood(m),
  ];

  for (final brightness in Brightness.values) {
    test(
      'chat text is readable in ${brightness.name} mode, for every mood',
      () {
        for (final mood in moods) {
          final theme = AppTheme.build(brightness, mood);
          final reason = '${mood.label} ${brightness.name}';
          // My bubbles: text (and the quieter time line) on the mood gradient, both ends of it.
          final mine = myBubbleStyle(mood, brightness);
          for (final stop in mine.gradient.colors) {
            expect(
              contrastRatio(mine.text, stop),
              greaterThanOrEqualTo(4.5),
              reason: 'my bubble $reason',
            );
            expect(
              contrastRatio(
                Color.alphaBlend(mine.text.withValues(alpha: 0.9), stop),
                stop,
              ),
              greaterThanOrEqualTo(4.5),
              reason: 'my bubble time $reason',
            );
          }
          // Their bubbles: text on the card surface.
          final surface = brightness == Brightness.dark
              ? theme.colorScheme.surfaceContainerHigh
              : theme.colorScheme.surfaceContainerLowest;
          expect(
            contrastRatio(theme.colorScheme.onSurface, surface),
            greaterThanOrEqualTo(4.5),
            reason: 'their bubble $reason',
          );
          expect(
            contrastRatio(theme.colorScheme.onSurfaceVariant, surface),
            greaterThanOrEqualTo(4.5),
            reason: 'their time $reason',
          );
        }
      },
    );
  }
}
