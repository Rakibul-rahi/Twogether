import 'package:material_ui/material_ui.dart';

import '../../features/mood/domain/mood.dart';
import 'app_colors.dart';
import 'contrast.dart';

/// The hand-picked colours of one mood in one brightness. Everything else (readable text, gradients, tints)
/// is worked out from these in [MoodPalette].
class _Swatch {
  const _Swatch({
    required this.accent,
    required this.secondary,
    required this.background,
    required this.surface,
    required this.raised,
    required this.ink,
  });

  /// Fills: the main button, switches, my chat bubbles.
  final Color accent;

  /// The softer companion: washes, glow, borders, the light end of gradients.
  final Color secondary;
  final Color background;

  /// Cards, and what sits above cards (sheets, dialogs, fields).
  final Color surface;
  final Color raised;

  /// The accent as text and icons, before it is checked for contrast.
  final Color ink;
}

// ── The mood colours. The only place they are written down. ─────────────────────────────────────────────────

/// Light: the product palette (primary, secondary, background) on near-white cards.
const _light = <Mood, _Swatch>{
  Mood.happy: _Swatch(
    accent: Color(0xFFE5A52E),
    secondary: Color(0xFFFFC857),
    background: Color(0xFFFFF8E8),
    surface: Color(0xFFFFFDF8),
    raised: Color(0xFFFFFDF8),
    ink: Color(0xFF875600),
  ),
  Mood.loved: _Swatch(
    accent: Color(0xFFD85B83),
    secondary: Color(0xFFF49AB5),
    background: Color(0xFFFFF0F4),
    surface: Color(0xFFFFFBFC),
    raised: Color(0xFFFFFBFC),
    ink: Color(0xFFA9335D),
  ),
  Mood.calm: _Swatch(
    accent: Color(0xFF65A99A),
    secondary: Color(0xFFA8D8CA),
    background: Color(0xFFEFF8F5),
    surface: Color(0xFFFBFEFD),
    raised: Color(0xFFFBFEFD),
    ink: Color(0xFF2C6D60),
  ),
  Mood.tired: _Swatch(
    accent: Color(0xFF8295AD),
    secondary: Color(0xFFB8C5D6),
    background: Color(0xFFF1F4F8),
    surface: Color(0xFFFCFDFE),
    raised: Color(0xFFFCFDFE),
    ink: Color(0xFF4B5F79),
  ),
  Mood.sad: _Swatch(
    accent: Color(0xFF778DC4),
    secondary: Color(0xFFAAB9E4),
    background: Color(0xFFF0F3FC),
    surface: Color(0xFFFCFCFF),
    raised: Color(0xFFFCFCFF),
    ink: Color(0xFF455C9C),
  ),
  Mood.excited: _Swatch(
    accent: Color(0xFFF07850),
    secondary: Color(0xFFFFAA7D),
    background: Color(0xFFFFF2EB),
    surface: Color(0xFFFFFCFA),
    raised: Color(0xFFFFFCFA),
    ink: Color(0xFFAD421C),
  ),
  Mood.missing: _Swatch(
    accent: Color(0xFF9B83C7),
    secondary: Color(0xFFC4B2E5),
    background: Color(0xFFF5F0FC),
    surface: Color(0xFFFDFBFF),
    raised: Color(0xFFFDFBFF),
    ink: Color(0xFF67499F),
  ),
  Mood.angry: _Swatch(
    accent: Color(0xFFC96B62),
    secondary: Color(0xFFE99A8E),
    background: Color(0xFFFDF0EE),
    surface: Color(0xFFFFFBFA),
    raised: Color(0xFFFFFBFA),
    ink: Color(0xFF99372E),
  ),
};

