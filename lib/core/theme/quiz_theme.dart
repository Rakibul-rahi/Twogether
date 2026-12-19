import 'package:material_ui/material_ui.dart';

import '../../features/mood/domain/mood.dart';
import '../../features/quiz/domain/quiz_scoring.dart';
import 'contrast.dart';
import 'app_theme.dart';
import 'mood_palette.dart';
import 'mood_theme.dart';

/// How a result band looks: its accent and the icon on the result card.
@immutable
class QuizBandStyle {
  const QuizBandStyle({required this.accent, required this.icon});

  final Color accent;
  final IconData icon;
}

/// Design tokens for the quiz screens, derived from the app theme and the current mood, so quizzes follow
/// the mood gradient and light/dark automatically. Widgets read sizes, colours and timings only from here
/// (`QuizTheme.of(context)`); there are no raw colours or magic numbers in the quiz widgets.
@immutable
class QuizTheme {
  const QuizTheme._({
    required this.brightness,
    required this.accent,
    required this.onAccent,
    required this.optionFill,
    required this.optionSelectedFill,
    required this.optionBorder,
    required this.optionSelectedBorder,
    required this.optionGlow,
    required this.progressTrack,
    required this.progressGradient,
    required this.ringTrack,
    required this.matchColor,
    required this.differColor,
    required this.pairFill,
    required this.resultGradient,
    required this.bands,
  });

  final Brightness brightness;

  /// The mood accent as the app theme has it: readable as text and icons.
  final Color accent;
  final Color onAccent;

  /// An answer option at rest, and when picked.
  final Color optionFill;
  final Color optionSelectedFill;
  final Color optionBorder;
  final Color optionSelectedBorder;

  /// The soft halo around the picked option.
  final List<BoxShadow> optionGlow;

  final Color progressTrack;
  final LinearGradient progressGradient;

  /// Empty part of the compatibility ring.
  final Color ringTrack;

  /// "You both said the same" / "you said different things". Quiet colours: a difference is never an error.
  final Color matchColor;
  final Color differColor;

  /// Background of one "you said / they said" row.
  final Color pairFill;

  /// Fill of the result card.
  final LinearGradient resultGradient;
  final Map<QuizBand, QuizBandStyle> bands;

  // ── Sizes ────────────────────────────────────────────────────────────────
  static const optionRadius = AppRadius.card;
  static const optionMinHeight = 60.0;
  static const optionBorderWidth = 1.5;
  static const optionSelectedBorderWidth = 2.0;
  static const progressHeight = 6.0;
  static const ringSize = 176.0;
  static const ringStroke = 12.0;

  // ── Motion ───────────────────────────────────────────────────────────────
  /// A picked option swells slightly; a pressed one dips.
  static const selectedScale = 1.02;
  static const pressedScale = 0.98;
  static const selectDuration = AppMotion.press;
  static const pageDuration = AppMotion.calm;
  static const curve = AppMotion.curve;

  /// The result card's entrance, then the score ring filling, then each answer row in turn.
  static const revealCardDuration = Duration(milliseconds: 700);
  static const revealRingDuration = Duration(milliseconds: 1400);
  static const revealRowStagger = Duration(milliseconds: 90);

  QuizBandStyle band(QuizBand band) => bands[band]!;

  /// Reads the quiz tokens for [context] (follows the active mood and brightness).
  factory QuizTheme.of(BuildContext context) =>
      QuizTheme.from(Theme.of(context), MoodTheme.of(context));

  /// Builds the tokens from a [theme] and [mood]. Public so tests can check every mood in both brightnesses.
  factory QuizTheme.from(ThemeData theme, MoodTheme mood) {
    final b = theme.brightness;
    final dark = b == Brightness.dark;
    final scheme = theme.colorScheme;
    final accent = scheme.primary; // text, icons, borders
    final wash = mood.accentFor(b); // tints: the mood's full colour
    final surface = scheme.surfaceContainerLow;

    Color tint(Color over, double alpha) =>
        Color.alphaBlend(over.withValues(alpha: alpha), surface);

    Color accentOf(Mood m) => MoodPalette.forMood(m, b).accent;
    final bandAccents = {
      QuizBand.perfect: accentOf(Mood.loved),
      QuizBand.close: accentOf(Mood.excited),
      QuizBand.growing: accentOf(Mood.calm),
      QuizBand.different: accentOf(Mood.tired),
    };
    // Seen as an icon and a ring on the result card.
    Color lifted(Color c) => readableOn(
      [surface, tint(wash, dark ? 0.30 : 0.22)],
      c,
      toward: scheme.onSurface,
      ratio: 3.2,
    );

    return QuizTheme._(
      brightness: b,
      accent: accent,
      onAccent: scheme.onPrimary,
      optionFill: surface,
      optionSelectedFill: tint(wash, dark ? 0.22 : 0.14),
      optionBorder: scheme.outlineVariant,
      optionSelectedBorder: accent,
      optionGlow: [
        BoxShadow(color: mood.glow(b), blurRadius: 24, spreadRadius: 1),
      ],
      progressTrack: scheme.outlineVariant,
      progressGradient: mood.accentGradient(b),
      ringTrack: scheme.outlineVariant,
      matchColor: accent,
      differColor: scheme.onSurfaceVariant,
      pairFill: tint(scheme.onSurface, dark ? 0.05 : 0.03),
      resultGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          tint(wash, dark ? 0.30 : 0.22),
          tint(wash, dark ? 0.10 : 0.06),
        ],
      ),
      bands: {
        for (final e in bandAccents.entries)
          e.key: QuizBandStyle(accent: lifted(e.value), icon: _bandIcon(e.key)),
      },
    );
  }

  static IconData _bandIcon(QuizBand band) => switch (band) {
    QuizBand.perfect => Icons.favorite_rounded,
    QuizBand.close => Icons.auto_awesome_rounded,
    QuizBand.growing => Icons.spa_rounded,
    QuizBand.different => Icons.explore_rounded,
  };

  /// The icon for a row where you both picked the same, and where you didn't.
  static const matchIcon = Icons.favorite_rounded;
  static const differIcon = Icons.compare_arrows_rounded;

  /// Contrast ratio between two colours (WCAG), exposed for tests and for choosing readable text.
  static double contrast(Color a, Color b) => contrastRatio(a, b);
}
