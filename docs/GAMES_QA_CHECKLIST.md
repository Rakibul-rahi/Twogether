# Games and Together Mode: manual QA checklist (two phones, dev build)

Everything here is built and covered by code tests, but **none of it has a recorded run on real phones**. Tick a box when it passes. When something fails, write the letter and number (e.g. "C4"), which phone, and what you saw; a screenshot helps.

Short on time? Do **Setup**, then **A, C, F, H**. That is the core, about the riskiest paths.

## Setup
- [ ] Build the dev app from this branch and install the **same build on both phones** (old and new builds show names differently):
  `flutter build apk --release --flavor dev --dart-define=WORKER_URL=https://couple-worker-dev.rakibulislam-rahi-rir.workers.dev`
  The file is `build/app/outputs/flutter-apk/app-dev-release.apk`.
- [ ] Two accounts, paired with each other. Call the phones **A** and **B**. Give the accounts different names (Home > avatar > Name).
- [ ] Notifications allowed on both. Date and time set to **automatic** on both (Draw & Guess uses the clock).
- [ ] No new deploy is needed: the fixes are app-side only, and dev already has the games' rules and Worker (2026-12-18).

Games are at **Together > All games**.

## A. Every game, basic path (do this for each of the four turn-based games)
Would You Rather · Who Is More Likely To · Finish My Sentence · Couple Trivia

1. [ ] A starts the game: round 1 of 10 opens on A.
2. [ ] B (app open) sees the banner "A wants to play"; tapping it opens the same game.
3. [ ] "Lock in" is grey until something is chosen (or written).
4. [ ] A locks in: A's own answer shows, with "Waiting for B…". B's answer is not shown.
5. [ ] B locks in the same round: A's screen fills in by itself within a couple of seconds.
6. [ ] **Fixed, check:** after "Lock in", the next question does **not** flash up before the answer screen. Try it on slow mobile data too.
7. [ ] The question and choices of each round are the same on both phones.
8. [ ] No question comes up twice in one game.
9. [ ] Both finish: both see the results, all 10 rounds, with the same score.
10. [ ] "Play again" starts a new game with mostly different questions.

## B. Leaving, coming back, ending
1. [ ] A answers 3 rounds, closes the app completely, reopens: the game is under "Your turn" and continues at round 4.
2. [ ] A finishes all 10 while B has done none: A sees "Waiting for B"; B can still play later at their own pace.
3. [ ] "End this game" on the waiting screen: the game moves to "Ended" on both phones.
4. [ ] B is in the middle of a round when A ends the game: B sees "This game was ended", no crash.
5. [ ] Airplane mode, then "Lock in": the button keeps spinning, and within about 15 seconds a bar says "You're offline". Network back on: the bar goes away, the answer goes through once, and the game continues.
6. [ ] (Slow) A game left unfinished for 3 days shows as expired and can't be answered.

## C. Who Is More Likely To (the reported bug)
1. [ ] **Fixed, check:** the two choices are always two different people: your own name with "(you)", and your partner's name.
2. [ ] The choices are in the same order on both phones. A sees "A (you)" and "B"; B sees "A" and "B (you)".
3. [ ] Both pick the same person: it counts as a match (heart) on both phones.
4. [ ] Each picks themselves: it is **not** a match.
5. [ ] Give both accounts the same name, start a new game: the choices can still be told apart by "(you)", and the badges are A and B. Change the names back.
6. [ ] The results list names the right person for each of you, on both phones.

## D. Would You Rather, Finish My Sentence
1. [ ] Would You Rather: same choice = match, different choice = "Different picks"; the percentage fits the number of hearts.
2. [ ] Finish My Sentence: an empty answer, or only spaces, can't be sent. 280 letters can; it stops there.
3. [ ] Emoji and Bengali text show correctly on the other phone.
4. [ ] The keyboard doesn't cover the text box or "Lock in".
5. [ ] No score is shown for Finish My Sentence.

## E. Couple Trivia
1. [ ] Rounds alternate: on one phone "What's your …?", on the other "What's A's …?" for the same round.
2. [ ] A right guess says "You knew it!" to the guesser and "B knew it!" to the other.
3. [ ] The final lines ("You knew 3 of 5" / "B knew 2 of 5") are mirrored on the other phone.

