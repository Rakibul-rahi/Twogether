import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/widgets/network_photo.dart';
import 'package:couple/features/bucket/application/bucket_providers.dart';
import 'package:couple/features/bucket/domain/bucket_item.dart';
import 'package:couple/features/bucket/presentation/bucket_list_screen.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'bucket_fakes.dart';

final _t = DateTime(2026, 12, 18, 12);
const _photo =
    'https://res.cloudinary.com/demo/image/upload/v1/couples/c1/albums/a1/p1.jpg';

BucketItem _i(
  String id,
  String title, {
  BucketCategory category = BucketCategory.places,
  bool done = false,
  String by = 'me',
  String? note,
  List<String> photos = const [],
  int days = 0,
}) => BucketItem(
  id: id,
  title: title,
  category: category,
  done: done,
  note: note,
  photoUrls: photos,
  createdBy: by,
  createdAt: _t.subtract(Duration(days: days)),
  doneAt: done ? _t : null,
  doneBy: done ? 'me' : null,
);

void main() {
  late FakeBucket repo;
  late List<(String, Map<String, Object>?)> analytics;

  setUp(() {
    NetworkPhoto.testMode = true;
    repo = FakeBucket();
    analytics = [];
  });
  tearDown(() => NetworkPhoto.testMode = false);

  Future<void> pump(
    WidgetTester tester, {
    List<Override> overrides = const [],
  }) async {
    tester.view.physicalSize = const Size(780, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          partnerProfileProvider.overrideWith(
            (ref) => Stream.value(
              const AppUser(id: 'you', displayName: 'Sara Khan'),
            ),
          ),
          bucketRepositoryProvider.overrideWithValue(repo),
          analyticsProvider.overrideWithValue(
            AppAnalytics((n, p) async => analytics.add((n, p))),
          ),
          ...overrides,
        ],
        child: MaterialApp(
          theme: AppTheme.light(MoodTheme.forMood(Mood.loved)),
          home: const BucketListScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  group('the list', () {
    testWidgets('loading shows a spinner', (tester) async {
      await pump(tester);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('error: a kind message with Try again, never the raw error', (
      tester,
    ) async {
      await pump(
        tester,
        overrides: [
          bucketItemsProvider.overrideWith(
            (ref) => Stream.error(StateError('boom: secret')),
          ),
        ],
      );
      await settle(tester);
      expect(find.textContaining('boom'), findsNothing);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('empty: an invitation to add the first thing', (tester) async {
      await pump(tester);
      repo.items.add(const []);
      await settle(tester);
      expect(find.text('Your bucket list is empty'), findsOneWidget);
      expect(find.textContaining('together with Sara'), findsOneWidget);
      expect(find.text('Add something'), findsWidgets);
    });

    testWidgets('sections, progress, who added it, and the photo strip', (
      tester,
    ) async {
      await pump(tester);
      repo.items.add([
        _i('1', 'See the northern lights', note: 'In winter', days: 1),
        _i(
          '2',
          'Try ramen in Tokyo',
          category: BucketCategory.food,
          by: 'you',
          days: 2,
        ),
        _i('3', 'Visit Lisbon', done: true, photos: [_photo]),
      ]);
      await settle(tester);
      expect(find.text('TO DO'), findsOneWidget);
      expect(find.text('DONE TOGETHER'), findsOneWidget);
      expect(find.text('1 of 3 done together'), findsOneWidget);
      expect(find.text('In winter'), findsOneWidget);
      expect(find.text('Food · Sara added'), findsOneWidget);
      expect(find.text('Places'), findsWidgets);
      expect(find.byKey(const ValueKey(_photo)), findsOneWidget);
    });

    testWidgets('everything done says so', (tester) async {
      await pump(tester);
      repo.items.add([_i('1', 'A', done: true), _i('2', 'B', done: true)]);
      await settle(tester);
      expect(find.text('All 2 done together'), findsOneWidget);
      expect(find.text('TO DO'), findsNothing);
    });

    testWidgets(
      'a filter narrows the list and its progress; tapping it again clears it',
      (tester) async {
        await pump(tester);
        repo.items.add([
          _i('1', 'Lisbon'),
          _i('2', 'Ramen', category: BucketCategory.food),
          _i('3', 'Tacos', category: BucketCategory.food, done: true),
        ]);
        await settle(tester);
        await tester.tap(find.widgetWithText(ChoiceChip, 'Food'));
        await settle(tester);
        expect(find.text('Lisbon'), findsNothing);
        expect(find.text('Ramen'), findsOneWidget);
        expect(find.text('1 of 2 done together'), findsOneWidget);
        await tester.tap(find.widgetWithText(ChoiceChip, 'Food'));
        await settle(tester);
        expect(find.text('Lisbon'), findsOneWidget);
        await tester.ensureVisible(
          find.widgetWithText(ChoiceChip, 'Dreams'),
        ); // the bar scrolls sideways
        await tester.pump();
        await tester.tap(find.widgetWithText(ChoiceChip, 'Dreams'));
        await settle(tester);
        expect(find.text('Nothing under Dreams yet.'), findsOneWidget);
      },
    );
  });

  group('ticking off', () {
    testWidgets(
      'the circle ticks an item off, and tapping it again puts it back',
      (tester) async {
        await pump(tester);
        repo.items.add([_i('1', 'Lisbon'), _i('2', 'Ramen', done: true)]);
        await settle(tester);
        await tester.tap(find.bySemanticsLabel('Mark as done'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(repo.events, ['done 1']);
        expect(analytics.map((e) => e.$1), ['bucket_item_done']);
        await tester.tap(find.bySemanticsLabel('Mark as not done'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(repo.events, ['done 1', 'undone 2']);
        expect(analytics.map((e) => e.$1), [
          'bucket_item_done',
        ]); // putting back is not a completion
      },
    );

    testWidgets('a failed tick shows a friendly message, not the raw error', (
      tester,
    ) async {
      await pump(tester);
      repo.items.add([_i('1', 'Lisbon')]);
      await settle(tester);
      repo.failWith = StateError('PERMISSION_DENIED secret');
      await tester.tap(find.bySemanticsLabel('Mark as done'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(find.textContaining("Couldn't tick that off"), findsOneWidget);
      expect(find.textContaining('PERMISSION'), findsNothing);
      expect(analytics, isEmpty);
    });
  });

  group('adding and editing', () {
    testWidgets('add: pick a kind, write it, save; it is logged by kind only', (
      tester,
    ) async {
      await pump(tester);
      repo.items.add(const []);
      await settle(tester);
      await tester.tap(find.text('Add something').first);
      await settle(tester);
      expect(find.text('Add to our bucket list'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Food'));
      await tester.pump();
      await tester.enterText(
        find.widgetWithText(TextField, 'What do you want to do?'),
        '  Make pasta from scratch ',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'A few words (optional)'),
        'Sunday',
      );
      await tester.pump();
      await tester.tap(find.text('Add to the list'));
      await settle(tester);
      expect(repo.added, hasLength(1));
      expect(
        repo.added.single.title,
        '  Make pasta from scratch ',
      ); // the repository trims
      expect(repo.added.single.category, BucketCategory.food);
      expect(repo.added.single.note, 'Sunday');
      expect(analytics.single.$1, 'bucket_item_added');
      expect(analytics.single.$2, {'category': 'food'});
      expect(
        find.text('Add to our bucket list'),
        findsNothing,
      ); // the sheet closed
    });

    testWidgets('save is off until there is a title', (tester) async {
      await pump(tester);
      repo.items.add(const []);
      await settle(tester);
      await tester.tap(find.text('Add something').first);
      await settle(tester);
      await tester.tap(find.text('Add to the list'), warnIfMissed: false);
      await tester.pump();
      expect(repo.added, isEmpty);
    });

    testWidgets('an idea fills in the title with one tap', (tester) async {
      await pump(tester);
      repo.items.add(const []);
      await settle(tester);
      await tester.tap(find.text('Add something').first);
      await settle(tester);
      await tester.tap(find.text('See the northern lights'));
      await tester.pump();
      expect(
        find.widgetWithText(TextField, 'See the northern lights'),
        findsOneWidget,
      );
      expect(
        find.text('Watch the sunrise somewhere new'),
        findsNothing,
      ); // ideas go once there is a title
    });

    testWidgets('a failed save keeps the sheet and says why kindly', (
      tester,
    ) async {
      await pump(tester);
      repo.items.add(const []);
      await settle(tester);
      await tester.tap(find.text('Add something').first);
      await settle(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'What do you want to do?'),
        'Lisbon',
      );
      await tester.pump();
      repo.failWith = StateError('PERMISSION_DENIED');
      await tester.tap(find.text('Add to the list'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(find.textContaining("Couldn't save that"), findsOneWidget);
      expect(find.text('Add to our bucket list'), findsOneWidget);
      expect(analytics, isEmpty);
    });

    testWidgets(
      'edit: the sheet starts with what is there, and save updates it',
      (tester) async {
        await pump(tester);
        repo.items.add([
          _i(
            '1',
            'Lisbon',
            category: BucketCategory.dreams,
            note: 'Spring',
            photos: [_photo],
          ),
        ]);
        await settle(tester);
        await tester.tap(find.text('Lisbon'));
        await settle(tester);
        expect(find.text('Edit'), findsOneWidget);
        expect(find.widgetWithText(TextField, 'Lisbon'), findsOneWidget);
        expect(find.widgetWithText(TextField, 'Spring'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextField, 'Lisbon'),
          'Lisbon and Porto',
        );
        await tester.pump();
        await tester.tap(find.text('Save'));
        await settle(tester);
        expect(repo.updated.single.id, '1');
        expect(repo.updated.single.title, 'Lisbon and Porto');
        expect(repo.updated.single.category, BucketCategory.dreams);
        expect(repo.updated.single.photos, [_photo]);
        expect(analytics, isEmpty); // editing is not "added"
      },
    );

    testWidgets('photos can be taken off, and four is the limit', (
      tester,
    ) async {
      await pump(tester);
      final four = [for (var i = 0; i < 4; i++) '$_photo?$i'];
      repo.items.add([_i('1', 'Lisbon', photos: four)]);
      await settle(tester);
      await tester.tap(find.text('Lisbon'));
      await settle(tester);
      expect(find.text('Up to 4 photos'), findsOneWidget);
      await tester.tap(find.byTooltip('Remove photo').first);
      await tester.pump();
      expect(find.text('Add a photo from your albums'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await settle(tester);
      expect(repo.updated.single.photos, hasLength(3));
    });

    testWidgets(
      '"We did it!" ticks it off from the sheet, and "Not done yet" puts it back',
      (tester) async {
        await pump(tester);
        repo.items.add([_i('1', 'Lisbon'), _i('2', 'Ramen', done: true)]);
        await settle(tester);
        await tester.tap(find.text('Lisbon'));
        await settle(tester);
        await tester.tap(find.text('We did it!'));
        await settle(tester);
        expect(repo.events, ['done 1']);
        expect(analytics.map((e) => e.$1), ['bucket_item_done']);
        await tester.tap(find.text('Ramen'));
        await settle(tester);
        await tester.tap(find.text('Not done yet'));
        await settle(tester);
        expect(repo.events, ['done 1', 'undone 2']);
      },
    );

    testWidgets('remove asks first, and goes only on yes', (tester) async {
      await pump(tester);
      repo.items.add([_i('1', 'Lisbon')]);
      await settle(tester);
      await tester.tap(find.text('Lisbon'));
      await settle(tester);
      await tester.tap(find.text('Remove from the list'));
      await settle(tester);
      expect(find.text('Remove this from the list?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await settle(tester);
      expect(repo.events, isEmpty);
      await tester.tap(find.text('Remove from the list'));
      await settle(tester);
      await tester.tap(find.text('Remove'));
      await settle(tester);
      expect(repo.events, ['delete 1']);
    });
  });
}
