// Developer tool, not a real test: renders Home to PNGs so the design can be reviewed.
// Run: flutter test test/tool/render_home_test.dart --dart-define=OUT=<dir>
import 'dart:io';
import 'dart:ui' as ui;

import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/widgets/animated_gradient_background.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/couple/domain/couple.dart';
import 'package:couple/features/home/presentation/home_screen.dart';
import 'package:couple/features/letters/application/letters_providers.dart';
import 'package:couple/features/moments/application/moments_providers.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const out = String.fromEnvironment('OUT');

Future<void> loadFonts() async {
  for (final (family, asset) in [('Fraunces', 'assets/fonts/Fraunces.ttf'), ('Inter', 'assets/fonts/Inter.ttf')]) {
    final loader = FontLoader(family)..addFont(rootBundle.load(asset));
    await loader.load();
  }
  const icons = 'E:/Softwares/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf';
  if (File(icons).existsSync()) {
    final bytes = File(icons).readAsBytesSync();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}

void main() {
  for (final dark in [false, true]) {
    for (final moodKey in [for (final m in Mood.values) m.key, null]) {
      testWidgets('render home ${dark ? 'dark' : 'light'} ${moodKey ?? 'none'}', (tester) async {
        if (out.isEmpty) return;
        await loadFonts();
        tester.view.physicalSize = const Size(780, 2300);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final now = DateTime.now();
        AppUser u(String id, String name, {String? mood}) => AppUser(
            id: id, displayName: name, coupleId: 'c1', utcOffsetMinutes: 330, sleepStartMinutes: 23 * 60, sleepEndMinutes: 7 * 60,
            lastActiveAt: now.subtract(const Duration(minutes: 12)), mood: mood, moodUpdatedAt: mood == null ? null : now.subtract(const Duration(hours: 2)));
        final mood = Mood.fromKey(moodKey);
        final key = GlobalKey();
        await tester.pumpWidget(ProviderScope(
          overrides: [
            currentUidProvider.overrideWithValue('me'),
            currentCoupleIdProvider.overrideWithValue('c1'),
            currentUserProfileProvider.overrideWith((ref) => Stream.value(u('me', 'Rakib', mood: moodKey == 'calm' ? 'loved' : 'calm'))),
            partnerProfileProvider.overrideWith((ref) => Stream.value(u('you', 'Sara Ahmed', mood: moodKey))),
            currentCoupleProvider.overrideWith((ref) => Stream.value(Couple(id: 'c1', members: const ['me', 'you'],
                relationshipStart: now.subtract(const Duration(days: 412)), nextVisitAt: now.add(const Duration(days: 23, hours: 4))))),
            latestPartnerMomentProvider.overrideWith((ref) => Stream.value(null)),
            inviteLetterProvider.overrideWithValue(null),
          ],
          child: RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: dark ? AppTheme.dark(MoodTheme.forMood(mood)) : AppTheme.light(MoodTheme.forMood(mood)),
              builder: (c, child) => AnimatedGradientBackground(child: child!),
              home: const HomeScreen(),
            ),
          ),
        ));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        await tester.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
          File('$out/home_${dark ? 'dark' : 'light'}_${moodKey ?? 'none'}.png').writeAsBytesSync(bytes.buffer.asUint8List());
        });
      });
    }
  }
}
