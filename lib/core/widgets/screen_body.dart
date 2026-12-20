import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The left and right padding of a scrolling screen [width] wide: the usual side padding, clear of a notch at the
/// side, and more when the content would get wider than [maxWidth].
(double, double) screenSides(BuildContext context, double width, {double maxWidth = double.infinity}) {
  final usual = AppSpacing.screenPadding(width);
  final side = usual + max(0.0, (width - maxWidth - usual * 2) / 2);
  final notch = MediaQuery.paddingOf(context);
  double clear(double n) => n > 0 ? max(side, n + AppSpacing.sm) : side;
  return (clear(notch.left), clear(notch.right));
}

/// The scrolling body every screen uses: centred, capped at a comfortable reading width, with
/// screen padding that grows on tablets. Replaces fixed-width layouts.
class ScreenBody extends StatelessWidget {
  const ScreenBody({super.key, required this.children, this.padding, this.controller, this.physics});

  final List<Widget> children;

  /// Extra padding on top of the side padding (e.g. bottom space for a floating button).
  final EdgeInsets? padding;
  final ScrollController? controller;

  /// E.g. NeverScrollableScrollPhysics while a drawing gesture is in progress.
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final (left, right) = screenSides(context, box.maxWidth, maxWidth: AppSpacing.maxContentWidth);
      final p = padding ?? const EdgeInsets.only(top: AppSpacing.xs, bottom: AppSpacing.xl);
      return ListView(
        controller: controller,
        physics: physics,
        padding: EdgeInsets.fromLTRB(left, p.top, right, p.bottom + MediaQuery.paddingOf(context).bottom),
        children: children,
      );
    });
  }
}
