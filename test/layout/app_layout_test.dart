// Every screen of the app on every kind of phone and tablet (and with big system text, the keyboard up, and
// long names and titles): nothing overflows, overlaps, is cut off, or breaks in the middle of a word.
//
// --dart-define=OUT=<dir> writes what each looks like; --dart-define=ONLY=home runs the matching screens.
import 'dart:async';

import 'package:couple/app/splash_screen.dart';
import 'package:couple/core/widgets/access_gate.dart';
import 'package:couple/core/widgets/network_photo.dart';
import 'package:couple/features/album/domain/album.dart';
import 'package:couple/features/album/presentation/album_detail_screen.dart';
import 'package:couple/features/album/presentation/album_photo_picker.dart';
import 'package:couple/features/album/presentation/albums_screen.dart';
import 'package:couple/features/album/presentation/photo_viewer.dart';
import 'package:couple/features/auth/presentation/sign_in_screen.dart';
import 'package:couple/features/chat/presentation/chat_screen.dart';
import 'package:couple/features/chat/presentation/widgets/chat_photo_viewer.dart';
import 'package:couple/features/home/presentation/widgets/home_cards.dart';
import 'package:couple/features/letters/presentation/letters_screen.dart';
import 'package:couple/features/letters/presentation/write_letter_screen.dart';
import 'package:couple/features/moments/presentation/moments_screen.dart';
import 'package:couple/features/onboarding/presentation/onboarding_screen.dart';
import 'package:couple/features/pairing/presentation/pairing_screen.dart';
import 'package:couple/features/quiz/presentation/quiz_hub_screen.dart';
import 'package:couple/features/quiz/presentation/quiz_result_screen.dart';
import 'package:couple/features/quiz/presentation/widgets/quiz_cards.dart';
import 'package:couple/features/settings/presentation/settings_screen.dart';
import 'package:couple/features/together/presentation/together_screen.dart';
import 'package:couple/features/wrapped/presentation/wrapped_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../contrast_helper.dart';
import '../layout_helper.dart';
import '../scenes/app_scenes.dart';
import 'shots.dart';

const _tabs = ['home', 'together', 'moments', 'chat', 'memories'];

Future<void> _tap(WidgetTester t, Finder f) async =>
    t.tap(await reach(t, f), warnIfMissed: false);

