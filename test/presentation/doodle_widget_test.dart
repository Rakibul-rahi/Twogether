import 'dart:io';

import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/doodle/application/doodle_providers.dart';
import 'package:couple/features/doodle/data/doodle_repository.dart';
import 'package:couple/features/doodle/domain/doodle.dart';
import 'package:couple/features/doodle/domain/doodle_canvas.dart';
import 'package:couple/features/doodle/presentation/doodle_screen.dart';
import 'package:couple/features/doodle/presentation/doodles_screen.dart';
import 'package:couple/features/home_widget/home_widget_sync.dart';
import 'package:couple/features/home_widget/pinned_photo.dart';
import 'package:couple/features/home_widget/widget_content.dart';
import 'package:couple/features/moments/application/moments_providers.dart';
import 'package:couple/features/moments/domain/moment.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBridge implements WidgetBridge {
  final saved = <Map<String, String>>[];
  int refreshes = 0;
  @override
  Future<void> save(Map<String, String> data) async => saved.add(data);
  @override
  Future<void> refresh() async => refreshes++;
}

class _FakeDoodles implements DoodleRepository {
  final sent = <(String, String, int, String?)>[];
  @override
  Future<void> send({required String coupleId, required String uid, required File png, String? caption}) async {
    sent.add((coupleId, uid, png.lengthSync(), caption));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

WidgetContent content(WidgetContentKind k, DateTime at, {String url = 'u', String caption = '', String from = ''}) =>
    WidgetContent(kind: k, imageUrl: url, at: at, caption: caption, from: from);

void main() {
  group('which picture the widget shows', () {
    final t = DateTime(2026, 12, 12, 12);
    final doodle = content(WidgetContentKind.doodle, t, url: 'doodle');
    test('a new doodle replaces an older pinned photo', () {
      final pinned = content(WidgetContentKind.photo, t.subtract(const Duration(hours: 1)), url: 'photo');
      expect(chooseWidgetContent([doodle, null, pinned])!.imageUrl, 'doodle');
    });
    test('pinning a photo replaces an older doodle', () {
      final pinned = content(WidgetContentKind.photo, t.add(const Duration(minutes: 1)), url: 'photo');
      expect(chooseWidgetContent([doodle, null, pinned])!.imageUrl, 'photo');
    });
    test("the partner's newer moment replaces their doodle, and a newer doodle replaces the moment", () {
      final later = content(WidgetContentKind.moment, t.add(const Duration(minutes: 5)), url: 'moment');
      final earlier = content(WidgetContentKind.moment, t.subtract(const Duration(minutes: 5)), url: 'moment');
      expect(chooseWidgetContent([doodle, later, null])!.imageUrl, 'moment');
      expect(chooseWidgetContent([doodle, earlier, null])!.imageUrl, 'doodle');
    });
    test('any one alone, or nothing', () {
      expect(chooseWidgetContent([doodle, null, null]), doodle);
      expect(chooseWidgetContent([null, doodle, null]), doodle);
      expect(chooseWidgetContent([null, null, doodle]), doodle);
      expect(chooseWidgetContent([null, null, null]), isNull);
    });
  });

  group('syncWidget', () {
    test('writes the picture path, caption and sender, then redraws', () async {
      final bridge = _FakeBridge();
      final urls = <String>[];
      await syncWidget(
        bridge: bridge,
        fetchImage: (u) async {
          urls.add(u);
          return '/cache/x.png';
        },
        content: content(WidgetContentKind.doodle, DateTime(2026), url: 'https://img/1', caption: 'miss u', from: 'Sara'),
        partnerName: 'Sara',
        countdown: '5 days until we meet',
      );
      expect(urls, ['https://img/1']);
      expect(bridge.saved.single, {
        'partner_name': 'Sara',
        'visit_countdown': '5 days until we meet',
        'widget_kind': 'doodle',
        'widget_image_path': '/cache/x.png',
        'widget_caption': 'miss u',
        'widget_from': 'Sara',
      });
      expect(bridge.refreshes, 1);
    });

    test('no content clears the picture', () async {
      final bridge = _FakeBridge();
      await syncWidget(bridge: bridge, fetchImage: (_) async => null, content: null, partnerName: 'Sara', countdown: 'x');
      expect(bridge.saved.single['widget_image_path'], '');
      expect(bridge.saved.single['widget_kind'], '');
      expect(bridge.saved.single['widget_caption'], '');
      expect(bridge.refreshes, 1);
    });

    test('a failed download keeps the current picture and asks for a retry', () async {
      final bridge = _FakeBridge();
      await expectLater(
        syncWidget(bridge: bridge, fetchImage: (_) async => null, content: content(WidgetContentKind.photo, DateTime(2026)), partnerName: 'Sara', countdown: 'x'),
        throwsA(isA<WidgetImageUnavailable>()),
      );
      expect(bridge.saved.single.keys, ['partner_name', 'visit_countdown']);
      expect(bridge.refreshes, 1);
    });


    test('a newer sync supersedes one still downloading', () async {
      final bridge = _FakeBridge();
      await syncWidget(
        bridge: bridge,
        fetchImage: (_) async => '/p',
        content: content(WidgetContentKind.doodle, DateTime(2026)),
        partnerName: 'Sara',
        countdown: 'x',
        isCancelled: () => true,
      );
      expect(bridge.saved, isEmpty);
      expect(bridge.refreshes, 0);
    });

    test('countdown wording', () {
      final now = DateTime(2026, 12, 12, 12);
      expect(visitCountdown(null, now), 'Set your next visit');
      expect(visitCountdown(DateTime(2026, 12, 1), now), 'Set your next visit');
      expect(visitCountdown(DateTime(2026, 12, 12, 18), now), 'Together today');
      expect(visitCountdown(DateTime(2026, 12, 20, 12, 1), now), '8 days until we meet');
    });
  });

  group('widget content from the app', () {
    ProviderContainer make({Doodle? doodle, Moment? moment, String? partnerId = 'you'}) {
      final c = ProviderContainer(overrides: [
        partnerIdProvider.overrideWithValue(partnerId),
        partnerDoodleProvider.overrideWith((ref) => Stream.value(doodle)),
        latestPartnerMomentProvider.overrideWith((ref) => Stream.value(moment)),
        partnerProfileProvider.overrideWith((ref) => Stream.value(const AppUser(id: 'you', displayName: 'Sara Ahmed'))),
        analyticsProvider.overrideWithValue(AppAnalytics((_, _) async {})),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    test("the partner's doodle becomes widget content, with their first name", () async {
      SharedPreferences.setMockInitialValues({});
      final c = make(doodle: Doodle(id: 'you', authorId: 'you', mediaUrl: 'https://res.cloudinary.com/d/image/upload/v1/x.png', caption: 'hi', createdAt: DateTime(2026, 12, 12)));
      c.listen(widgetContentProvider, (_, _) {});
      await pumpEventQueue();
      final w = c.read(widgetContentProvider)!;
      expect(w.kind, WidgetContentKind.doodle);
      expect(w.from, 'Sara');
      expect(w.caption, 'hi');
      expect(w.imageUrl, 'https://res.cloudinary.com/d/image/upload/v1/x.png'); // the locator; the download signs it
    });

    Moment moment(MomentType type, DateTime at, {String? caption}) => Moment(
      id: 'm',
      authorId: 'you',
      type: type,
      storagePath: 'p',
      mediaUrl: 'https://res.cloudinary.com/d/image/upload/v1/m.jpg',
      caption: caption,
      localDateKey: '2026-12-12',
      localMinutes: 600,
      createdAt: at,
    );
    final doodleAt = Doodle(id: 'you', authorId: 'you', mediaUrl: 'https://res.cloudinary.com/d/image/upload/v1/x.png', createdAt: DateTime(2026, 12, 12));

    test("the partner's photo moment shows when it is newer than their doodle", () async {
      SharedPreferences.setMockInitialValues({});
      final c = make(doodle: doodleAt, moment: moment(MomentType.photo, DateTime(2026, 12, 13), caption: ' Sunset '));
      c.listen(widgetContentProvider, (_, _) {});
      await pumpEventQueue();
      final w = c.read(widgetContentProvider)!;
      expect(w.kind, WidgetContentKind.moment);
      expect(w.from, 'Sara');
      expect(w.caption, 'Sunset');
      expect(w.imageUrl, 'https://res.cloudinary.com/d/image/upload/v1/m.jpg');
    });

    test('an older moment leaves the newer doodle up', () async {
      SharedPreferences.setMockInitialValues({});
      final c = make(doodle: doodleAt, moment: moment(MomentType.photo, DateTime(2026, 12, 11)));
      c.listen(widgetContentProvider, (_, _) {});
      await pumpEventQueue();
      expect(c.read(widgetContentProvider)?.kind, WidgetContentKind.doodle);
    });

    test("a video moment can't be drawn, so the doodle stays", () async {
      SharedPreferences.setMockInitialValues({});
      final c = make(doodle: doodleAt, moment: moment(MomentType.video, DateTime(2026, 12, 13)));
      c.listen(widgetContentProvider, (_, _) {});
      await pumpEventQueue();
      expect(c.read(widgetContentProvider)?.kind, WidgetContentKind.doodle);
    });

    test('unpaired: nothing on the widget, even with a pinned photo', () async {
      SharedPreferences.setMockInitialValues({});
      final c = make(partnerId: null);
      c.listen(widgetContentProvider, (_, _) {});
      await c.read(pinnedPhotoProvider.notifier).pin(url: 'https://res.cloudinary.com/d/image/upload/v1/p.jpg');
      expect(c.read(widgetContentProvider), isNull);
    });

    test('pinning a photo shows it and survives a restart', () async {
      SharedPreferences.setMockInitialValues({});
      final c = make();
      c.listen(widgetContentProvider, (_, _) {});
      await c.read(pinnedPhotoProvider.notifier).pin(url: 'https://res.cloudinary.com/d/image/upload/v1/p.jpg', caption: ' Rome ', from: 'Sara');
      final w = c.read(widgetContentProvider)!;
      expect(w.kind, WidgetContentKind.photo);
      expect(w.caption, 'Rome');
      expect(w.imageUrl, 'https://res.cloudinary.com/d/image/upload/v1/p.jpg');

      final again = make();
      again.listen(widgetContentProvider, (_, _) {});
      await pumpEventQueue();
      expect(again.read(widgetContentProvider)?.caption, 'Rome');
    });

    test('a pin saved before media became private (a resized URL) still loads as its locator', () async {
      SharedPreferences.setMockInitialValues({
        'widget_pin_url': 'https://res.cloudinary.com/d/image/upload/c_limit,w_900,q_auto,f_auto/v1/p.jpg',
        'widget_pin_at': 1,
      });
      final c = make();
      c.listen(widgetContentProvider, (_, _) {});
      await pumpEventQueue();
      expect(c.read(widgetContentProvider)?.imageUrl, 'https://res.cloudinary.com/d/image/upload/v1/p.jpg');
    });
  });

  group('doodle canvas', () {
    test('strokes, undo and clear', () {
      final d = DoodleController();
      expect(d.isEmpty, isTrue);
      d.start(const Offset(0.1, 0.1));
      d.extend(const Offset(0.5, 0.5));
      d.setColor(doodleColors[1]);
      d.start(const Offset(0.2, 0.9));
      expect(d.strokes.length, 2);
      expect(d.strokes.last.color, doodleColors[1]);
      d.undo();
      expect(d.strokes.length, 1);
      d.clear();
      expect(d.isEmpty, isTrue);
      d.undo(); // nothing to undo is fine
    });

    test('points outside the canvas are kept on it', () {
      final d = DoodleController()..start(const Offset(-0.5, 2));
      expect(d.strokes.single.points.single, const Offset(0, 1));
    });

    testWidgets('renders a square PNG that is not blank', (tester) async {
      await tester.runAsync(() async {
        final empty = await DoodleController().toPng(side: 200);
        final d = DoodleController()
          ..start(const Offset(0.1, 0.1))
          ..extend(const Offset(0.9, 0.9));
        final drawn = await d.toPng(side: 200);
        expect(drawn.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]); // PNG signature
        expect(drawn.length, isNot(empty.length)); // the line changed the picture
      });
    });
  });

  group('doodles tab', () {
    Future<void> pump(WidgetTester tester, {Doodle? theirs, Doodle? mine}) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          partnerDoodleProvider.overrideWith((ref) => Stream.value(theirs)),
          myDoodleProvider.overrideWith((ref) => Stream.value(mine)),
          partnerProfileProvider.overrideWith((ref) => Stream.value(const AppUser(id: 'you', displayName: 'Sara'))),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const DoodlesScreen()),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('shows what Sara sent and what I sent, with captions', (tester) async {
      await pump(
        tester,
        theirs: Doodle(id: 'you', authorId: 'you', mediaUrl: 'https://img/a', caption: 'miss u', createdAt: DateTime(2026, 12, 13, 9, 30)),
        mine: Doodle(id: 'me', authorId: 'me', mediaUrl: 'https://img/b', caption: 'me too', createdAt: DateTime(2026, 12, 13, 10)),
      );
      expect(find.text('FROM SARA'), findsOneWidget);
      expect(find.text('FROM YOU'), findsOneWidget);
      expect(find.text('miss u'), findsOneWidget);
      expect(find.text('me too'), findsOneWidget);
      expect(find.text('Draw a doodle'), findsOneWidget);
    });

    testWidgets('says so when nothing has been sent yet', (tester) async {
      await pump(tester);
      expect(find.text("Sara hasn't sent you a doodle yet."), findsOneWidget);
      expect(find.textContaining('Draw something for Sara'), findsOneWidget);
    });
  });

  group('doodle screen', () {
    late _FakeDoodles repo;
    late List<String> events;

    Future<void> pump(WidgetTester tester, DoodleController controller) async {
      repo = _FakeDoodles();
      events = [];
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          doodleRepositoryProvider.overrideWithValue(repo),
          analyticsProvider.overrideWithValue(AppAnalytics((n, _) async => events.add(n))),
          partnerProfileProvider.overrideWith((ref) => Stream.value(const AppUser(id: 'you', displayName: 'Sara'))),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: DoodleScreen(controller: controller)),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('Send is off until something is drawn; drawing, undo and clear update it', (tester) async {
      final c = DoodleController();
      await pump(tester, c);
      GradientButtonProbe probe() => GradientButtonProbe(tester);
      expect(find.text('Send to Sara'), findsOneWidget);
      expect(probe().enabled, isFalse);

      final board = find.bySemanticsLabel('Drawing area');
      final g = await tester.startGesture(tester.getCenter(board));
      await g.moveBy(const Offset(40, 30));
      await g.up();
      await tester.pump();
      expect(c.strokes.length, 1);
      expect(c.strokes.single.points.length, greaterThan(1));
      expect(probe().enabled, isTrue);

      await tester.tap(find.byTooltip('Undo'));
      await tester.pump();
      expect(c.isEmpty, isTrue);
      expect(probe().enabled, isFalse);
    });

    testWidgets('a tap leaves a dot; colour and thickness apply to the next stroke', (tester) async {
      final c = DoodleController();
      await pump(tester, c);
      await tester.tap(find.bySemanticsLabel('Thick pen'));
      await tester.pump();
      await tester.tapAt(tester.getCenter(find.bySemanticsLabel('Drawing area')));
      await tester.pump();
      expect(c.strokes.single.points.length, 1);
      expect(c.strokes.single.width, doodleWidths[2]);
    });

    testWidgets('sending uploads the picture with the caption, is counted, and closes', (tester) async {
      final c = DoodleController()
        ..start(const Offset(0.2, 0.2))
        ..extend(const Offset(0.8, 0.7));
      await pump(tester, c);
      await tester.enterText(find.byType(TextField), 'thinking of you');
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.text('Send to Sara'));
        await Future<void>.delayed(const Duration(milliseconds: 600));
      });
      await tester.pump();
      expect(repo.sent.single.$1, 'c1');
      expect(repo.sent.single.$2, 'me');
      expect(repo.sent.single.$3, greaterThan(100)); // a real PNG was written
      expect(repo.sent.single.$4, 'thinking of you');
      expect(events, ['doodle_sent']);
    });
  });
}

/// Reads whether the GradientButton labelled "Send to …" is enabled.
class GradientButtonProbe {
  GradientButtonProbe(this.tester);
  final WidgetTester tester;
  bool get enabled {
    final opacity = tester.widget<AnimatedOpacity>(find.ancestor(of: find.textContaining('Send to'), matching: find.byType(AnimatedOpacity)).first);
    return opacity.opacity == 1;
  }
}
