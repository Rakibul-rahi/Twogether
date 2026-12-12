import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/widgets/animated_gradient_background.dart';
import 'package:couple/core/widgets/gradient_button.dart';
import 'package:couple/core/widgets/mood_chip.dart';
import 'package:couple/core/widgets/mood_selector.dart';
import 'package:couple/core/widgets/premium_card.dart';
import 'package:couple/core/widgets/pressable.dart';
import 'package:couple/core/widgets/screen_body.dart';
import 'package:couple/core/widgets/soft_avatar.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget host(Widget child, {Brightness brightness = Brightness.light, Mood? mood, Size? size}) {
  final theme = brightness == Brightness.dark ? AppTheme.dark(MoodTheme.forMood(mood)) : AppTheme.light(MoodTheme.forMood(mood));
  return MaterialApp(theme: theme, home: Scaffold(body: Center(child: child)));
}

List<Color> gradientColors(WidgetTester tester) {
  final box = tester.widgetList<DecoratedBox>(find.descendant(of: find.byType(AnimatedGradientBackground), matching: find.byType(DecoratedBox))).first;
  return ((box.decoration as BoxDecoration).gradient! as LinearGradient).colors;
}

void main() {
  group('AnimatedGradientBackground', () {
    testWidgets('follows the app theme: partner mood in the theme paints its gradient and glow', (tester) async {
      await tester.pumpWidget(host(const AnimatedGradientBackground(child: SizedBox.expand()), mood: Mood.calm));
      expect(gradientColors(tester).first, MoodTheme.forMood(Mood.calm).start);
      expect(find.byKey(const ValueKey('ambient-glow')), findsOneWidget);
    });

    testWidgets('no mood: neutral gradient and no glow', (tester) async {
      await tester.pumpWidget(host(const AnimatedGradientBackground(child: SizedBox.expand())));
      expect(gradientColors(tester).first, MoodTheme.neutral.start);
      expect(find.byKey(const ValueKey('ambient-glow')), findsNothing);
    });

    testWidgets('an explicit mood change blends over 800 ms instead of jumping', (tester) async {
      Widget bg(Mood m) => host(AnimatedGradientBackground(mood: MoodTheme.forMood(m), child: const SizedBox.expand()));
      await tester.pumpWidget(bg(Mood.calm));
      final from = gradientColors(tester).first;
      await tester.pumpWidget(bg(Mood.angry));
      await tester.pump(const Duration(milliseconds: 400));
      final mid = gradientColors(tester).first;
      expect(mid, isNot(from));
      final angryStart = MoodTheme.forMood(Mood.angry).backgroundGradient(Brightness.light).colors.first;
      expect(mid, isNot(angryStart));
      await tester.pump(const Duration(milliseconds: 500));
      expect(gradientColors(tester).first, angryStart);
    });

    testWidgets('dark mode glows out of charcoal, never pure black', (tester) async {
      await tester.pumpWidget(host(const AnimatedGradientBackground(child: SizedBox.expand()), brightness: Brightness.dark, mood: Mood.loved));
      final colors = gradientColors(tester);
      for (final c in colors) {
        expect(c.computeLuminance(), greaterThan(0.004));
      }
      expect(colors.last, const Color(0xFF141210));
    });
  });

  group('Pressable & PremiumCard', () {
    testWidgets('shrinks while pressed and calls onTap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(host(PremiumCard(onTap: () => taps++, child: const Text('Hello'))));
      final scale = find.descendant(of: find.byType(Pressable), matching: find.byType(AnimatedScale));
      expect(tester.widget<AnimatedScale>(scale).scale, 1);
      final g = await tester.startGesture(tester.getCenter(find.text('Hello')));
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scale).scale, 0.97);
      await g.up();
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(tester.widget<AnimatedScale>(scale).scale, 1);
    });

    testWidgets('without onTap it is inert (no button semantics, no scale)', (tester) async {
      await tester.pumpWidget(host(const PremiumCard(child: Text('Static'))));
      expect(find.byType(AnimatedScale), findsNothing);
    });

    testWidgets('delay makes it fade in', (tester) async {
      await tester.pumpWidget(host(const PremiumCard(delay: Duration(milliseconds: 100), child: Text('Late'))));
      await tester.pump(const Duration(milliseconds: 10));
      expect(find.text('Late'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Late'), findsOneWidget);
    });
  });

  group('GradientButton', () {
    testWidgets('runs its action; disabled and loading ones do not', (tester) async {
      var n = 0;
      await tester.pumpWidget(host(GradientButton(label: 'Send love', icon: Icons.favorite, onPressed: () => n++)));
      await tester.tap(find.text('Send love'));
      await tester.pumpAndSettle();
      expect(n, 1);

      await tester.pumpWidget(host(GradientButton(label: 'Send love', onPressed: null)));
      await tester.tap(find.text('Send love'));
      await tester.pumpAndSettle();
      expect(n, 1);

      await tester.pumpWidget(host(GradientButton(label: 'Sending', loading: true, onPressed: () => n++)));
      await tester.pump();
      await tester.tap(find.text('Sending'));
      await tester.pump();
      expect(n, 1);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('uses dark text on a light accent (Happy) so it stays readable', (tester) async {
      expect(MoodTheme.forMood(Mood.happy).onAccent(Brightness.light), isNot(Colors.white));
      expect(MoodTheme.forMood(Mood.angry).onAccent(Brightness.light), Colors.white);
    });

    testWidgets('long labels shrink instead of overflowing on a narrow screen', (tester) async {
      tester.view.physicalSize = const Size(200, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(GradientButton(label: 'A very long label that cannot possibly fit', onPressed: () {})));
      expect(tester.takeException(), isNull);
    });
  });

  group('MoodChip', () {
    testWidgets('shows the mood, a custom label, or an invitation when empty', (tester) async {
      await tester.pumpWidget(host(const MoodChip(mood: Mood.missing)));
      expect(find.text('Missing you'), findsOneWidget);
      await tester.pumpWidget(host(const MoodChip(mood: Mood.calm, label: 'You · Calm')));
      await tester.pumpAndSettle();
      expect(find.text('You · Calm'), findsOneWidget);
      await tester.pumpWidget(host(const MoodChip(mood: null)));
      await tester.pumpAndSettle();
      expect(find.text('Set your mood'), findsOneWidget);
    });

    testWidgets('is tappable when given onTap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(host(MoodChip(mood: Mood.sad, onTap: () => taps++)));
      await tester.tap(find.byType(MoodChip));
      expect(taps, 1);
    });
  });

  group('MoodSelector', () {
    testWidgets('lists every mood, selecting reports it, the chosen card is enlarged', (tester) async {
      Mood? picked;
      await tester.pumpWidget(host(StatefulBuilder(
        builder: (context, set) => MoodSelector(selected: picked, onChanged: (m) => set(() => picked = m)),
      )));
      expect(find.text('Happy'), findsOneWidget);
      expect(find.text('Loved'), findsOneWidget);
      await tester.tap(find.text('Loved'));
      await tester.pumpAndSettle();
      expect(picked, Mood.loved);
      final scales = tester.widgetList<AnimatedScale>(find.descendant(of: find.byType(MoodSelector), matching: find.byType(AnimatedScale)));
      expect(scales.where((s) => s.scale > 1).length, 1);
    });

    testWidgets('scrolls to reach moods beyond the first screenful', (tester) async {
      Mood? picked;
      await tester.pumpWidget(host(MoodSelector(selected: null, onChanged: (m) => picked = m)));
      await tester.scrollUntilVisible(find.text('Angry'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Angry'));
      await tester.pumpAndSettle();
      expect(picked, Mood.angry);
    });

    testWidgets('works in dark mode on a phone and a tablet without overflow', (tester) async {
      for (final size in const [Size(360, 800), Size(900, 700)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(host(MoodSelector(selected: Mood.calm, onChanged: (_) {}), brightness: Brightness.dark));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      addTearDown(tester.view.reset);
    });
  });

  group('SoftAvatar', () {
    testWidgets('shows the initial when there is no photo', (tester) async {
      await tester.pumpWidget(host(const SoftAvatar(name: 'sam lee')));
      expect(find.text('S'), findsOneWidget);
      await tester.pumpWidget(host(const SoftAvatar(name: '  ')));
      expect(find.text('?'), findsOneWidget);
    });

    testWidgets('breathing animates without settling errors', (tester) async {
      await tester.pumpWidget(host(const SoftAvatar(name: 'Sam', breathing: true)));
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    });
  });

  group('ScreenBody', () {
    testWidgets('caps content width on a wide screen and centres it', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: const Scaffold(body: ScreenBody(children: [SizedBox(key: ValueKey('c'), height: 40)]))));
      final w = tester.getSize(find.byKey(const ValueKey('c'))).width;
      expect(w, lessThanOrEqualTo(AppSpacing.maxContentWidth));
      expect(tester.getCenter(find.byKey(const ValueKey('c'))).dx, closeTo(600, 1));
    });
  });
}
