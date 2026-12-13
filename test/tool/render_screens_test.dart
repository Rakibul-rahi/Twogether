// Developer tool, not a real test: renders the Together / Albums / Timeline screens to PNGs.
// Run: flutter test test/tool/render_screens_test.dart --dart-define=OUT=<dir>
import 'dart:io';
import 'dart:ui' as ui;

import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/widgets/animated_gradient_background.dart';
import 'package:couple/core/widgets/network_photo.dart';
import 'package:couple/features/album/application/album_providers.dart';
import 'package:couple/features/album/domain/album.dart';
import 'package:couple/features/album/presentation/album_detail_screen.dart';
import 'package:couple/features/album/presentation/albums_screen.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/couple/domain/couple.dart';
import 'package:couple/features/doodle/domain/doodle_canvas.dart';
import 'package:couple/features/doodle/presentation/doodle_screen.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:couple/features/timeline/application/timeline_providers.dart';
import 'package:couple/features/timeline/domain/milestone.dart';
import 'package:couple/features/timeline/presentation/milestone_editor.dart';
import 'package:couple/features/timeline/presentation/timeline_screen.dart';
import 'package:couple/features/together/presentation/together_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const out = String.fromEnvironment('OUT');

Future<void> loadFonts() async {
  for (final (family, asset) in [('Fraunces', 'assets/fonts/Fraunces.ttf'), ('Inter', 'assets/fonts/Inter.ttf')]) {
    await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
  }
  const icons = 'E:/Softwares/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf';
  if (File(icons).existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(File(icons).readAsBytesSync())))).load();
  }
}

void main() {
  const url = 'https://res.cloudinary.com/demo/image/upload/v1/couples/c1/albums/a1/p1.jpg';
  final now = DateTime.now();
  final screens = <String, Widget Function()>{
    'together': () => const TogetherScreen(),
    'albums': () => const AlbumsScreen(),
    'album_detail': () => const AlbumDetailScreen(albumId: 'a1'),
    'timeline': () => const TimelineScreen(),
    'doodle': () => DoodleScreen(controller: DoodleController()..setColor(doodleColors[1])..start(const Offset(0.2, 0.3))..extend(const Offset(0.4, 0.6))..extend(const Offset(0.6, 0.35))..extend(const Offset(0.8, 0.65))),
  };

  for (final dark in [false, true]) {
    for (final entry in screens.entries) {
      testWidgets('render ${entry.key} ${dark ? 'dark' : 'light'}', (tester) async {
        if (out.isEmpty) return;
        NetworkPhoto.testMode = true;
        await loadFonts();
        tester.view.physicalSize = const Size(780, 1688);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        addTearDown(() => NetworkPhoto.testMode = false);
        final key = GlobalKey();
        AppUser u(String id, String name) => AppUser(id: id, displayName: name, coupleId: 'c1');
        final mood = MoodTheme.forMood(Mood.calm);
        await tester.pumpWidget(ProviderScope(
          overrides: [
            currentUidProvider.overrideWithValue('me'),
            currentCoupleIdProvider.overrideWithValue('c1'),
            currentUserProfileProvider.overrideWith((ref) => Stream.value(u('me', 'Rakib'))),
            partnerProfileProvider.overrideWith((ref) => Stream.value(u('you', 'Sara'))),
            currentCoupleProvider.overrideWith((ref) => Stream.value(Couple(id: 'c1', members: const ['me', 'you'], relationshipStart: DateTime(2024, 1, 1), nextVisitAt: now.add(const Duration(days: 23))))),
            albumsProvider.overrideWith((ref) => Stream.value(const [Album(id: 'a1', name: 'Paris, summer 2026'), Album(id: 'a2', name: 'Home'), Album(id: 'a3', name: 'Rome')])),
            albumCoverProvider.overrideWith((ref, id) => Stream.value(id == 'a3' ? null : const AlbumPhoto(id: 'p1', authorId: 'me', mediaUrl: url))),
            albumPhotosProvider.overrideWith((ref, id) => Stream.value([for (var i = 0; i < 14; i++) AlbumPhoto(id: 'p$i', authorId: 'me', mediaUrl: url.replaceFirst('p1', 'p$i'))])),
            milestonesProvider.overrideWith((ref) => Stream.value([
                  Milestone(id: 'm1', title: 'First date', date: DateTime(2024, 2, 14), note: 'Coffee, rain, and two hours that felt like ten minutes.'),
                  Milestone(id: 'm2', title: 'Met in Rome', date: DateTime(2025, 6, 1), photoUrl: url),
                  Milestone(id: 'm3', title: 'Moved in together', date: DateTime(2026, 3, 20)),
                ])),
          ],
          child: RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: dark ? AppTheme.dark(mood) : AppTheme.light(mood),
              builder: (c, child) => AnimatedGradientBackground(child: child!),
              home: entry.value(),
            ),
          ),
        ));
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        await tester.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1);
          File('$out/${entry.key}_${dark ? 'dark' : 'light'}.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      });
    }
  }

  testWidgets('render milestone editor', (tester) async {
    if (out.isEmpty) return;
    NetworkPhoto.testMode = true;
    await loadFonts();
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    addTearDown(() => NetworkPhoto.testMode = false);
    final key = GlobalKey();
    await tester.pumpWidget(ProviderScope(
      overrides: [currentUidProvider.overrideWithValue('me'), currentCoupleIdProvider.overrideWithValue('c1')],
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(MoodTheme.forMood(Mood.calm)),
          builder: (c, child) => AnimatedGradientBackground(child: child!),
          home: Builder(builder: (context) => Scaffold(body: Center(child: TextButton(onPressed: () => showMilestoneEditor(context), child: const Text('open'))))),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      File('$out/milestone_editor.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  });
}
