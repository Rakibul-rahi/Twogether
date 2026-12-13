import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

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
      final side = AppSpacing.screenPadding(box.maxWidth);
      final extra = (box.maxWidth - AppSpacing.maxContentWidth - side * 2) / 2;
      final inset = extra > 0 ? extra : 0.0;
      final p = padding ?? const EdgeInsets.only(top: AppSpacing.xs, bottom: AppSpacing.xl);
      return ListView(
        controller: controller,
        physics: physics,
        padding: EdgeInsets.fromLTRB(side + inset, p.top, side + inset, p.bottom + MediaQuery.paddingOf(context).bottom),
        children: children,
      );
    });
  }
}