## F. Draw & Guess (live, riskiest game)
1. [ ] A starts it and picks a level (Easy / Medium / Hard): A waits in the lobby. B opens it: the first drawer gets three words to choose from (one marked with a heart, +3 bonus) and B sees "… is choosing a word". Choosing one starts round 1.
1a. [ ] "New words" swaps the three words once. Not choosing for 20 seconds takes the first word.
1b. [ ] Easy rounds last 45 s, Medium 60 s, Hard 75 s, on both phones; the header shows the level.
1c. [ ] A solved heart word shows "+N ♥" and counts 3 more in the team score on both phones and in Weekly Wrapped.
1d. [ ] A game started before this update (Classic) still plays to the end with its phrases and 75 s rounds.
2. [ ] Only the person drawing sees the word.
3. [ ] Each stroke appears on the other phone shortly after the finger lifts, in the right place, colour and thickness.
4. [ ] **Fixed, check:** rest a palm or second finger on the page while drawing: the line isn't broken or joined to the other finger.
5. [ ] Undo and Clear work on both phones, and undone strokes don't come back.
6. [ ] The timer is within a second or two on both phones.
7. [ ] A wrong guess shows on both phones. A right guess (also with "a"/"the", capitals, or one typo in a longer word) ends the round with points.
8. [ ] **Fixed, check:** after each round the word and points stay up about 4 seconds before the next round.
9. [ ] **Fixed, check:** Skip says "Skipped", not "Time's up". Letting the clock run out says "Time's up".
10. [ ] You take turns drawing, 3 rounds each; the final score is the same on both phones and every word is listed.
11. [ ] The person drawing leaves the game and comes back within the round: the drawing is still there and they can go on.
12. [ ] B puts the app in the background for a minute: A sees "B seems to be away", and no new round starts until B is back.
13. [ ] Airplane mode on A during a game: A sees "You're offline. Reconnecting…", and **not** that B is away. Network back on: the bar goes away and the game carries on.

## G. Virtual Date Night
1. [ ] Together > Virtual Date Night: four themes. Start one: B gets the invite, and both see the same step.
2. [ ] "B is here" changes when B leaves (it can take about 45 seconds) and returns.
3. [ ] Done / Next step on one phone moves both phones.
4. [ ] A game step opens the same short game on both; "Back to the date" returns to the date.
5. [ ] Both tap "Start" on a game step at the same moment: one game starts. The slower phone may show an error once, then offers "Open the game".
6. [ ] "Skip this step" works on a game nobody has finished.
7. [ ] Finishing shows "What a night". "Add to our timeline" adds **one** entry in Memories > Our Timeline.
8. [ ] Go through all four themes once (tap through quickly): every step opens, no "Update to open".

## H. Notifications
1. [ ] B's app fully closed, A starts a game: B gets one notification with the game's name. Tapping it opens that game.
2. [ ] Same with B's app in the background.
3. [ ] A finishes all rounds first: B is told it's their turn. B finishes: A is told the results are ready. Both open the right game.

## I. Games during a call
1. [ ] On a connected video call, tap **Play**: the games open under the call, and sound and video go on.
2. [ ] The partner starts a game: a "Join" banner shows on the call.
3. [ ] "Play in sync" on: the next round waits for both; "Don't wait" skips the wait for that round. Off: no waiting.
4. [ ] The back button goes back through the games, then to the video. It never ends the call.
5. [ ] Draw & Guess and Finish My Sentence are usable in the smaller space, also with the keyboard open.
6. [ ] The call ends in the middle of a game: the game continues full screen.
7. [ ] Repeat 1 and 4 on a voice call.

## J. Bucket list and Weekly Wrapped
1. [ ] Bucket list: add, edit, tick off, untick and remove; each change shows on the other phone.
2. [ ] Attach album photos to an item (up to 4) and remove one.
3. [ ] Weekly Wrapped opens, pages forward and back, and its numbers fit what you did (the week runs Monday to Sunday in UTC, so an evening can count for the next day).

## K. Look and feel, access
1. [ ] Dark mode and light mode: every screen is readable, games and the rest of the app (Home, Moments, Chat, Memories, Together, Settings). Try two or three different partner moods: they set the colours everywhere except in the games, which must look exactly the same in every mood (also change the mood while a game is open).
2. [ ] Largest system font: nothing important is cut off; buttons stay reachable.
3. [ ] A small phone: Draw & Guess fits without overlapping.
4. [ ] "All games" filters (Quick & funny, On a call, …) show the right games.
5. [ ] An unpaired account can't start games.

## L. Screen sizes (one phone is enough; a tablet if there is one)
- [ ] Turn the phone in the middle of a game, a Draw & Guess round and a video call: nothing is lost, nothing overlaps.
- [ ] Draw & Guess on its side: the paper is beside the tools, and drawing follows the finger.
- [ ] Games during a video call on its side: the call is at the left, the game at the right.
- [ ] Largest system text size: every button can still be read and reached.

## Known gaps
- iOS has never been built or run.
- Draw & Guess doesn't pause or replay a round when someone drops out: the clock runs on, and a right guess only counts if the drawer's phone is connected.
- A phone whose clock is wrong by more than a few seconds gets a wrong Draw & Guess timer.
- "Add to our timeline" can be used again after leaving and reopening a finished date, which adds a second entry.
