import 'package:couple/core/widgets/keyboard_gap.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const channel = MethodChannel('couple/keyboard');

  /// Calls to Android, with whether each was forced. [hidden]: what Android says about the keyboard.
  Future<List<Object?>> pump(
    WidgetTester tester, {
    required bool hidden,
  }) async {
    final calls = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.arguments);
      return hidden;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: KeyboardGapGuard(child: SizedBox())),
    );
    return calls;
  }

  testWidgets(
    'a gap without a keyboard: asks for the insets, then forces them, and stops once it is gone',
    (tester) async {
      final calls = await pump(tester, hidden: true);
      await tester.pump(const Duration(seconds: 3));
      expect(calls, isEmpty);

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      await tester.pump(
        const Duration(seconds: 1),
      ); // first sight of the gap: may still be moving
      expect(calls, isEmpty);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(calls, [false, true]);

      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(calls, hasLength(2));
    },
  );

  testWidgets('an open keyboard is never forced away', (tester) async {
    final calls = await pump(tester, hidden: false);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(calls, isNotEmpty);
    expect(calls, everyElement(isFalse));
    await tester.pumpWidget(const SizedBox());
  });
}
