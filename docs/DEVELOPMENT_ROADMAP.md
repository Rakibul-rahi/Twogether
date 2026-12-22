# Development Roadmap (proposal)

Status: **Approved 2026-12-11** — the product owner accepted every recommendation below (D3 app name/ids still to be chosen before Milestone 1).

### Decisions (approved 2026-12-11)
- D1 Spark plan, no Cloud Functions; Worker owns server work.
- D2 Check legacy Functions read-only; delete only after PO confirms. **Done: none deployed.**
- D3 App name / ids: **done** — "Twogether", `com.twogether.app` (prod switched 2026-12-21; dev `com.twogether.app.dev`).
- D4 Open When letters move under Memories.
- D5 Chat v1 = text + photos + read receipts; voice later.
- D6 Media becomes private (authenticated Cloudinary delivery).
- D7 Invite link domain: none yet → "Copy invite link" hidden; codes typed by hand.
- D8 Unpair ends access immediately; data kept 30 days only for undo/purge.
- D9 Google + Apple sign-in in M6.
- D10 Separate dev Firebase project + dev Worker env.

Original decision table (kept for context): Each feature follows the workflow in `CLAUDE.md` (requirements → inspect → plan → implement → codegen → format/analyze → test → review → docs).

## Decisions needed before Milestone 1

| # | Question | My recommendation |
|---|---|---|
| D1 | Stay on Firebase **Spark** (no Cloud Functions) or move to **Blaze**? | Stay on Spark for now; Worker owns server work (see CLOUDFLARE_ARCHITECTURE §2). Revisit when we need Auth-delete triggers. |
| D2 | Are the legacy Cloud Functions in `us-east1` still deployed? May I run `firebase functions:list` (read-only) and, if present, delete them? | Yes — check, then delete with your approval. |
| D3 | Final app name, Android `applicationId` / iOS bundle id (today `com.couple.couple`, label "Couple"). | Decide now; it can't change after the first store upload. |
| D4 | Tab mapping: "Our Day" → Moments; where do "Open When" letters live? | Letters under **Memories**. |
| D5 | Chat v1 scope (text + photos + read receipts? voice? unsend?). | Text + photo + read state; voice later. |
| D6 | Media privacy: keep public Cloudinary URLs or move to authenticated delivery? | Authenticated delivery (privacy is the product). |
| D7 | Invite link domain (App Links / Universal Links). | Buy/assign a domain we control; until then hide "Copy invite link". |
| D8 | After unpair: lose access immediately, or 30-day read-only grace? | Lose access immediately; keep data 30 days only for "undo unpair". |
| D9 | Social sign-in (Google/Apple)? | Add both in M6 (Apple required on iOS if Google added). |
| D10 | Separate dev/staging Firebase project + Worker env? | Yes. |

## Milestone 0 — Stabilise the foundation (no new features)
**CLOSED 2026-12-14 by the PO.** The PO ran the dev build (`--flavor dev`, dev Firebase project + dev Worker) on real Android devices: the QA checklist for the work so far (incl. couple quizzes) and doodles + home-screen widget pass. Carried forward, not blocking: the first GitHub Actions CI run (branches are still local, push needs PO approval); deploying rules, Worker and app to **prod** (PO approval, dev first; order: rules, Worker, app); iOS flavors (need a Mac).
_Progress 2026-12-11:_ done: migration committed on `milestone-0/stabilise`; legacy Functions confirmed absent; rules test suite (40 tests); H3 sign-out token, H7 app lock, M5 stale daily key. Rules fix S0 and hardening S1–S7/S10/S11 applied and tested (not deployed). **Next, needs PO approval:** deploy rules (dev first); S8 per-device tokens is done (app, rules, Worker); deploy order matters: rules, then Worker, then app. Dev environment: Worker `[env.dev]`, `APP_ENV` switch and runbook are done (`docs/ENVIRONMENTS.md`); **needs PO:** create the dev Firebase project (or let me), Cloudinary and Cloudflare accounts. CI workflow written (first GitHub run pending). Friendly-error pass (M13) and Crashlytics non-fatals done (not yet seen in the console; needs a release build on dev). Analytics events done (`docs/ANALYTICS.md`; default-on vs opt-in is a PO decision). Milestone 0 code work is complete. Dev project `couple-dev-j9ul6` is live with the hardened rules and indexes, verified by a 43-check real-service smoke test. Still needs PO accounts: Cloudinary + Cloudflare + service-account key for the dev Worker; Dev Worker deployed and verified end to end (22 checks). Android dev/prod flavors are done and build (not yet run on a device); iOS flavors need a Mac (steps in `docs/ENVIRONMENTS.md`).

