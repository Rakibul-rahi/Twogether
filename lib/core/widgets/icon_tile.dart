import 'package:material_ui/material_ui.dart';

/// A small icon in a softly tinted rounded square with a fine accent edge: how a card shows what it is
/// (a letter, a doodle, a game, the calendar).
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.size = 40});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Icon(icon, size: size * 0.5, color: accent),
    );
  }
}
