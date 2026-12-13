import 'package:couple/app/splash_screen.dart';
import 'package:couple/core/theme/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'splash: night violet with the heart, labelled for screen readers',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppColors.brandNight,
      );
      expect(find.bySemanticsLabel('Twogether is loading'), findsOneWidget);
    },
  );

  testWidgets(
    'splash holds still with reduced motion (nothing left animating)',
    (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(home: SplashScreen()),
        ),
      );
      await tester.pumpAndSettle(); // would time out if a repeating animation were running
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    },
  );
}
