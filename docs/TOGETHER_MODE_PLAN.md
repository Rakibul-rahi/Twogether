# Together Mode: plan and decisions

Approved by the product owner on 2026-12-18 (all recommendations). Branch `feature/together-mode`, cut from `feature/calls`; its PR is based on `feature/calls`.

## Decisions
1. Branch from `feature/calls`, PR based on it (the older work is not landed into `main` first).
2. New collection `couples/{cid}/gameSessions` with `picks` subcollection (see `DATABASE_SCHEMA.md`). Deviation from the first sketch: the light games use a flat `picks/{round}_{uid}` plus a per-person `progress` counter instead of a `rounds` subcollection; Draw & Guess will add its own round documents.
3. Push for invites and results: Worker `/notify` events `game` and `game_done`.
4. Quizzes stay on `quizSessions`; they are not moved onto the game layer.
5. Couple Trivia means "guess your partner's answer" (different from quizzes).
6. No timers on the light games; Draw & Guess gets one.
7. Bundled prompt packs, drafted by Claude, tone reviewed by the product owner. Firestore-hosted packs later.
8. Call overlay: the game shows as a sheet inside the call screen. Sync stays in Firestore (no WebRTC data channel).
9. Weekly Wrapped: computed on the phone when opened; a Worker cron only for the Sunday push. UTC vs local week still to decide.
10. Bucket list photos: attach existing album/moment photos (no new upload path).

## Order
1 Would You Rather (with the shared layer) · 2 Who Is More Likely To · 3 Finish My Sentence · 4 Couple Trivia · 5 Draw & Guess · Shared Bucket List · call overlay · Weekly Wrapped · Virtual Date Night · Our Little Pet.

## Status
- UX restructure (branch `feature/ia-cleanup`, on top of `feature/call-games`): Memories is the scrapbook, Together is organised in four groups with game cards and category filters, Home is a dashboard with today's question and recent activity, and during a call there is a "Play in sync" switch. See `docs/UX_INFORMATION_ARCHITECTURE.md`. App-side only: no rules or Worker change.
- Games during a call (decision 8A, built on `feature/call-games`, which merges the newer `feature/calls` commits into the stack): a "Play" button on the connected call screen opens the games *inside* the call. The call keeps the top of the screen (the partner's video, or a thin strip with name, time, mute, camera, back to the call, end, and my own picture), the games have the rest, with their own little stack of screens, so a game never covers or ends the call. While the keyboard is up the strip shrinks to one row. The system back button steps back through the games, then to the video, and never leaves the call. When the partner starts a game during the call a "Join" banner appears on the call; a tapped game notification and the date night's call button open the game inside the call; a date night started from its call button carries on inside it. If the call ends mid-game the game continues full screen. Voice calls have games too. Not verified: a real call between two phones with a game on top, and how the video and game look on different screen sizes.
- Virtual Date Night: built on `feature/date-night` (based on `feature/weekly-wrapped`). Approved: dates reuse the games as steps, soft presence (only the Draw & Guess step needs both), four themes (cozy, around the world, throwback, big dreams; content for PO review in `date_theme.dart`), opt-in timeline save, no scheduling in v1, a call button on the date screen. Rules (159), Worker (119), Flutter (650) pass locally; not deployed, no device run.
- Weekly Wrapped: built on `feature/weekly-wrapped` (based on `feature/bucket-list`). Decisions 9A/1A/2A/3: computed on the phone, UTC Monday-Sunday week, streak = both answered the daily question, no Sunday push in v1 (a Worker cron job later, if wanted). No rules or schema change. Rules tests (150) run its exact queries. Flutter (621), Worker (119) pass locally; no device run.
- Shared Bucket List: built on `feature/bucket-list` (based on `feature/draw-and-guess`). Not a game session: `couples/{cid}/bucketItems`, four kinds, ticked off with who and when, up to 4 album photos per item (decision 10: existing photos, no new upload; moment photos not offered yet). Rules (148), Worker (119), Flutter (579) pass locally; not deployed, no device run. No push for bucket changes.
- Draw & Guess: built on `feature/draw-and-guess` (based on `feature/couple-trivia`). Live, 6 rounds, 75 s each, strokes appear when the drawer lifts their finger (decision 1A), shared team score (2A), the drawer's phone judges guesses (3A). Rules (141), Worker (119), Flutter (552) pass locally; not deployed, no device run. Needs a real two-phone session before release: stroke latency, the feel of drawing, and the away banner.
- Couple Trivia: built on `feature/couple-trivia` (based on `feature/finish-my-sentence`). Four options per question; rounds alternate who it is about; a right guess scores for the guesser. Rules (124), Worker (119), Flutter (497) pass locally; not deployed, no device run.
- Finish My Sentence: built on `feature/finish-my-sentence` (based on `feature/who-is-more-likely`). Written answers (1..280 characters) revealed per round, never scored. Rules (120), Worker (119), Flutter (488) pass locally; not deployed, no device run.
- Who Is More Likely To: built on `feature/who-is-more-likely` (based on `feature/together-mode`). Same layer; a pick names a person (0 = whoever started the game). Rules (116), Worker (119), Flutter (480) pass locally; not deployed, no device run.
- Layer + Would You Rather: built. Rules (116 tests), Worker (119 tests), Flutter (473 tests) and analyze pass locally. Not deployed anywhere. No device run.