/// Dark: the same hues as lamplight in a dark room. Deep tinted surfaces and softened (never neon) accents.
const _dark = <Mood, _Swatch>{
  Mood.happy: _Swatch(
    accent: Color(0xFFE3B45F),
    secondary: Color(0xFF9A7230),
    background: Color(0xFF17130B),
    surface: Color(0xFF211B10),
    raised: Color(0xFF2C2517),
    ink: Color(0xFFEBC47E),
  ),
  Mood.loved: _Swatch(
    accent: Color(0xFFDD86A2),
    secondary: Color(0xFF94475F),
    background: Color(0xFF1A0F14),
    surface: Color(0xFF25161D),
    raised: Color(0xFF311E27),
    ink: Color(0xFFEBA3B9),
  ),
  Mood.calm: _Swatch(
    accent: Color(0xFF84BFB1),
    secondary: Color(0xFF44796D),
    background: Color(0xFF0D1614),
    surface: Color(0xFF14211E),
    raised: Color(0xFF1D2D29),
    ink: Color(0xFF9DD1C4),
  ),
  Mood.tired: _Swatch(
    accent: Color(0xFF9FB0C6),
    secondary: Color(0xFF56677E),
    background: Color(0xFF101419),
    surface: Color(0xFF191F26),
    raised: Color(0xFF232B34),
    ink: Color(0xFFB4C3D6),
  ),
  Mood.sad: _Swatch(
    accent: Color(0xFF97A9DC),
    secondary: Color(0xFF4C609B),
    background: Color(0xFF0F121D),
    surface: Color(0xFF181C2B),
    raised: Color(0xFF222838),
    ink: Color(0xFFAFBEE9),
  ),
  Mood.excited: _Swatch(
    accent: Color(0xFFEC9A72),
    secondary: Color(0xFFA05531),
    background: Color(0xFF1A110C),
    surface: Color(0xFF261912),
    raised: Color(0xFF32231A),
    ink: Color(0xFFF3B191),
  ),
  Mood.missing: _Swatch(
    accent: Color(0xFFB39DDB),
    secondary: Color(0xFF675091),
    background: Color(0xFF15101D),
    surface: Color(0xFF1F1829),
    raised: Color(0xFF2A2236),
    ink: Color(0xFFC7B5E8),
  ),
  Mood.angry: _Swatch(
    accent: Color(0xFFD6837A),
    secondary: Color(0xFF8C4039),
    background: Color(0xFF1A0E0D),
    surface: Color(0xFF261615),
    raised: Color(0xFF331F1D),
    ink: Color(0xFFE9A59D),
  ),
};

/// Everything a mood colours, resolved for one brightness. It is a theme extension, so MaterialApp blends it
/// whenever the mood *or* light/dark changes, and any widget can read the colours of the moment with
/// `MoodPalette.of(context)`.
///
/// All colours are fields worked out once per mood (see [MoodPalette.forMood]); blending two palettes is only
/// a handful of lerps per frame.
@immutable
class MoodPalette extends ThemeExtension<MoodPalette> {
  const MoodPalette._({
    required this.accent,
    required this.onAccent,
    required this.accentLight,
    required this.ink,
    required this.quiet,
    required this.danger,
    required this.wash,
    required this.base,
    required this.surface,
    required this.raised,
    required this.border,
    required this.halo,
    required this.backdrop,
    required this.card,
  });

  /// Fills, and the text on them. [accentLight] is the light end of [accentGradient].
  final Color accent;
  final Color onAccent;
  final Color accentLight;

  /// The accent, secondary text, and red text: readable on the backdrop, on cards and on tinted badges.
  final Color ink;
  final Color quiet;
  final Color danger;

  /// Tints a card that belongs to this mood.
  final Color wash;

  final Color base;
  final Color surface;
  final Color raised;

  /// The fine line around cards, and the ambient glow behind a screen. Transparent in the neutral look.
  final Color border;
  final Color halo;

  /// The three colours of the screen background, and the two of a mood card.
  final List<Color> backdrop;
  final List<Color> card;

  /// The palette of the current theme (neutral light if none is installed, e.g. in a bare test).
  static MoodPalette of(BuildContext context) =>
      Theme.of(context).extension<MoodPalette>() ??
      forMood(null, Theme.of(context).brightness);

  static final _cache = <(Mood?, Brightness), MoodPalette>{};

  static MoodPalette forMood(Mood? mood, Brightness b) => _cache.putIfAbsent(
    (mood, b),
    () => mood == null
        ? _neutral(b)
        : _fromSwatch((b == Brightness.dark ? _dark : _light)[mood]!, b),
  );

  static MoodPalette _fromSwatch(_Swatch s, Brightness b) {
    final dark = b == Brightness.dark;
    return _resolve(
      b,
      accent: s.accent,
      accentLight: Color.lerp(
        s.accent,
        dark ? Colors.white : s.secondary,
        dark ? 0.10 : 0.40,
      )!,
      darkOnAccent: _deepened(s.accent),
      ink: s.ink,
      wash: dark ? s.accent : s.secondary,
      base: s.background,
      surface: s.surface,
      raised: s.raised,
      border: s.secondary.withValues(alpha: dark ? 0.30 : 0.38),
      halo: s.secondary.withValues(alpha: dark ? 0.34 : 0.40),
      backdrop: [
        Color.lerp(s.background, s.secondary, dark ? 0.20 : 0.30)!,
        s.background,
        Color.lerp(s.background, s.secondary, dark ? 0.06 : 0.14)!,
      ],
      card: [
        Color.lerp(s.raised, s.secondary, dark ? 0.50 : 0.62)!,
        Color.lerp(s.raised, s.secondary, dark ? 0.16 : 0.18)!,
      ],
    );
  }

