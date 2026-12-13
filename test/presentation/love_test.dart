import 'dart:math';

import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/features/love/domain/love_messages.dart';
import 'package:couple/features/love/domain/tap_watcher.dart';
import 'package:couple/features/love/presentation/love_banner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('LoveMessages', () {
    test('always names the partner and uses many different lines', () {
      final m = LoveMessages(Random(1));
      final seen = <String>{};
      for (var i = 0; i < 200; i++) {
        final text = m.next('Sara');
        expect(text, contains('Sara'));
        expect(text, isNot(contains('{name}')));
        seen.add(text);
      }
      expect(seen.length, LoveMessages.templates.length);
    });

    test('never shows the same line twice in a row', () {
      for (final seed in [0, 1, 2, 3, 4]) {
        final m = LoveMessages(Random(seed));
        String? last;
        for (var i = 0; i < 500; i++) {
          final text = m.next('Sam');
          expect(text, isNot(last));
          last = text;
        }
      }
    });

    test('includes the classic', () => expect(LoveMessages.templates, contains('{name} misses you')));
  });

  group('TapWatcher', () {
    final now = DateTime(2026, 12, 12, 12);
    TapRecord tap(String id, String from, {Duration ago = const Duration(seconds: 3), bool pending = false}) =>
        TapRecord(id, from, pending ? null : now.subtract(ago));
    TapWatcher watcher() => TapWatcher(partnerUid: 'her', now: () => now);

    test('taps that already exist when you open the app never ring', () {
      final w = watcher();
      expect(w.consume([tap('t2', 'her'), tap('t1', 'her')]), isNull);
      expect(w.consume([tap('t2', 'her'), tap('t1', 'her')]), isNull);
    });

    test('a new tap from the partner rings once', () {
      final w = watcher()..consume([tap('t1', 'her', ago: const Duration(hours: 1))]);
      expect(w.consume([tap('t2', 'her'), tap('t1', 'her')]), 't2');
      expect(w.consume([tap('t2', 'her'), tap('t1', 'her')]), isNull);
      expect(w.consume([tap('t3', 'her'), tap('t2', 'her')]), 't3');
    });

    test('your own taps never ring', () {
      final w = watcher()..consume([]);
      expect(w.consume([tap('t1', 'me')]), isNull);
    });

    test('works when there were no taps at all before', () {
      final w = watcher()..consume([]);
      expect(w.consume([tap('t1', 'her')]), 't1');
    });

    test('waits for the server time, then rings', () {
      final w = watcher()..consume([]);
      expect(w.consume([tap('t1', 'her', pending: true)]), isNull);
      expect(w.consume([tap('t1', 'her')]), 't1');
    });

    test('a stale tap (old cache) does not ring', () {
      final w = watcher()..consume([]);
      expect(w.consume([tap('t1', 'her', ago: const Duration(hours: 2))]), isNull);
    });

    test('two taps at once ring once', () {
      final w = watcher()..consume([]);
      expect(w.consume([tap('t2', 'her'), tap('t1', 'her')]), 't2');
    });
  });

  group('LoveBanner', () {
    Future<void> pump(WidgetTester tester, {required void Function(BuildContext) onShow}) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: Builder(builder: (context) => TextButton(onPressed: () => onShow(context), child: const Text('go')))),
      ));
    }

    testWidgets('slides in with the message and disappears by itself after 5 seconds', (tester) async {
      await pump(tester, onShow: (c) => showLoveBanner(c, 'Sara misses you'));
      await tester.tap(find.text('go'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Sara misses you'), findsOneWidget);

      await tester.pump(const Duration(seconds: 4));
      expect(find.text('Sara misses you'), findsOneWidget); // still there before 5 s
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Sara misses you'), findsNothing);
    });

    testWidgets('tapping it dismisses it early', (tester) async {
      await pump(tester, onShow: (c) => showLoveBanner(c, 'Sara is thinking of you'));
      await tester.tap(find.text('go'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500)); // slide-in finishes
      await tester.tap(find.text('Sara is thinking of you'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Sara is thinking of you'), findsNothing);
      await tester.pump(const Duration(seconds: 6)); // the pending timer must not misfire
      expect(tester.takeException(), isNull);
    });

    testWidgets('a new banner replaces the one still showing', (tester) async {
      var n = 0;
      await pump(tester, onShow: (c) => showLoveBanner(c, 'Message ${++n}'));
      await tester.tap(find.text('go'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('go'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Message 1'), findsNothing);
      expect(find.text('Message 2'), findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
    });
  });
}