1. Commit the current Spark/Worker migration on branch `chore/spark-worker-migration`, PR to `main`.
2. Dev environment: `couple-dev` Firebase project, `wrangler.toml [env.dev]`, Flutter flavors / `--dart-define` for `WORKER_URL`. Deploy Worker to dev (approval).
3. Firestore rules test suite (emulator) covering current behaviour; then rules hardening S1–S5, S11 (approval to deploy).
4. Fix H3 sign-out token removal (move to `users/{uid}/devices/{id}`), H7 app-lock gaps, M5 stale daily-question key, M13 friendly errors.
5. CI (GitHub Actions): `flutter analyze`, `dart format --set-exit-if-changed`, `flutter test`, Worker `tsc` + tests, rules tests.
6. Crashlytics non-fatals + basic Analytics events.
**Exit:** CI green; rules tests ≥ the case list in FIRESTORE_SECURITY §4; Worker running in dev; app works end-to-end on a real Android device against dev.

## Milestone 1 — Information architecture & identity
_Progress 2026-12-14:_ done (not yet device-tested): five-tab shell Home · Moments · Chat (placeholder) · Memories · Together with redirects from the old paths; Doodles moved into Memories (PO decision); launcher/app name "Twogether", launcher icon, native + in-app splash; onboarding (intro, name, sleep window, time zone, notification permission with context, then pairing); notification taps open the right screen (FCM payloads via `getInitialMessage` / `onMessageOpenedApp`, Android doodle notification via a link intent), links survive the splash. **Open, needs PO approval:** change ids to `com.twogether.app` (register new Android + iOS apps in the dev, then prod, Firebase projects; replace `google-services.json` / iOS plist; update `firebase_options*.dart`). iOS splash and name need a Mac to verify.

_Fix 2026-12-21:_ a tapped letter push ("new letter", "letter unlocked") spun forever: it opened the letter page, which read the body of a letter the recipient had not opened yet; the rules refuse that (by design) and Riverpod 3's automatic retry kept the refused read behind a spinner for ~40 s. The letter page now reads the envelope first: the body when I may read it, an "Open letter" button when it can be opened (the partner is told, as from the list), "sealed until …" when it can't yet, "isn't here any more" when it's gone, each with "See all letters"; letter reads no longer auto-retry, so a failure shows "Try again" at once. Covered by `test/presentation/letter_notification_test.dart`; not yet tried on a device.
- Five-tab shell: Home · Moments · Chat (placeholder) · Memories · Together; route renames with redirects.
- App name / ids (D3), launcher icon, splash.
- Onboarding flow (name, time zone, sleep window, notification permission with context, pairing).
- Notification tap → deep route.

## Milestone 2 — Chat
_Plan agreed 2026-12-14 (PO decisions):_ photo messages are built now with today's public-but-unguessable Cloudinary delivery and move to private delivery with D6 in M3; push shows the first ~80 characters (a per-person "hide previews" setting comes in M6); unsend deletes the message for both with no placeholder. Scope v1: text + photos, sending states (sending / sent / not sent), "Seen" via `chatState/{uid}.lastReadAt`, unsend, mute, unread badge on the tab, in-app banner, push with tray replacement. Out of v1: typing indicator, "delivered" state, voice, replies/reactions, links, search. Layers: 1 rules + tests, 2 Worker (`/media/sign {messageId}`, `/media/delete`, `/notify message`), 3 models/repository/providers, 4 screens, 5 badge/banner/deep link/analytics, 6 QA checklist. No new index (unread comes from the live latest-30 page). Deploys to dev need PO approval.
_Progress 2026-12-14:_ all six layers built on branch `feature/chat` (rules + tests, Worker, models/repository/providers, screens, badge/banner/tap routing/analytics, QA checklist in `docs/CHAT_QA_CHECKLIST.md`). **Not deployed anywhere and never run on a device**: dev still has the quiz-era rules and Worker, so chat needs a dev deploy (PO approval) before the checklist can be run.
- `messages` + `chatState` schema, rules + tests.
- Real-time list with pagination, composer, send states, read receipts.
- Photo messages via Worker signing (generalise `/media/sign` to `kind: moment|message`).
- `/notify event: message` with collapse key; mute.

## Milestone 3 — Moments polish
- Video playback (`video_player` — new dependency, will ask), full-screen viewer, delete own moment, remove reaction, pagination.
- Authenticated media delivery (D6). Phase 1 built 2026-12-21 on `feature/private-media` (not deployed; rollout in worker/README "Private media"). Phase 2: stream media through the Worker so a leaked link is useless.
- Daily moment reminders (PO approved 2026-12-22, branch `feature/moment-reminders`): two local notifications a
  day, 12:30 and 19:30 in the phone's own time ("A moment from your day? 📸" / "How was your day?"), naming the
  partner; tap opens Moments. Scheduled on the phone with `flutter_local_notifications` + `timezone` (PO approved
  the packages): no Firestore reads, no Worker. Planned a week ahead as single notifications at exact instants and
  re-planned on every app open, so daylight saving needs no zone database; someone who doesn't open the app for a
  week stops getting them. Today's are skipped once a moment was shared **from this phone** (local flag). Settings
  switch "Daily moment reminders" (on by default). Signed out or unpaired: cancelled. Inexact alarms only (no
  exact-alarm permission); Android needs compileSdk 37 and core library desugaring. Not done: skipping the evening
  one after a recent chat. Not verified on a device or on iOS.

