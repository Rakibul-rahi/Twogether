import 'package:couple/features/quiz/application/quiz_providers.dart';
import 'package:couple/features/quiz/domain/quiz_session.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/utils/cloudinary_url.dart';
import 'package:couple/core/widgets/network_photo.dart';
import 'package:couple/features/album/application/album_providers.dart';
import 'package:couple/features/album/data/album_repository.dart';
import 'package:couple/features/album/domain/album.dart';
import 'package:couple/features/album/presentation/album_detail_screen.dart';
import 'package:couple/features/album/presentation/albums_screen.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/couple/domain/couple.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:couple/features/timeline/application/timeline_providers.dart';
import 'package:couple/features/timeline/data/timeline_repository.dart';
import 'package:couple/features/timeline/domain/milestone.dart';
import 'package:couple/features/timeline/presentation/timeline_screen.dart';
import 'package:couple/features/memories/presentation/memories_screen.dart';
import 'package:couple/features/together/presentation/together_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAlbums implements AlbumRepository {
  final created = <String>[];
  final renamed = <(String, String)>[];
  final deletedAlbums = <String>[];
  final deletedPhotos = <String>[];
  bool fail = false;

  @override
  Future<String> createAlbum(String coupleId, String uid, String name) async {
    if (fail) throw Exception('offline');
    created.add(name);
    return 'new1';
  }

  @override
  Future<void> renameAlbum(String coupleId, String albumId, String name) async => renamed.add((albumId, name));

  @override
  Future<void> deleteAlbum(String coupleId, String albumId) async => deletedAlbums.add(albumId);

  @override
  Future<void> deletePhoto(String coupleId, String albumId, String photoId) async => deletedPhotos.add(photoId);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTimeline implements TimelineRepository {
  final added = <(String, DateTime, String?)>[];
  final updated = <(String, String)>[];
  final deleted = <String>[];

  @override
  Future<void> add(String coupleId, String uid, {required String title, required DateTime date, String? note, String? photoUrl}) async =>
      added.add((title, date, note));

  @override
  Future<void> update(String coupleId, String id, {required String title, required DateTime date, String? note, String? photoUrl}) async =>
      updated.add((id, title));

  @override
  Future<void> delete(String coupleId, String id) async => deleted.add(id);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _url = 'https://res.cloudinary.com/demo/image/upload/v1/couples/c1/albums/a1/p1.jpg';
Album album(String id, String name) => Album(id: id, name: name, createdBy: 'me');
AlbumPhoto photo(String id, {String? caption}) => AlbumPhoto(id: id, authorId: 'me', mediaUrl: _url.replaceFirst('p1', id), caption: caption);

void main() {
  setUpAll(() => NetworkPhoto.testMode = true);
  tearDownAll(() => NetworkPhoto.testMode = false);

  group('Cloudinary URLs', () {
    test('squares and fits insert the transformation after /upload/', () {
      expect(cloudinarySquare(_url, 400), 'https://res.cloudinary.com/demo/image/upload/c_fill,w_400,h_400,q_auto,f_auto/v1/couples/c1/albums/a1/p1.jpg');
      expect(cloudinaryFit(_url, 1600), contains('/upload/c_limit,w_1600,q_auto,f_auto/v1/'));
    });
    test('other hosts and videos are left alone', () {
      expect(cloudinarySquare('https://example.com/a.jpg', 400), 'https://example.com/a.jpg');
      const video = 'https://res.cloudinary.com/demo/video/upload/v1/a.mp4';
      expect(cloudinarySquare(video, 400), video);
    });
  });

  group('buildTimeline', () {
    final now = DateTime(2026, 12, 12);
    Milestone m(String id, DateTime d) => Milestone(id: id, title: id, date: d);

    test('next visit first, then newest to oldest, with the start date as part of the story', () {
      final out = buildTimeline(
        milestones: [m('a', DateTime(2024, 2, 14)), m('b', DateTime(2025, 6, 1))],
        relationshipStart: DateTime(2024, 1, 1),
        nextVisitAt: DateTime(2027, 1, 4),
        now: now,
      );
      expect(out.map((e) => e.title), ['Next time together', 'b', 'a', 'We became a couple']);
      expect(out.first.kind, EntryKind.upcoming);
      expect(out.last.kind, EntryKind.start);
    });

    test('a visit date in the past is not shown; nothing at all is an empty list', () {
      expect(buildTimeline(milestones: const [], nextVisitAt: DateTime(2026, 1, 1), now: now), isEmpty);
    });

    test('a milestone before the start date sorts before it', () {
      final out = buildTimeline(milestones: [m('earlier', DateTime(2023, 5, 5))], relationshipStart: DateTime(2024, 1, 1), now: now);
      expect(out.map((e) => e.title), ['We became a couple', 'earlier']);
    });
  });

  group('Albums screens', () {
    late _FakeAlbums repo;
    late List<String> events;

    Future<void> pump(WidgetTester tester, Widget screen, {List<Album> albums = const [], Map<String, List<AlbumPhoto>> photos = const {}}) async {
      repo = _FakeAlbums();
      events = [];
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          albumRepositoryProvider.overrideWithValue(repo),
          analyticsProvider.overrideWithValue(AppAnalytics((n, _) async => events.add(n))),
          albumsProvider.overrideWith((ref) => Stream.value(albums)),
          albumCoverProvider.overrideWith((ref, id) => Stream.value(photos[id]?.firstOrNull)),
          albumPhotosProvider.overrideWith((ref, id) => Stream.value(photos[id] ?? const [])),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: GoRouter(routes: [
            GoRoute(path: '/', builder: (_, _) => screen),
            GoRoute(path: '/albums/:id', builder: (_, s) => Scaffold(body: Text('opened ${s.pathParameters['id']}'))),
          ]),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('no albums: an invitation to create the first one', (tester) async {
      await pump(tester, const AlbumsScreen());
      expect(find.text('Your first album'), findsOneWidget);
      expect(find.text('Create an album'), findsOneWidget);
    });

    testWidgets('lists albums by name', (tester) async {
      await pump(tester, const AlbumsScreen(), albums: [album('a1', 'Paris'), album('a2', 'Home')], photos: {'a1': [photo('p1')]});
      expect(find.text('Paris'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Your first album'), findsNothing);
    });

    testWidgets('creating an album needs a name, saves it and is counted', (tester) async {
      await pump(tester, const AlbumsScreen());
      await tester.tap(find.byTooltip('New album'));
      await tester.pumpAndSettle();
      // Create is disabled until a name is typed.
      expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Create')).onPressed, isNull);
      await tester.enterText(find.byType(TextField), '  Paris trip ');
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Create'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(repo.created, ['Paris trip']);
      expect(events, ['album_created']);
      await tester.pumpAndSettle();
      expect(find.text('opened new1'), findsOneWidget); // goes straight into the new album
    });

    testWidgets('a failed create says so kindly, without the exception', (tester) async {
      await pump(tester, const AlbumsScreen());
      repo.fail = true;
      await tester.tap(find.byTooltip('New album'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Trip');
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Create'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(events, isEmpty);
    });

    testWidgets('album detail with no photos shows an empty state', (tester) async {
      await pump(tester, const AlbumDetailScreen(albumId: 'a1'), albums: [album('a1', 'Paris')]);
      expect(find.text('Paris'), findsOneWidget);
      expect(find.text('Nothing here yet'), findsOneWidget);
    });

    testWidgets('album detail shows a grid of photos and the add button', (tester) async {
      await pump(tester, const AlbumDetailScreen(albumId: 'a1'), albums: [album('a1', 'Paris')], photos: {'a1': [photo('p1'), photo('p2'), photo('p3')]});
      expect(find.byType(NetworkPhoto), findsNWidgets(3));
      expect(find.text('Add photos'), findsOneWidget);
    });

    testWidgets('renaming and deleting an album go through the repository (delete asks first)', (tester) async {
      await pump(tester, const AlbumDetailScreen(albumId: 'a1'), albums: [album('a1', 'Paris')]);
      await tester.tap(find.byTooltip('Album options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Paris 2026');
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pumpAndSettle();
      expect(repo.renamed, [('a1', 'Paris 2026')]);

      await tester.tap(find.byTooltip('Album options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete album'));
      await tester.pumpAndSettle();
      expect(find.textContaining('can\'t be undone'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repo.deletedAlbums, isEmpty);
    });
  });

  group('Timeline screen', () {
    late _FakeTimeline repo;
    late List<String> events;

    Future<void> pump(WidgetTester tester, Widget screen, {List<Milestone> milestones = const [], Couple? couple}) async {
      repo = _FakeTimeline();
      events = [];
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          timelineRepositoryProvider.overrideWithValue(repo),
          analyticsProvider.overrideWithValue(AppAnalytics((n, _) async => events.add(n))),
          milestonesProvider.overrideWith((ref) => Stream.value(milestones)),
          currentCoupleProvider.overrideWith((ref) => Stream.value(couple)),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: screen),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('empty: invites the first milestone', (tester) async {
      await pump(tester, const TimelineScreen(), couple: const Couple(id: 'c1', members: ['me', 'you']));
      expect(find.text('Your story starts here'), findsOneWidget);
    });

    testWidgets('shows years, milestones, the start date and the next visit', (tester) async {
      await pump(
        tester,
        const TimelineScreen(),
        milestones: [
          Milestone(id: 'm1', title: 'First date', date: DateTime(2024, 2, 14), note: 'Coffee and rain'),
          Milestone(id: 'm2', title: 'Met in Rome', date: DateTime(2025, 6, 1)),
        ],
        couple: Couple(id: 'c1', members: const ['me', 'you'], relationshipStart: DateTime(2024, 1, 1), nextVisitAt: DateTime.now().add(const Duration(days: 30))),
      );
      for (final t in ['Coming up', 'Next time together', '2025', 'Met in Rome', '2024', 'First date', 'Coffee and rain', 'We became a couple']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
    });

    testWidgets('adding a milestone needs a title, saves, and is counted', (tester) async {
      await pump(tester, const TimelineScreen(), couple: const Couple(id: 'c1', members: ['me', 'you']));
      await tester.tap(find.byTooltip('Add a milestone'));
      await tester.pumpAndSettle();
      expect(find.text('New milestone'), findsOneWidget);
      // The add button is disabled with no title.
      expect(find.widgetWithText(FilledButton, 'Add to timeline'), findsNothing); // it's our GradientButton, not a Material button
      await tester.tap(find.text('Add to timeline'));
      await tester.pump();
      expect(repo.added, isEmpty);

      await tester.enterText(find.byType(TextField).first, 'First kiss');
      await tester.pump();
      await tester.tap(find.text('Add to timeline'));
      await tester.pumpAndSettle();
      expect(repo.added.single.$1, 'First kiss');
      expect(events, ['milestone_added']);
      expect(find.text('New milestone'), findsNothing); // closed
    });

    testWidgets('editing saves changes (not counted as new); removing asks first', (tester) async {
      final m = Milestone(id: 'm1', title: 'First date', date: DateTime(2024, 2, 14));
      await pump(tester, const TimelineScreen(), milestones: [m], couple: const Couple(id: 'c1', members: ['me', 'you']));
      await tester.tap(find.text('First date'));
      await tester.pumpAndSettle();
      expect(find.text('Edit milestone'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Our first date');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(repo.updated, [('m1', 'Our first date')]);
      expect(events, isEmpty);

      await tester.tap(find.text('First date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove milestone'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repo.deleted, isEmpty);
      await tester.tap(find.text('Remove milestone'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Remove'));
      await tester.pumpAndSettle();
      expect(repo.deleted, ['m1']);
    });
  });

  group('Memories and Together tabs', () {
    testWidgets('Memories shows the albums and timeline previews with real counts', (tester) async {
      tester.view.physicalSize = const Size(780, 3600); // tall enough to build every card
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          currentUserProfileProvider.overrideWith((ref) => Stream.value(const AppUser(id: 'me', displayName: 'Me', coupleId: 'c1'))),
          partnerProfileProvider.overrideWith((ref) => Stream.value(const AppUser(id: 'you', displayName: 'Sara', coupleId: 'c1'))),
          albumsProvider.overrideWith((ref) => Stream.value([album('a1', 'Paris'), album('a2', 'Home')])),
          albumCoverProvider.overrideWith((ref, id) => Stream.value(photo('p1'))),
          milestonesProvider.overrideWith((ref) => Stream.value([Milestone(id: 'm1', title: 'First date', date: DateTime(2024, 2, 14))])),
          currentCoupleProvider.overrideWith((ref) => Stream.value(const Couple(id: 'c1', members: ['me', 'you']))),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const MemoriesScreen()),
      ));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.text('OUR TIMELINE'), findsOneWidget);
      expect(find.text('PHOTO ALBUMS'), findsOneWidget);
      expect(find.text('Our photos'), findsOneWidget);
      expect(find.text('2 albums shared between you'), findsOneWidget);
      expect(find.text('Our story'), findsOneWidget);
      expect(find.text('First date'), findsOneWidget);
    });

    testWidgets('Together no longer has the albums and timeline; it keeps the quizzes', (tester) async {
      tester.view.physicalSize = const Size(780, 3600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          currentUserProfileProvider.overrideWith((ref) => Stream.value(const AppUser(id: 'me', displayName: 'Me', coupleId: 'c1'))),
          partnerProfileProvider.overrideWith((ref) => Stream.value(const AppUser(id: 'you', displayName: 'Sara', coupleId: 'c1'))),
          quizSessionsProvider.overrideWith(
            (ref) => Stream.value([
              QuizSession(id: 'q1', quizId: 'deep_talk_v1', quizTitle: 'Deep talk', questionCount: 8, invitedBy: 'you', createdAt: DateTime.now()),
            ]),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const TogetherScreen()),
      ));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.text('Our photos'), findsNothing);
      expect(find.text('Our story'), findsNothing);
      expect(find.text('How alike are you?'), findsOneWidget);
      expect(find.text('1 waiting for you'), findsOneWidget);
    });
  });
}
