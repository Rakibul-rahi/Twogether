import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/quiz/domain/quiz.dart';
import 'package:couple/features/quiz/domain/quiz_scoring.dart';
import 'package:couple/features/quiz/presentation/widgets/answer_pair_row.dart';
import 'package:couple/features/quiz/presentation/widgets/compatibility_ring.dart';
import 'package:couple/features/quiz/presentation/widgets/quiz_cards.dart';
import 'package:couple/features/quiz/presentation/widgets/quiz_copy.dart';
import 'package:couple/features/quiz/presentation/widgets/quiz_invite_banner.dart';
import 'package:couple/features/quiz/presentation/widgets/quiz_option_tile.dart';
import 'package:couple/features/quiz/presentation/widgets/quiz_progress_bar.dart';
import 'package:couple/features/quiz/presentation/widgets/quiz_question_page.dart';
import 'package:couple/features/quiz/presentation/widgets/quiz_result_card.dart';
import 'package:couple/features/quiz/presentation/widgets/quiz_status_chip.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const mcq = QuizQuestion(
  id: 'q1',
  text: 'Perfect morning?',
  options: ['Coffee', 'Walk', 'Sleep in'],
);
const written = QuizQuestion(
  id: 'q2',
  text: 'Something small?',
  type: QuizQuestionType.text,
);

