import 'package:material_ui/material_ui.dart';

import '../../features/mood/domain/mood.dart';
import 'app_colors.dart';
import 'contrast.dart';

/// Everything a mood changes in the UI, as a theme extension so it animates with the theme
/// (MaterialApp lerps extensions during `themeAnimationDuration`) and any widget can read it with
/// `MoodTheme.of(context)`.
@immutable
class MoodTheme extends ThemeExtension<MoodTheme> {
  const MoodTheme({
    required this.mood,
    required this.start,
    required this.end,
    required this.accent,
    required this.icon,
    required this.label,
  });

  /// Null while no mood is active.
  final Mood? mood;
  final Color start;
  final Color end;
  final Color accent;
  final IconData icon;
  final String label;

  static const neutral = MoodTheme(
    mood: null,
    start: Color(0xFFFBF7F4),
    end: Color(0xFFF3E9E6),
    accent: AppColors.neutralAccent,
    icon: Icons.favorite_border,
    label: 'Together',
  );

  static MoodTheme forMood(Mood? mood) => switch (mood) {
        null => neutral,
        Mood.happy => _make(mood, MoodColors.happy, Icons.wb_sunny_rounded),
        Mood.loved => _make(mood, MoodColors.loved, Icons.favorite_rounded),
        Mood.calm => _make(mood, MoodColors.calm, Icons.spa_rounded),
        Mood.tired => _make(mood, MoodColors.tired, Icons.bedtime_rounded),
        Mood.sad => _make(mood, MoodColors.sad, Icons.water_drop_rounded),
        Mood.excited => _make(mood, MoodColors.excited, Icons.auto_awesome_rounded),
        Mood.missing => _make(mood, MoodColors.missing, Icons.hourglass_empty_rounded),
        Mood.angry => _make(mood, MoodColors.angry, Icons.local_fire_department_rounded),
      };

  static MoodTheme _make(Mood mood, MoodColors c, IconData icon) =>
      MoodTheme(mood: mood, start: c.start, end: c.end, accent: c.accent, icon: icon, label: mood.label);

  /// The mood of the current theme (neutral if none is installed, e.g. in a bare test).
  static MoodTheme of(BuildContext context) => Theme.of(context).extension<MoodTheme>() ?? neutral;

  /// Accent tuned for the brightness: lifted on charcoal so it keeps its contrast.
  Color accentFor(Brightness b) => b == Brightness.dark ? Color.lerp(accent, Colors.white, 0.28)! : accent;

  /// Text/icon colour that reads best on [accentFor]: whichever of white / dark has the higher contrast.
  Color onAccent(Brightness b) {
    final l = accentFor(b).computeLuminance();
    final whiteContrast = 1.05 / (l + 0.05);
    final darkContrast = (l + 0.05) / (AppColors.lightText.computeLuminance() + 0.05);
    return darkContrast > whiteContrast ? AppColors.lightText : Colors.white;
  }

  /// Painted over [backgroundGradient] and its glow on every screen: it calms them enough for text to sit on them.
  Color veil(Brightness b) =>
      b == Brightness.dark ? AppColors.darkBackground.withValues(alpha: 0.6) : AppColors.lightBackground.withValues(alpha: 0.45);

  /// The accent as a text or icon colour, readable on the mood background and on cards. [accentFor] is for fills.
  Color ink(Brightness b) => _fit(b, accentFor(b));

  /// Secondary text (captions, hints), readable on the mood background and on cards.
  Color quiet(Brightness b) => _fit(b, b == Brightness.dark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary);

  /// Red text for errors and for actions that remove something.
  Color danger(Brightness b) => _fit(b, AppColors.error);

  Color _fit(Brightness b, Color color) =>
      readableOn(_behindText(b), color, toward: b == Brightness.dark ? AppColors.darkText : AppColors.lightText);

