import 'dart:async';

import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/widgets/access_gate.dart';
import 'package:couple/core/widgets/network_photo.dart';
import 'package:couple/features/chat/application/chat_providers.dart';
import 'package:couple/features/chat/domain/chat_message.dart';
import 'package:couple/features/chat/presentation/chat_photo_picker.dart';
import 'package:couple/features/chat/presentation/chat_screen.dart';
import 'package:couple/features/chat/presentation/widgets/chat_composer.dart';
import 'package:couple/features/chat/presentation/widgets/chat_photo_viewer.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'chat_fakes.dart';

void main() {
  late FakeChat chat;
  late List<String> clipboard;

  setUp(() {
    chat = FakeChat();
    clipboard = [];
    NetworkPhoto.testMode = true;
    addTearDown(() => NetworkPhoto.testMode = false);
  });

  Future<void> pump(
    WidgetTester tester, {
    Access access = Access.paired,
    Brightness brightness = Brightness.light,
    bool tabVisible = true,
    List<Override> overrides = const [],
    ChatPhotoPicker? picker,
    ValueListenable<bool>? tabShown,
  }) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final moodTheme = MoodTheme.forMood(Mood.loved);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(), // a fresh set of providers on every call
        overrides: [
          accessProvider.overrideWith((ref) => access),
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          partnerIdProvider.overrideWithValue('you'),
          partnerProfileProvider.overrideWith(
            (ref) => Stream.value(
              const AppUser(id: 'you', displayName: 'Sara Khan'),
            ),
          ),
          chatRepositoryProvider.overrideWithValue(chat),
          analyticsProvider.overrideWithValue(AppAnalytics((n, p) async {})),
          chatPhotoPickerProvider.overrideWithValue(
            picker ??
                (source) async =>
                    (path: '/tmp/pic.jpg', width: 1200, height: 800),
          ),
          ...overrides,
        ],
        child: MaterialApp(
          theme: brightness == Brightness.light
              ? AppTheme.light(moodTheme)
              : AppTheme.dark(moodTheme),
          home: tabShown == null
              ? TickerMode(enabled: tabVisible, child: const ChatScreen())
              : ValueListenableBuilder<bool>(
                  valueListenable: tabShown,
                  builder: (_, shown, _) =>
                      TickerMode(enabled: shown, child: const ChatScreen()),
                ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 6; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    });
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
  }

  group('states', () {
    testWidgets(
      'a guest or unpaired person sees what chat is, not a conversation',
      (tester) async {
        await pump(tester, access: Access.guest);
        expect(find.text('Chat with your partner'), findsOneWidget);
        expect(find.byType(ChatComposer), findsNothing);
      },
    );

    testWidgets(
      'an empty chat says hello, names the partner and offers the box',
      (tester) async {
        await pump(tester);
        await settle(tester);
        expect(find.text('Say hello'), findsOneWidget);
        expect(find.textContaining('first message to Sara'), findsOneWidget);
        expect(find.widgetWithText(AppBar, 'Sara'), findsOneWidget);
        expect(find.byType(ChatComposer), findsOneWidget);
      },
    );

    testWidgets(
      'while loading there is a spinner; a failed load says so kindly and Try again is offered',
      (tester) async {
        await pump(
          tester,
          overrides: [
            chatHeadProvider.overrideWith((ref) => const Stream.empty()),
          ],
        );
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        await pump(
          tester,
          overrides: [
            chatHeadProvider.overrideWith(
              (ref) =>
                  Stream<List<ChatMessage>>.error(StateError('internal boom')),
            ),
          ],
        );
        await settle(tester);
        expect(find.textContaining('internal boom'), findsNothing);
        expect(
          find.textContaining("Couldn't load your messages"),
          findsOneWidget,
        );
        expect(find.text('Try again'), findsOneWidget);
      },
    );
  });

  group('the conversation', () {
    testWidgets(
      'shows both people\'s messages, a heading per day, and the time',
      (tester) async {
        chat.seed('a', 'you', 10, text: 'good morning');
        chat.seed('b', 'me', 70, text: 'morning you');
        chat.seed('c', 'you', 86400 + 5, text: 'next day hello'); // 2 Jan 2020
        chat.seedMany(0);
        await pump(tester);
        await settle(tester);
        expect(find.text('good morning'), findsOneWidget);
        expect(find.text('morning you'), findsOneWidget);
        expect(find.text('next day hello'), findsOneWidget);
        expect(find.text('1 JAN 2020'), findsOneWidget);
        expect(find.text('2 JAN 2020'), findsOneWidget);
        expect(find.textContaining('12:00'), findsNWidgets(2)); // a and c
        expect(
          find.textContaining('12:01'),
          findsOneWidget,
        ); // b, 70 s after midnight
      },
    );

    testWidgets(
      'a message from a newer app version shows a calm fallback, not a crash',
      (tester) async {
        chat.seed('x', 'you', 10, kind: ChatMessageKind.unknown);
        chat.seedMany(0);
        await pump(tester);
        await settle(tester);
        expect(
          find.textContaining("can't be shown in this version"),
          findsOneWidget,
        );
      },
    );

    testWidgets('it renders in dark mode too', (tester) async {
      chat.seed('a', 'you', 10, text: 'hi');
      chat.seed('b', 'me', 20, text: 'hello');
      chat.seedMany(0);
      await pump(tester, brightness: Brightness.dark);
      await settle(tester);
      expect(find.text('hello'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('writing', () {
    testWidgets(
      'Send is off for blank text; sending clears the box and shows the message as sending, then sent',
      (tester) async {
        chat.offline = true;
        await pump(tester);
        await settle(tester);
        Finder send() => find.bySemanticsLabel('Send');
        await tester.tap(send()); // nothing written
        await tester.enterText(find.byType(TextField), '   ');
        await tester.pump();
        await tester.tap(send()); // only blanks
        await settle(tester);
        expect(chat.events, isEmpty);
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          '   ',
        ); // not cleared: nothing was sent
        expect(find.text('Say hello'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'miss you');
        await tester.pump();
        await tester.tap(send());
        await settle(tester);
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty,
        );
        expect(find.text('miss you'), findsOneWidget);
        expect(find.text('Sending…'), findsOneWidget);
        expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);

        chat.goOnline();
        await settle(tester);
        expect(find.text('Sending…'), findsNothing);
        expect(find.byIcon(Icons.done_rounded), findsOneWidget);
        expect(find.text('miss you'), findsOneWidget);
      },
    );

    testWidgets(
      'text over the limit shows a counter and cannot be sent; emoji count double like the server',
      (tester) async {
        await pump(tester);
        await settle(tester);
        await tester.enterText(find.byType(TextField), 'x' * 1900);
        await tester.pump();
        expect(find.text('1900 / 2000'), findsOneWidget);
        await tester.enterText(find.byType(TextField), '💞' * 1001);
        await tester.pump();
        expect(find.text('2002 / 2000'), findsOneWidget);
        await tester.tap(find.bySemanticsLabel('Send'));
        await settle(tester);
        expect(chat.events.where((e) => e.startsWith('sendText')), isEmpty);
        // The text stays in the box: nothing is lost when it can't be sent.
        expect(
          tester
              .widget<TextField>(find.byType(TextField))
              .controller!
              .text
              .length,
          2002,
        );
        await tester.enterText(find.byType(TextField), '💞' * 1000);
        await tester.pump();
        await tester.tap(find.bySemanticsLabel('Send'));
        await settle(tester);
        expect(
          chat.events.where((e) => e.startsWith('sendText')),
          hasLength(1),
        );
      },
    );

    testWidgets(
      'a message that did not go out says so, and Retry sends it once',
      (tester) async {
        chat.failSends = StateError('permission-denied');
        await pump(tester);
        await settle(tester);
        await tester.enterText(find.byType(TextField), 'hello');
        await tester.pump();
        await tester.tap(find.bySemanticsLabel('Send'));
        await settle(tester);
        expect(find.text('Not sent'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);

        chat.failSends = null;
        await tester.tap(find.text('Retry'));
        await settle(tester);
        expect(find.text('Not sent'), findsNothing);
        expect(find.text('hello'), findsOneWidget);
        expect(
          chat.events.where((e) => e == 'sendText id1'),
          hasLength(2),
        ); // one message, tried twice
      },
    );

    testWidgets('Delete drops a message that did not go out', (tester) async {
      chat.failSends = StateError('nope');
      await pump(tester);
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'oops');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Send'));
      await settle(tester);
      await tester.tap(find.text('Delete'));
      await settle(tester);
      expect(find.text('oops'), findsNothing);
      expect(find.text('Say hello'), findsOneWidget);
    });
  });

  group('photos', () {
    testWidgets(
      'choose from gallery: the picture shows while it uploads, then as the sent photo; a tap opens it full screen',
      (tester) async {
        chat.offline = true;
        await pump(tester);
        await settle(tester);
        await tester.tap(find.byTooltip('Send a photo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Choose from gallery'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Send'));
        await settle(tester);
        expect(chat.events, contains('upload id1'));
        expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);

        chat.goOnline();
        await settle(tester);
        expect(find.byIcon(Icons.done_rounded), findsOneWidget);
        // The sent photo opens full screen, and tapping closes it.
        await tester.tap(find.byType(AspectRatio).first);
        await tester.pumpAndSettle();
        expect(find.byTooltip('Close'), findsOneWidget);
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Close'), findsNothing);
      },
    );

    testWidgets(
      'a picked photo waits in a preview: Cancel or the close button sends nothing',
      (tester) async {
        await pump(tester);
        await settle(tester);
        for (final cancel in [find.text('Cancel'), find.byTooltip('Cancel')]) {
          await tester.tap(find.byTooltip('Send a photo'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Choose from gallery'));
          await tester.pumpAndSettle();
          expect(find.byType(ChatPhotoPreview), findsOneWidget);
          expect(chat.events, isEmpty);
          await tester.tap(cancel);
          await settle(tester);
          expect(find.byType(ChatPhotoPreview), findsNothing);
          expect(chat.events, isEmpty);
        }
      },
    );

    testWidgets(
      'cancelling the picker sends nothing, and a picker failure is a friendly message',
      (tester) async {
        await pump(tester, picker: (source) async => null);
        await settle(tester);
        await tester.tap(find.byTooltip('Send a photo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Take a photo'));
        await settle(tester);
        expect(chat.events, isEmpty);

        await pump(
          tester,
          picker: (source) async => throw PlatformException(
            code: 'camera_access_denied',
            message: 'raw platform text',
          ),
        );
        await settle(tester);
        await tester.tap(find.byTooltip('Send a photo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Take a photo'));
        await settle(tester);
        expect(find.textContaining('raw platform text'), findsNothing);
        expect(find.textContaining("Couldn't pick that photo"), findsOneWidget);
        expect(chat.events, isEmpty);
      },
    );

    testWidgets(
      'a photo that failed to upload shows Not sent with Retry, and Retry sends it',
      (tester) async {
        chat.failUploads = StateError('network');
        await pump(tester);
        await settle(tester);
        await tester.tap(find.byTooltip('Send a photo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Choose from gallery'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Send'));
        await settle(tester);
        expect(find.text('Not sent'), findsOneWidget);
        chat.failUploads = null;
        await tester.tap(find.text('Retry'));
        await settle(tester);
        expect(find.text('Not sent'), findsNothing);
        expect(
          chat.events.where((e) => e == 'upload id1'),
          hasLength(2),
        ); // same id, so the same file name
        expect(find.byIcon(Icons.done_rounded), findsOneWidget);
      },
    );
  });

  group('Seen, unsend, mute', () {
    testWidgets(
      '"Seen" appears once, under my newest message the partner has read',
      (tester) async {
        chat.seed('a', 'me', 10, text: 'first');
        chat.seed('b', 'me', 20, text: 'second');
        chat.seed('c', 'me', 100, text: 'third');
        chat.seedMany(0);
        await pump(tester);
        await settle(tester);
        expect(find.text('Seen'), findsNothing);
        chat.setServerState(
          'you',
          ChatState(lastReadAt: FakeChat.base.add(const Duration(seconds: 30))),
        );
        await settle(tester);
        expect(find.text('Seen'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Seen')).dy,
          greaterThan(tester.getBottomLeft(find.text('second')).dy),
        ); // under "second"
        expect(
          tester.getTopLeft(find.text('Seen')).dy,
          lessThan(tester.getTopLeft(find.text('third')).dy),
        );
      },
    );

    testWidgets(
      'press and hold my message: Unsend asks first, then it is gone',
      (tester) async {
        chat.seed('a', 'me', 10, text: 'regret this');
        chat.seedMany(0);
        await pump(tester);
        await settle(tester);
        await tester.longPress(find.text('regret this'));
        await tester.pumpAndSettle();
        expect(find.text('Copy'), findsOneWidget);
        await tester.tap(find.text('Unsend'));
        await tester.pumpAndSettle();
        expect(find.text('Unsend this message?'), findsOneWidget);
        await tester.tap(find.text('Keep it'));
        await tester.pumpAndSettle();
        expect(find.text('regret this'), findsOneWidget);
        expect(chat.has('a'), isTrue);

        await tester.longPress(find.text('regret this'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Unsend'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, 'Unsend'));
        await settle(tester);
        expect(find.text('regret this'), findsNothing);
        expect(chat.has('a'), isFalse);
      },
    );

    testWidgets('their message can be copied but never unsent', (tester) async {
      chat.seed('a', 'you', 10, text: 'a lovely thing');
      chat.seedMany(0);
      await pump(tester);
      await settle(tester);
      await tester.longPress(find.text('a lovely thing'));
      await tester.pumpAndSettle();
      expect(find.text('Unsend'), findsNothing);
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(clipboard, ['a lovely thing']);
    });

    testWidgets('a failed unsend says so and the message stays', (
      tester,
    ) async {
      chat.seed('a', 'me', 10, text: 'stuck');
      chat.seedMany(0);
      chat.failUnsend = StateError('offline');
      await pump(tester);
      await settle(tester);
      await tester.longPress(find.text('stuck'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unsend'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Unsend'));
      await settle(tester);
      expect(find.text('stuck'), findsOneWidget);
      expect(
        find.textContaining("Couldn't unsend that message"),
        findsOneWidget,
      );
    });

    testWidgets('the bell mutes and unmutes, and says what it did', (
      tester,
    ) async {
      await pump(tester);
      await settle(tester);
      expect(find.text('Notifications muted'), findsNothing);
      await tester.tap(find.byTooltip('Mute notifications'));
      await settle(tester);
      expect(find.text('Notifications muted'), findsOneWidget);
      expect(
        find.textContaining('muted. You will still see new messages here'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Turn notifications on'));
      await settle(tester);
      expect(find.text('Notifications muted'), findsNothing);
      expect(
        chat.events,
        containsAllInOrder(['setMuted true', 'setMuted false']),
      );
    });
  });

  group('older messages', () {
    testWidgets(
      'scrolling up loads the next page, and the list keeps going to the very first message',
      (tester) async {
        chat.seedMany(75);
        await pump(tester);
        await settle(tester);
        expect(find.text('tm74'), findsOneWidget);
        expect(find.text('tm0'), findsNothing);
        final list = find.byType(ListView);
        for (var i = 0; i < 40 && find.text('tm0').evaluate().isEmpty; i++) {
          await tester.drag(list, const Offset(0, 1500));
          await settle(tester);
        }
        expect(find.text('tm0'), findsOneWidget);
        expect(chat.fetchCalls, 2); // 75 messages = the live page + two older fetches (the second one is short)
      },
    );

    testWidgets(
      'when older messages cannot be loaded there is a way to try again',
      (tester) async {
        chat.seedMany(70);
        chat.failFetch = StateError('offline');
        await pump(tester);
        await settle(tester);
        final list = find.byType(ListView);
        for (
          var i = 0;
          i < 6 &&
              find.textContaining("Couldn't load older").evaluate().isEmpty;
          i++
        ) {
          await tester.drag(list, const Offset(0, 1500));
          await settle(tester);
        }
        expect(find.textContaining("Couldn't load older"), findsOneWidget);
        chat.failFetch = null;
        await tester.ensureVisible(find.textContaining("Couldn't load older"));
        await tester.pump();
        await tester.tap(find.textContaining("Couldn't load older"));
        await settle(tester);
        expect(find.textContaining("Couldn't load older"), findsNothing);
      },
    );
  });

  group('reading', () {
    testWidgets(
      'new messages are marked read while the Chat tab is on screen',
      (tester) async {
        chat.seed('a', 'you', 10, text: 'are you there');
        chat.seedMany(0);
        await pump(tester);
        await settle(tester);
        expect(chat.events.where((e) => e == 'markRead'), hasLength(1));
      },
    );

    testWidgets(
      'not while another tab is showing, and not while the app is in the background',
      (tester) async {
        chat.seed('a', 'you', 10, text: 'are you there');
        chat.seedMany(0);
        await pump(tester, tabVisible: false);
        await settle(tester);
        expect(chat.events.where((e) => e == 'markRead'), isEmpty);
        expect(
          find.byType(ChatComposer),
          findsOneWidget,
        ); // alive, just not visible
      },
    );

    testWidgets(
      'switching to the Chat tab marks what was waiting as read, once',
      (tester) async {
        chat.seed('a', 'you', 10, text: 'waiting for you');
        chat.seedMany(0);
        final shown = ValueNotifier<bool>(false);
        addTearDown(shown.dispose);
        await pump(tester, tabShown: shown);
        await settle(tester);
        expect(chat.events.where((e) => e == 'markRead'), isEmpty);
        shown.value = true; // the person taps the Chat tab
        await settle(tester);
        expect(chat.events.where((e) => e == 'markRead'), hasLength(1));
        await settle(tester);
        expect(
          chat.events.where((e) => e == 'markRead'),
          hasLength(1),
        ); // not again and again
      },
    );

    testWidgets(
      'a message that arrives while the app is in the background is marked read when it returns',
      (tester) async {
        await pump(tester);
        await settle(tester);
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pump();
        chat.seed('a', 'you', 10, text: 'while you were away');
        chat.deleteOnServer('none'); // republish
        await settle(tester);
        expect(chat.events.where((e) => e == 'markRead'), isEmpty);
        for (final state in [
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await settle(tester);
        expect(chat.events.where((e) => e == 'markRead'), hasLength(1));
      },
    );
  });
}