Widget host(
  Widget child, {
  Brightness brightness = Brightness.light,
  Mood? mood = Mood.loved,
  bool reduceMotion = false,
}) {
  final moodTheme = MoodTheme.forMood(mood);
  return MaterialApp(
    theme: brightness == Brightness.light
        ? AppTheme.light(moodTheme)
        : AppTheme.dark(moodTheme),
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: reduceMotion,
        size: const Size(390, 844),
      ),
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  for (final brightness in Brightness.values) {
    group('in ${brightness.name} mode', () {
      testWidgets(
        'option tile: tapping picks it, buzzes lightly, and shows it is picked',
        (tester) async {
          final haptics = <String>[];
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            (call) async {
              if (call.method == 'HapticFeedback.vibrate') {
                haptics.add(call.arguments as String);
              }
              return null;
            },
          );
          addTearDown(
            () => tester.binding.defaultBinaryMessenger
                .setMockMethodCallHandler(SystemChannels.platform, null),
          );
          var taps = 0;
          var selected = false;
          await tester.pumpWidget(
            host(
              StatefulBuilder(
                builder: (context, set) => QuizOptionTile(
                  label: 'Coffee',
                  selected: selected,
                  onTap: () => set(() {
                    taps++;
                    selected = true;
                  }),
                ),
              ),
              brightness: brightness,
            ),
          );
          expect(find.byIcon(Icons.circle_outlined), findsOneWidget);
          await tester.tap(find.text('Coffee'));
          await tester.pumpAndSettle();
          expect(taps, 1);
          expect(haptics, contains('HapticFeedbackType.selectionClick'));
          expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
          final semantics = tester.getSemantics(find.byType(QuizOptionTile));
          expect(semantics.label, 'Coffee');
        },
      );

      testWidgets(
        'result card shows the title, summary and matched count for each band',
        (tester) async {
          for (final (score, title) in [
            (100, 'Perfect match'),
            (75, 'Beautifully in sync'),
            (50, 'Still discovering'),
            (0, 'Opposites attract'),
          ]) {
            final matched = score ~/ 25;
            final result = QuizResult(
              pairs: const [],
              matched: matched,
              scorable: 4,
            );
            expect(result.score, score);
            await tester.pumpWidget(
              host(
                QuizResultCard(result: result, quizTitle: 'Deep talk'),
                brightness: brightness,
              ),
            );
            await tester.pumpAndSettle();
            expect(find.text(title), findsOneWidget, reason: '$score');
            expect(find.text('$matched of 4 answers matched'), findsOneWidget);
            expect(find.text('DEEP TALK'), findsOneWidget);
            expect(find.text('$score%'), findsOneWidget);
          }
        },
      );
    });
  }

  testWidgets('a quiz with only written answers gets a card without a score', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const QuizResultCard(
          result: QuizResult(pairs: [], matched: 0, scorable: 0),
          quizTitle: 'Words',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Your words, side by side'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    expect(find.textContaining('matched'), findsNothing);
  });

  testWidgets('result card footer is shown', (tester) async {
    await tester.pumpWidget(
      host(
        const QuizResultCard(
          result: QuizResult(pairs: [], matched: 4, scorable: 4),
          quizTitle: 'Z',
          footer: Text('footer here'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('footer here'), findsOneWidget);
  });

  testWidgets(
    'the ring counts up to the score, or shows it at once with reduced motion',
    (tester) async {
      await tester.pumpWidget(
        host(const CompatibilityRing(score: 80, color: Colors.pink)),
      );
      expect(find.text('0%'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
      final mid = int.parse(
        (tester.widget<Text>(find.byType(Text)).data ?? '0%').replaceAll(
          '%',
          '',
        ),
      );
      expect(mid, inInclusiveRange(1, 79));
      await tester.pumpAndSettle();
      expect(find.text('80%'), findsOneWidget);

      await tester.pumpWidget(
        host(
          const CompatibilityRing(score: 80, color: Colors.pink),
          reduceMotion: true,
        ),
      );
      expect(find.text('80%'), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(CompatibilityRing)).label,
        'Compatibility 80 percent',
      );
    },
  );

  testWidgets('progress bar speaks its position', (tester) async {
    await tester.pumpWidget(host(const QuizProgressBar(current: 3, total: 8)));
    expect(
      tester.getSemantics(find.byType(QuizProgressBar)).label,
      'Question 3 of 8',
    );
    await tester.pumpWidget(
      host(const QuizProgressBar(current: 0, total: 0)),
    ); // never divides by zero
    expect(tester.takeException(), isNull);
  });

  group('question page', () {
    testWidgets('choice question: shows every option and reports the pick', (
      tester,
    ) async {
      int? picked;
      await tester.pumpWidget(
        host(
          QuizQuestionPage(
            question: mcq,
            answer: 1,
            onChoose: (i) => picked = i,
            onWrite: (_) {},
          ),
        ),
      );
      expect(find.text('Perfect morning?'), findsOneWidget);
      for (final o in mcq.options) {
        expect(find.text(o), findsOneWidget);
      }
      expect(
        find.byIcon(Icons.check_circle_rounded),
        findsOneWidget,
      ); // option 1 is already picked
      await tester.tap(find.text('Sleep in'));
      expect(picked, 2);
    });

    testWidgets(
      'written question: shows the saved text, reports edits and says who sees it',
      (tester) async {
        String? typed;
        await tester.pumpWidget(
          host(
            QuizQuestionPage(
              question: written,
              answer: 'hello',
              onChoose: (_) {},
              onWrite: (t) => typed = t,
            ),
          ),
        );
        expect(find.text('hello'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'hello you');
        expect(typed, 'hello you');
        expect(
          find.textContaining('Only your partner will see this'),
          findsOneWidget,
        );
      },
    );
  });

  group('answer pair row', () {
    testWidgets('shows both answers and marks a match', (tester) async {
      await tester.pumpWidget(
        host(
          const AnswerPairRow(
            pair: QuizPair(question: mcq, mine: 0, theirs: 0),
            partnerName: 'Sara',
            index: 0,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('You'), findsOneWidget);
      expect(find.text('Sara'), findsOneWidget);
      expect(find.text('Coffee'), findsNWidgets(2));
      expect(find.bySemanticsLabel('You picked the same'), findsOneWidget);
    });

    testWidgets(
      'marks a difference quietly and shows written answers without a mark',
      (tester) async {
        await tester.pumpWidget(
          host(
            const AnswerPairRow(
              pair: QuizPair(question: mcq, mine: 0, theirs: 2),
              partnerName: 'Sara',
              index: 1,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Coffee'), findsOneWidget);
        expect(find.text('Sleep in'), findsOneWidget);
        expect(
          find.bySemanticsLabel('You picked different answers'),
          findsOneWidget,
        );

        await tester.pumpWidget(
          host(
            const AnswerPairRow(
              pair: QuizPair(question: written, mine: 'a hug', theirs: null),
              partnerName: 'Sara',
              index: 0,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('a hug'), findsOneWidget);
        expect(find.text('—'), findsOneWidget); // partner left it blank
        expect(find.byIcon(Icons.favorite_rounded), findsNothing);
        expect(find.byIcon(Icons.compare_arrows_rounded), findsNothing);
      },
    );
  });

  testWidgets('status chip and cards render their text and react to taps', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      host(
        Column(
          children: [
            const QuizStatusChip(
              label: 'Your turn',
              icon: Icons.edit_rounded,
              highlight: true,
            ),
            const QuizStatusChip(
              label: 'Expired',
              icon: Icons.schedule_rounded,
            ),
            QuizPickCard(
              quiz: const QuizDefinition(
                id: 'z',
                title: 'Little things',
                description: 'Everyday love',
                category: 'Us',
                questions: [mcq, written],
              ),
              onTap: () => opened++,
            ),
            QuizSessionCard(
              title: 'Deep talk',
              subtitle: 'Sent today',
              chip: const QuizStatusChip(
                label: 'Waiting for Sara',
                icon: Icons.hourglass_top_rounded,
              ),
              onTap: () => opened++,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Your turn'), findsOneWidget);
    expect(find.text('Expired'), findsOneWidget);
    expect(find.text('2 questions'), findsOneWidget);
    expect(find.text('US'), findsOneWidget);
    await tester.tap(find.text('Little things'));
    await tester.tap(find.text('Deep talk'));
    expect(opened, 2);
  });

  group('invite banner', () {
    Future<void> show(WidgetTester tester, VoidCallback onTap) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(MoodTheme.forMood(Mood.loved)),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showQuizInviteBanner(
                    context,
                    title: 'Sara sent you a quiz',
                    subtitle: 'Deep talk',
                    onTap: onTap,
                  ),
                  child: const Text('go'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      await tester
          .pump(); // the banner marks itself visible after its first frame
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets(
      'slides in with who sent what, opens the quiz on tap and goes away',
      (tester) async {
        var opened = 0;
        await show(tester, () => opened++);
        expect(find.text('Sara sent you a quiz'), findsOneWidget);
        expect(find.text('Deep talk'), findsNWidgets(1));
        await tester.tap(find.text('Sara sent you a quiz'));
        await tester.pump(const Duration(seconds: 1));
        expect(opened, 1);
        expect(find.text('Sara sent you a quiz'), findsNothing);
      },
    );

    testWidgets('leaves by itself after five seconds', (tester) async {
      await show(tester, () {});
      expect(find.text('Sara sent you a quiz'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('Sara sent you a quiz'), findsNothing);
    });

    testWidgets('swiping up dismisses it without opening the quiz', (
      tester,
    ) async {
      var opened = 0;
      await show(tester, () => opened++);
      await tester.fling(
        find.text('Sara sent you a quiz'),
        const Offset(0, -200),
        1000,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Sara sent you a quiz'), findsNothing);
      expect(opened, 0);
    });
  });

  test('band copy exists for every band and the matched line pluralises', () {
    for (final b in QuizBand.values) {
      expect(bandCopy(b).title, isNotEmpty);
      expect(bandCopy(b).summary, isNotEmpty);
    }
    expect(matchedLine(1, 1), '1 of 1 answer matched');
    expect(matchedLine(3, 8), '3 of 8 answers matched');
  });
}