  /// Everything text sits on: the veiled gradient, the glow in its corner, cards, and the tinted badges on them.
  List<Color> _behindText(Brightness b) {
    final dark = b == Brightness.dark;
    final card = dark ? AppColors.darkSurfaceRaised : AppColors.lightSurface;
    final gradient = backgroundGradient(b).colors;
    final accent = accentFor(b);
    final secondary = dark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    return [
      for (final c in gradient) Color.alphaBlend(veil(b), c),
      if (mood != null)
        for (final c in gradient.take(2))
          Color.alphaBlend(veil(b), Color.alphaBlend(accent.withValues(alpha: 0.42), c)),
      card,
      Color.alphaBlend(secondary.withValues(alpha: 0.10), card),
      Color.alphaBlend(accent.withValues(alpha: 0.16), card),
      Color.alphaBlend(start.withValues(alpha: dark ? 0.16 : 0.34), card), // a PremiumCard washed with the mood
    ];
  }

  /// A mood-coloured fill for ordinary-size text (chat bubbles, banners): [accentGradient] nudged darker or lighter
  /// until [onAccent] reads on it at 4.5:1. The plain accent gradient is tuned for bold button labels.
  ({LinearGradient gradient, Color text}) textFill(Brightness b) {
    final text = onAccent(b);
    final toward = text.computeLuminance() > 0.5 ? Colors.black : Colors.white;
    Color readable(Color c) {
      var out = c;
      for (var i = 0; i < 40 && contrastRatio(Color.alphaBlend(text.withValues(alpha: 0.9), out), out) < 4.5; i++) {
        out = Color.lerp(out, toward, 0.05)!;
      }
      return out;
    }

    final base = accentGradient(b);
    return (
      gradient: LinearGradient(begin: base.begin, end: base.end, colors: [for (final c in base.colors) readable(c)]),
      text: text,
    );
  }

  /// The screen background. Light: the soft gradient itself. Dark: the gradient glowing faintly
  /// out of warm charcoal, like candlelight on a wall.
  LinearGradient backgroundGradient(Brightness b) {
    final dark = b == Brightness.dark;
    final base = dark ? AppColors.darkBackground : AppColors.lightBackground;
    final amount = mood == null ? 0.0 : (dark ? 0.26 : 1.0);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: dark
          ? [Color.lerp(base, start, amount)!, Color.lerp(base, end, amount * 0.45)!, base]
          : [_readable(start), _readable(Color.lerp(start, end, 0.6)!), _readable(end)],
      stops: dark ? const [0, 0.55, 1] : const [0, 0.5, 1],
    );
  }

  /// Dark text sits directly on the light-mode gradient, so a deep colour (Angry's maroon) is
  /// softened toward ivory until it reads. Accents, glow and buttons keep the full colour.
  static Color _readable(Color c) =>
      c.computeLuminance() < 0.35 ? Color.lerp(c, AppColors.lightBackground, 0.62)! : c;

  /// The soft halo behind the partner's avatar and the hero card.
  Color glow(Brightness b) => accentFor(b).withValues(alpha: b == Brightness.dark ? 0.45 : 0.35);

  /// Gradient for the primary button / hero fills.
  LinearGradient accentGradient(Brightness b) {
    final a = accentFor(b);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color.lerp(a, Colors.white, 0.12)!, a],
    );
  }

  @override
  MoodTheme copyWith({Mood? mood, Color? start, Color? end, Color? accent, IconData? icon, String? label}) => MoodTheme(
        mood: mood ?? this.mood,
        start: start ?? this.start,
        end: end ?? this.end,
        accent: accent ?? this.accent,
        icon: icon ?? this.icon,
        label: label ?? this.label,
      );

  @override
  MoodTheme lerp(ThemeExtension<MoodTheme>? other, double t) {
    if (other is! MoodTheme) return this;
    return MoodTheme(
      mood: t < 0.5 ? mood : other.mood,
      start: Color.lerp(start, other.start, t)!,
      end: Color.lerp(end, other.end, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      icon: t < 0.5 ? icon : other.icon,
      label: t < 0.5 ? label : other.label,
    );
  }
}
