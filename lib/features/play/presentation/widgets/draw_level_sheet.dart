import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/adaptive.dart';
import '../../domain/draw_level.dart';

/// Asks which level a new game of Draw & Guess is played at. Null if the sheet was dismissed.
Future<DrawLevel?> pickDrawLevel(BuildContext context) =>
    showModalBottomSheet<DrawLevel>(
      context: context,
      builder: (sheet) => SheetList(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              'Choose a level',
              style: Theme.of(sheet).textTheme.titleMedium,
            ),
          ),
          for (final level in DrawLevel.startable)
            ListTile(
              leading: Icon(_icon(level)),
              title: Text(level.title),
              subtitle: Text(
                '${level.blurb} · ${level.roundLength.inSeconds} s to draw',
              ),
              onTap: () => Navigator.pop(sheet, level),
            ),
        ],
      ),
    );

IconData _icon(DrawLevel level) => switch (level) {
  DrawLevel.easy => Icons.sentiment_satisfied_rounded,
  DrawLevel.medium => Icons.pets_rounded,
  DrawLevel.hard => Icons.psychology_rounded,
  DrawLevel.classic => Icons.brush_rounded,
};