## Milestone 4 — Memories
- Timeline by month, "on this day", milestones (anniversary, visits), Open When letters moved here.
- Letter body immutability (S4) already in M0.

## Milestone 5 — Together
- Couple-local day boundary for the daily question, question history, Firestore-hosted question bank.
- Visit planner.
- Published game prompts: branch `feature/prompt-packs` (stacked on `feature/draw-levels`): Play prompts and Draw & Guess words can be added or retired from Firestore `gamePacks` without an app update; publish with `firebase/prompt-packs` (see its README). Bundled packs grew to 50 prompts each.
- Couple quizzes: built on branch `feature/couple-quizzes` (data, rules, screens, push, mood nudge); rules not deployed, no device run yet.

## Milestone 6 — Account, privacy, settings
- Account deletion (store requirement; built 2026-12-21 on `feature/account-deletion`, Worker on dev only, web page still to publish), email verification (built 2026-12-20, backend on dev only), Google/Apple sign-in (D9), profile photo (built 2026-12-20, backend on dev only), notification preferences, data export, App Check.

## Milestone 7 — Release readiness
- Home-screen widget shows the newest of: the partner's latest doodle, the partner's latest **photo** moment
  (videos can't be drawn), or a photo you pinned (2026-12-22, app only, no extra reads: reuses Home's
  latest-moment listener). While the app is closed: the Worker's `moment` push for a **photo** is now data-only on
  Android with a signed 900 px picture (`imageUrl`, `caption`, `fromName`), and `DoodleMessagingService` writes it
  to the widget and shows the notification itself (channel "Moments", tap opens Moments), like doodles. Video
  moments stay a normal push. **Deployed to dev 2026-12-22** (PO approved; version 9ad03240), not to prod. Deploy only
  together with app builds that have the new native handler: an older build ignores a data-only moment push, so
  its user would get no moment notification on Android.
- Release signing, iOS setup (Push, Associated Domains, widget extension), store listings, privacy labels, accessibility & performance pass, production deploy plan.

## Together Mode (approved 2026-12-18, branch `feature/together-mode`, from `feature/calls`)
- Shared game-session layer (`lib/features/play`, `couples/{cid}/gameSessions`) plus the games, one PR each: 1 Would You Rather (built, rules/Worker not deployed, no device run), 2 Who Is More Likely To (built on `feature/who-is-more-likely`; not deployed, no device run), 3 Finish My Sentence (built on `feature/finish-my-sentence`; not deployed, no device run), 4 Couple Trivia (built on `feature/couple-trivia`; not deployed, no device run), 5 Draw & Guess (built on `feature/draw-and-guess`; not deployed, no device run), then Shared Bucket List (built on `feature/bucket-list`; not deployed, no device run), call overlay (after calls QA), Weekly Wrapped (built on `feature/weekly-wrapped`; no rules change, no device run), Virtual Date Night (built on `feature/date-night`; not deployed, no device run), Our Little Pet. Plan and decisions: `docs/TOGETHER_MODE_PLAN.md`.

## Calls (approved 2026-12-14, in progress on `feature/calls`)
- 1:1 voice and video calls: P2P WebRTC with Firestore signalling and Cloudflare TURN fallback; ringing via CallKit / full-screen intent. Android first, iOS when a Mac is available. Plan, layers and status: `docs/VIDEO_CALLS_PLAN.md` section 10. Layer 1 (rules + tests) done, not deployed.

## Afterglow redesign (started 2026-12-22, branch `feature/afterglow-theme`, from `feature/prompt-packs`)
- New visual language, rolled out in 8 steps: `docs/DESIGN_SYSTEM.md`. Step 1 (theme foundation: plum-ink dark / warm-paper light base, heart accent with dark label text, new dark mood colours, type scale, radius and motion tokens, hairline cards) step 2 (flat cards, 16 px buttons, serif questions) step 3 (corner mood wash, glow only with a mood, reduced-motion avatar) step 4 (chat bubbles, composer, Moments cards) step 5 (floating tab bar, frosted banners) step 6 (quiz ring, Matched/Different labels) step 7 (games' own violet/amber/mint theme) and step 8 (reduced-motion gaps, love vibration/sound setting, light-mode check, bundled Noto Bengali fallback fonts) done; then the PO mockup pass (pink glow, white-on-pink buttons, tab dot, serif titles, icon tiles), then the new Home layout (partner card with visit pill and two stats, no streak (PO: fewer reads), round quick actions, compact mood row); analyze + all tests pass, not yet seen on a device. PO decision 2026-12-22: the partner's mood keeps tinting the whole app (not halo/ring only).

## Suggested order
M0 → M1 → M2 → M3 → M6 (account deletion can't wait for the end if we ship early) → M4 → M5 → M7.
