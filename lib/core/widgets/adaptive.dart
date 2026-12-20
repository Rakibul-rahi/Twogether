import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'screen_body.dart';

// What keeps the app laid out well on every phone and tablet, on its side, and with big system text.
// `test/layout` runs every screen on all of them.

/// A phone on its side: little height, so bars and buttons go beside the content, not above and below it.
/// From the whole screen, so the keyboard opening doesn't change it.
bool isShortLandscape(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width > size.height && size.height < 480;
}

/// Whether the system text is so big that things normally side by side should go under each other.
bool isBigText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) >= 14 * 1.6;

/// The system's text size, up to twice as big, with headings growing less than small text (as Android does
/// itself since version 14): they are big already, and would break in the middle of a word.
class GentleTextScale extends StatelessWidget {
  const GentleTextScale({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: GentleTextScaler(MediaQuery.textScalerOf(context))),
    child: child,
  );
}

@immutable
class GentleTextScaler extends TextScaler {
  const GentleTextScaler(this.system);

  final TextScaler system;

  /// The most a font size grows to: from the size in the design to the size on screen.
  static const _most = [
    (0.0, 0.0),
    (16.0, 32.0),
    (24.0, 34.0),
    (32.0, 40.0),
    (57.0, 68.0),
  ];

  @override
  double scale(double fontSize) {
    var i = 1;
    while (i < _most.length - 1 && fontSize > _most[i].$1) {
      i++;
    }
    final (a, b) = _most[i - 1];
    final (c, d) = _most[i];
    final most = b + (fontSize - a) * (d - b) / (c - a);
    return min(system.scale(fontSize), max(most, fontSize));
  }

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => min(system.textScaleFactor, 2);

  @override
  bool operator ==(Object other) =>
      other is GentleTextScaler && other.system == system;

  @override
  int get hashCode => system.hashCode;
}

/// [child] in the middle of the space there is; it scrolls when there isn't enough.
class CenteredBody extends StatelessWidget {
  const CenteredBody({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.xl),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: padding,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
        child: child,
      ),
    ),
  );
}

/// [child] no wider than a screen's content, in the middle: for bars and buttons outside a [ScreenBody].
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: AppSpacing.maxContentWidth + AppSpacing.lg * 2,
      ),
      child: child,
    ),
  );
}

/// A scrolling page with its button(s) always in view at the bottom, and [header] (progress) at the top. With
/// little height (a phone on its side, the keyboard up) the buttons come after the content instead, so they never
/// take all the room. A text field among [children] keeps its focus while that changes.
class PageWithFooter extends StatelessWidget {
  const PageWithFooter({
    super.key,
    required this.children,
    required this.footer,
    this.header,
  });

  final List<Widget> children;
  final Widget footer;
  final Widget? header;

  /// Less than this and the footer scrolls along.
  static const _minHeight = 300.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final short = box.maxHeight < _minHeight;
      return Column(
        children: [
          if (header != null && !short) ContentWidth(child: header!),
          Expanded(
            key: const ValueKey('page'),
            child: ScreenBody(
              children: [
                ...children,
                if (short)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: footer,
                  ),
              ],
            ),
          ),
          if (!short)
            SafeArea(
              top: false,
              child: ContentWidth(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.xs,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: footer,
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// The choices in a bottom sheet, under each other; they scroll when the sheet is short.
class SheetList extends StatelessWidget {
  const SheetList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    ),
  );
}
