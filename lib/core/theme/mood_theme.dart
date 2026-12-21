import 'package:material_ui/material_ui.dart';

import '../../features/mood/domain/mood.dart';
import 'contrast.dart';
import 'mood_palette.dart';

/// One mood's look: its icon, its name, and its two [MoodPalette]s (light and dark). It is a theme extension so
/// it animates with the theme (MaterialApp lerps extensions during `themeAnimationDuration`) and any widget can
/// read it with `MoodTheme.of(context)`.
///
/// Use `MoodTheme.forMood(x)` to show a *particular* person's mood (a chip, an avatar ring) and
/// `MoodTheme.of(context)` / `MoodPalette.of(context)` for the colour of the app around it.
@immutable
class MoodTheme extends ThemeExtension<MoodTheme> {
  const MoodTheme._({
    required this.mood,
    required this.light,
    required this.dark,
    required this.icon,
    required this.label,
    this.game = false,
  });

  /// Null while no mood is active.
  final Mood? mood;
  final MoodPalette light;
  final MoodPalette dark;
  final IconData icon;
  final String label;

  /// The games' fixed look ([MoodPalette.game]), not a mood.
  final bool game;

  static final neutral = forMood(null);

  static final games = MoodTheme._(
    mood: null,
    light: MoodPalette.game(Brightness.light),
    dark: MoodPalette.game(Brightness.dark),
    icon: Icons.sports_esports_rounded,
    label: 'Games',
    game: true,
  );

  static final _cache = <Mood?, MoodTheme>{};

  static MoodTheme forMood(Mood? mood) => _cache.putIfAbsent(
    mood,
    () => MoodTheme._(
      mood: mood,
      light: MoodPalette.forMood(mood, Brightness.light),
      dark: MoodPalette.forMood(mood, Brightness.dark),
      icon: _icon(mood),
      label: mood?.label ?? 'Together',
    ),
  );

  static IconData _icon(Mood? mood) => switch (mood) {
    null => Icons.favorite_border,
    Mood.happy => Icons.wb_sunny_rounded,
    Mood.loved => Icons.favorite_rounded,
    Mood.calm => Icons.spa_rounded,
    Mood.tired => Icons.bedtime_rounded,
    Mood.sad => Icons.water_drop_rounded,
    Mood.excited => Icons.auto_awesome_rounded,
    Mood.missing => Icons.hourglass_empty_rounded,
    Mood.angry => Icons.local_fire_department_rounded,
  };

  /// The mood of the current theme (neutral if none is installed, e.g. in a bare test).
  static MoodTheme of(BuildContext context) =>
      Theme.of(context).extension<MoodTheme>() ?? neutral;

  MoodPalette palette(Brightness b) => b == Brightness.dark ? dark : light;

  /// The accent for fills. For text and icons use [ink].
  Color accentFor(Brightness b) => palette(b).accent;

  /// Text/icon colour that reads best on [accentFor].
  Color onAccent(Brightness b) => palette(b).onAccent;

  /// The accent as a text or icon colour, readable on the mood background and on cards.
  Color ink(Brightness b) => palette(b).ink;

  /// Secondary text (captions, hints), readable on the mood background and on cards.
  Color quiet(Brightness b) => palette(b).quiet;

  /// Red text for errors and for actions that remove something.
  Color danger(Brightness b) => palette(b).danger;

  /// Tints a PremiumCard that belongs to this mood.
  Color wash(Brightness b) => palette(b).wash;

  LinearGradient backgroundGradient(Brightness b) =>
      palette(b).backgroundGradient;

  LinearGradient accentGradient(Brightness b) => palette(b).accentGradient;

  /// The soft halo behind the partner's avatar and the hero card.
  Color glow(Brightness b) =>
      accentFor(b).withValues(alpha: b == Brightness.dark ? 0.45 : 0.35);

  /// A mood-coloured fill for ordinary-size text (chat bubbles, banners): [accentGradient] nudged darker or lighter
  /// until [onAccent] reads on it at 4.5:1. The plain accent gradient is tuned for bold button labels.
  ({LinearGradient gradient, Color text}) textFill(Brightness b) {
    final text = onAccent(b);
    final toward = text.computeLuminance() > 0.5 ? Colors.black : Colors.white;
    Color readable(Color c) {
      var out = c;
      for (
        var i = 0;
        i < 40 &&
            contrastRatio(
                  Color.alphaBlend(text.withValues(alpha: 0.9), out),
                  out,
                ) <
                4.5;
        i++
      ) {
        out = Color.lerp(out, toward, 0.05)!;
      }
      return out;
    }

    final base = accentGradient(b);
    return (
      gradient: LinearGradient(
        begin: base.begin,
        end: base.end,
        colors: [for (final c in base.colors) readable(c)],
      ),
      text: text,
    );
  }

  @override
  MoodTheme copyWith() => this;

  @override
  MoodTheme lerp(ThemeExtension<MoodTheme>? other, double t) {
    if (other is! MoodTheme || identical(this, other)) return this;
    final near = t < 0.5 ? this : other;
    return MoodTheme._(
      mood: near.mood,
      light: light.lerp(other.light, t),
      dark: dark.lerp(other.dark, t),
      icon: near.icon,
      label: near.label,
      game: near.game,
    );
  }
}