/// The sheets, dialogs and steps that the scenes shared with the contrast test leave out.
final _more = <String, AppScene>{
  'home_question_sheet': AppScene(
    blankPage,
    act: (t) async => unawaited(showQuestionSheet(pageContext(t))),
  ),
  'home_question_sheet_new': AppScene(
    blankPage,
    empty: true,
    act: (t) async => unawaited(showQuestionSheet(pageContext(t))),
  ),
  'together_guest': AppScene(
    () => const TogetherScreen(),
    access: Access.guest,
    empty: true,
  ),
  'moments_guest': AppScene(
    () => const MomentsScreen(),
    access: Access.guest,
    empty: true,
  ),
  'chat_guest': AppScene(
    () => const ChatScreen(),
    access: Access.guest,
    empty: true,
  ),
  'moments_add_sheet': AppScene(
    () => const MomentsScreen(),
    empty: true,
    act: (t) => _tap(t, find.text('Share a moment')),
  ),
  'moments_reaction_sheet': AppScene(
    () => const MomentsScreen(),
    act: (t) => _tap(t, find.text('Change')),
  ),
  'chat_attach_sheet': AppScene(
    () => const ChatScreen(),
    act: (t) => _tap(t, find.byTooltip('Send a photo')),
  ),
  'chat_actions_sheet': AppScene(
    () => const ChatScreen(),
    act: (t) async =>
        t.longPress(find.text('call me later?').first, warnIfMissed: false),
  ),
  'chat_photo': AppScene(
    blankPage,
    act: (t) async =>
        unawaited(openChatPhoto(pageContext(t), url: 'https://x/p.jpg')),
  ),
  'album_picker': AppScene(
    blankPage,
    act: (t) async => unawaited(pickAlbumPhoto(pageContext(t))),
  ),
  'album_picker_photos': AppScene(
    blankPage,
    act: (t) async {
      unawaited(pickAlbumPhoto(pageContext(t)));
      await t.pumpAndSettle();
      await _tap(t, find.textContaining('Paris'));
    },
  ),
  'album_add_sheet': AppScene(
    () => const AlbumDetailScreen(albumId: 'a1'),
    empty: true,
    act: (t) => _tap(t, find.text('Add photos')),
  ),
  'album_name': AppScene(
    blankPage,
    act: (t) async => unawaited(
      askAlbumName(pageContext(t), title: 'Rename album', confirm: 'Save'),
    ),
  ),
  'photo': AppScene(
    blankPage,
    act: (t) async => unawaited(
      openPhotoViewer(
        pageContext(t),
        albumId: 'a1',
        photos: const [
          AlbumPhoto(id: 'p1', authorId: 'me', mediaUrl: 'https://x/p.jpg'),
        ],
        initialIndex: 0,
      ),
    ),
  ),
  'quiz_invite': AppScene(
    () => const QuizHubScreen(),
    act: (t) => _tap(t, find.byType(QuizPickCard)),
  ),
  'quiz_waiting': AppScene(() => const QuizResultScreen(sessionId: 'q2')),
  'quiz_expired': AppScene(() => const QuizResultScreen(sessionId: 'q4')),
  'pairing_enter': AppScene(
    () => const PairingScreen(),
    access: Access.signedIn,
    empty: true,
    act: (t) => _tap(t, find.text('Enter a code')),
  ),
  'pairing_new': AppScene(
    () => const PairingScreen(),
    access: Access.signedIn,
    empty: true,
    act: (t) => _tap(t, find.textContaining('Make a new code')),
  ),
  'sign_in_existing': AppScene(
    () => const SignInScreen(),
    access: Access.guest,
    empty: true,
    act: (t) => _tap(t, find.text('I already have an account')),
  ),
  'onboarding_about': AppScene(
    () => const OnboardingScreen(utcOffset: Duration(hours: 6)),
    access: Access.signedIn,
    empty: true,
    act: (t) => _tap(t, find.text('Skip')),
  ),
  'onboarding_notify': AppScene(
    () => const OnboardingScreen(utcOffset: Duration(hours: 6)),
    access: Access.signedIn,
    empty: true,
    act: (t) async {
      await _tap(t, find.text('Skip'));
      await t.pumpAndSettle();
      final page = find.byType(PageView);
      (t.widget(page) as PageView).controller!.jumpToPage(4);
    },
  ),
  'wrapped_last': AppScene(
    () => const WrappedScreen(),
    act: (t) async {
      while (find.text('Next').evaluate().isNotEmpty) {
        await _tap(t, find.text('Next'));
        await t.pumpAndSettle();
      }
    },
  ),
  'write_letter_date': AppScene(
    () => const WriteLetterScreen(),
    act: (t) => _tap(t, find.text('On a date')),
  ),
  'letters_from': AppScene(
    () => const LettersScreen(),
    act: (t) => _tap(t, find.text('From you')),
  ),
  'settings_name': AppScene(
    () => const SettingsScreen(),
    act: (t) => _tap(t, find.text('Name')),
  ),
  'settings_unpair': AppScene(
    () => const SettingsScreen(),
    act: (t) => _tap(t, find.text('Unpair')),
  ),
  'splash': AppScene(
    () => const SplashScreen(message: 'Creating your account…'),
  ),
};

void main() {
  setUpAll(() => loadFonts(icons: true));
  for (final MapEntry(key: name, value: scene) in {
    ...appScenes,
    ..._more,
  }.entries) {
    if (name == 'widgets') continue; // not a screen
    if (!name.contains(only)) continue;
    testWidgets('$name fits every screen', (tester) async {
      NetworkPhoto.testMode = true;
      addTearDown(() => NetworkPhoto.testMode = false);
      final problems = <String>[];
      for (final d in devices) {
        SharedPreferences.setMockInitialValues({});
        d.apply(tester);
        Future<void> settle([int n = 6]) async {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 2)),
          );
          for (var i = 0; i < n; i++) {
            await tester.pump(const Duration(milliseconds: 350));
          }
        }

        var skipped = false;
        final found = <String>[];
        found.addAll(
          await collectOverflows(() async {
            final key = await pumpAppScene(
              tester,
              scene,
              partner: 'Maximiliana',
              me: 'Christopher',
              long: true,
              tabs: _tabs.any(name.startsWith),
            );
            await settle(12);
            if (scene.act != null) {
              await scene.act!(tester);
              await settle(4);
            }
            if (skipped = !applies(d)) return;
            found.addAll(
              await badLayoutAllTheWayDown(
                tester,
                settle,
                shot: (p) => shoot(tester, key, '${name}_${d.name}_$p'),
              ),
            );
          }),
        );
        if (!skipped) {
          problems.addAll(found.toSet().map((p) => '${d.name}: $p'));
        }
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}
