import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/soft_banner.dart';

/// Slides the "Sara sent you a quiz" banner in from the top for a few seconds; tapping it runs [onTap].
void showQuizInviteBanner(
  BuildContext context, {
  required String title,
  required String subtitle,
  required VoidCallback onTap,
  bool game = false,
}) => showSoftBanner(
  context,
  icon: Icons.quiz_rounded,
  title: title,
  subtitle: subtitle,
  onTap: onTap,
  game: game,
);
