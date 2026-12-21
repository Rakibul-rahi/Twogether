import 'package:material_ui/material_ui.dart';

import '../widgets/animated_gradient_background.dart';
import 'app_theme.dart';
import 'mood_palette.dart';

/// The look of everything to do with games: a fixed violet canvas with amber and mint ([MoodPalette.game]), the
/// same whatever anyone's mood is. It follows light and dark mode only.
///
/// Games must never take the mood colours. Wrap every game screen in [GameArea], and every game card, banner or
/// sheet shown somewhere else in the app in [GameTheme]. Inside, the shared widgets (PremiumCard, GradientButton,
/// `MoodTheme.of`) find the fixed game palette instead of the mood, so nothing in a game has to know about
/// this. Sheets and dialogs opened from inside take the theme along.
class GameTheme extends StatelessWidget {
  const GameTheme({super.key, required this.child});

  final Widget child;

  static ThemeData data(Brightness b) => AppTheme.game(b);

  @override
  Widget build(BuildContext context) {
    // Only the brightness is read. While a mood change animates the app theme, the two ThemeDatas here stay the
    // same objects, so nothing below rebuilds.
    final theme = data(Theme.of(context).brightness);
    return AnimatedTheme(
      data: theme,
      duration: AppMotion.calm,
      child: DefaultTextStyle(style: theme.textTheme.bodyMedium!, child: child),
    );
  }
}

/// A whole game screen: [GameTheme] plus its own backdrop, which covers the mood backdrop of the app.
class GameArea extends StatelessWidget {
  const GameArea({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      GameTheme(child: AnimatedGradientBackground(child: child));
}