  /// No mood: warm ivory or charcoal with the brand rose. Games always use this one (see GameTheme), so
  /// changing it changes how every game looks; `test/play/game_theme_test.dart` pins its values.
  static MoodPalette _neutral(Brightness b) {
    const start = AppColors.lightBackground, end = Color(0xFFF3E9E6);
    final dark = b == Brightness.dark;
    final accent = dark
        ? Color.lerp(AppColors.neutralAccent, Colors.white, 0.28)!
        : AppColors.neutralAccent;
    return _resolve(
      b,
      accent: accent,
      accentLight: Color.lerp(accent, Colors.white, 0.12)!,
      darkOnAccent: AppColors.lightText,
      ink: accent,
      wash: start,
      base: dark ? AppColors.darkBackground : start,
      surface: dark ? AppColors.darkSurface : AppColors.lightSurface,
      raised: dark ? AppColors.darkSurfaceRaised : AppColors.lightSurface,
      border: accent.withValues(alpha: 0),
      halo: accent.withValues(alpha: 0),
      backdrop: dark
          ? const [
              AppColors.darkBackground,
              AppColors.darkBackground,
              AppColors.darkBackground,
            ]
          : [
              for (final t in [0.0, 0.6, 1.0])
                Color.lerp(start, end, t * 0.55)!,
            ],
      card: dark
          ? const [AppColors.darkSurfaceRaised, AppColors.darkSurfaceRaised]
          : const [start, end],
    );
  }

  static MoodPalette _resolve(
    Brightness b, {
    required Color accent,
    required Color accentLight,
    required Color darkOnAccent,
    required Color ink,
    required Color wash,
    required Color base,
    required Color surface,
    required Color raised,
    required Color border,
    required Color halo,
    required List<Color> backdrop,
    required List<Color> card,
  }) {
    final dark = b == Brightness.dark;
    final text = dark ? AppColors.darkText : AppColors.lightText;
    final secondaryText = dark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    // Everything text sits on: the backdrop, the glow over it, cards, and the tinted badges on them.
    final behind = [
      ...backdrop,
      for (final c in backdrop.take(2)) Color.alphaBlend(halo, c),
      raised,
      Color.alphaBlend(secondaryText.withValues(alpha: 0.10), raised),
      Color.alphaBlend(accent.withValues(alpha: 0.16), raised),
      Color.alphaBlend(
        wash.withValues(alpha: dark ? 0.16 : 0.34),
        raised,
      ), // a PremiumCard washed with the mood
    ];
    Color fit(Color c) => readableOn(behind, c, toward: text);

    return MoodPalette._(
      accent: accent,
      accentLight: accentLight,
      onAccent:
          contrastRatio(darkOnAccent, accent) >
              contrastRatio(Colors.white, accent)
          ? darkOnAccent
          : Colors.white,
      ink: fit(ink),
      quiet: fit(secondaryText),
      danger: fit(AppColors.error),
      wash: wash,
      base: base,
      surface: surface,
      raised: raised,
      border: border,
      halo: halo,
      backdrop: backdrop,
      card: card,
    );
  }

  /// A near-black of the same hue: softer on a pastel button than plain dark text.
  static Color _deepened(Color c) =>
      HSLColor.fromColor(c).withSaturation(0.45).withLightness(0.11).toColor();

  /// The screen background. The halo is painted over it by AnimatedGradientBackground.
  LinearGradient get backgroundGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: backdrop,
    stops: const [0, 0.5, 1],
  );

  /// The primary button and hero fills.
  LinearGradient get accentGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accentLight, accent],
  );

  /// A card that shows this mood itself (the chosen one in the mood picker).
  LinearGradient get cardGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: card,
  );

  @override
  MoodPalette copyWith() => this;

  @override
  MoodPalette lerp(ThemeExtension<MoodPalette>? other, double t) {
    if (other is! MoodPalette || identical(this, other)) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    List<Color> mixAll(List<Color> a, List<Color> b) => [
      for (var i = 0; i < a.length; i++) mix(a[i], b[i]),
    ];
    return MoodPalette._(
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      accentLight: mix(accentLight, other.accentLight),
      ink: mix(ink, other.ink),
      quiet: mix(quiet, other.quiet),
      danger: mix(danger, other.danger),
      wash: mix(wash, other.wash),
      base: mix(base, other.base),
      surface: mix(surface, other.surface),
      raised: mix(raised, other.raised),
      border: mix(border, other.border),
      halo: mix(halo, other.halo),
      backdrop: mixAll(backdrop, other.backdrop),
      card: mixAll(card, other.card),
    );
  }
}
