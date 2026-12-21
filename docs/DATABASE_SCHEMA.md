# Database Schema (Cloud Firestore, `(default)`, us-east1)

Source of truth for paths: `lib/core/firebase/firestore_paths.dart`. Rules: `firebase/firestore.rules`. Indexes: `firebase/firestore.indexes.json`.
"Writer" = who writes the field: **C** client (rules-validated), **W** Worker (admin, bypasses rules).

## `users/{uid}`
| Field | Type | Writer | Notes |
|---|---|---|---|
| displayName | string | C | set at sign-up, editable |
| photoUrl | string? | C | Profile photo: unsigned Cloudinary locator (see "Media locators" below) of `users/{uid}/profile/{photoId}`, a new id per photo. Partner-readable; absent = show the initial |
| utcOffsetMinutes | int | C | refreshed by presence heartbeat |
| sleepStartMinutes / sleepEndMinutes | int? | C | minutes since local midnight |
| createdAt / lastActiveAt | timestamp | C | server timestamps |
| fcmTokens | string[] | legacy | **Deprecated.** Rules no longer accept writes (delete only); the app deletes it on start. Worker still reads it until all installs migrate. Moved to `devices` (S8). |
| coupleId | string? | C (pair/unpair only) | rules forbid other changes |
| inviteCode / inviteExpiresAt / inviteHasLetter | string / ts / bool | C | the user's live invite |
| mood / moodUpdatedAt | string / ts | C | how they feel (one of happy, loved, excited, calm, tired, missing, sad, angry) and when; both set together, `moodUpdatedAt` = server time. Partner-readable. The app ignores a mood older than 24 h and tints its colour with the partner's current mood |

Model: `AppUser` (`features/profile/domain/app_user.dart`).

### `users/{uid}/devices/{token}` (S8)
One document per signed-in device; **id = the FCM token**. Owner-only: the partner cannot read it. Fields: `token` (== id), `platform` (`android`|`ios`), `updatedAt` (server time). The app writes it on start and on token refresh and deletes it on sign-out; the Worker reads the 5 most recently updated (admin access) and deletes ones FCM reports as unregistered. Stale tokens from refreshes linger until FCM rejects them.

## `invites/{code}` — code matches `^[A-HJ-NP-Z2-9]{6}$`
| Field | Type | Notes |
|---|---|---|
| inviterUid | string | |
| createdAt / expiresAt | timestamp | TTL ≤ 49 h (app uses 48 h) |
| hasLetter | bool | |
| usedBy / usedAt / coupleId | string / ts / string | set once on accept |

### `invites/{code}/sealed/letter`
`title` (≤120), `body` (≤20 000). Deleted with the invite by the purge of the couple it created (matched by `coupleId`), or by account deletion for the inviter's own invites (2026-12-21, Worker on dev only). Unused, expired invites of people who keep their account are still never deleted.

No Freezed model (raw maps in `PairingRepository`; `Invite` is a plain class).

## `couples/{coupleId}`
| Field | Type | Notes |
|---|---|---|
| members | string[2] | `[inviterUid, joinerUid]` |
| status | `active` \| `ended` | |
| createdAt | timestamp | |
| inviteCode | string | code used to create it |
| relationshipStart / nextVisitAt | timestamp? | |
| endedBy / endedAt / purgeAfter | string / ts / ts | set on unpair |

Model: `Couple`.

### `couples/{cid}/moments/{momentId}`
`authorId`, `type` (`photo`|`video`), `storagePath` (= Cloudinary public_id `couples/{cid}/moments/{id}/media`), `mediaUrl` (unsigned Cloudinary locator, see "Media locators"), `caption?`, `localDateKey` (author-local `yyyy-MM-dd`), `localMinutes` (0–1439), `reactions` (map uid → emoji), `createdAt`. Model: `Moment`.

### `couples/{cid}/letters/{letterId}` (envelope)
`authorId`, `recipientId`, `title`, `unlockType` (`date`|`mood`), `unlockAt?`, `status` (`sealed`→`unlocked`→`opened`), `fromInvite` (bool; id = invite code when true), `createdAt`, `openedAt?`, `unlockedAt?` (W). Model: `Letter`.

### `couples/{cid}/letterContents/{letterId}`
`authorId`, `body` (≤20 000). Model: `LetterContent`. Readable by author, or by recipient once envelope `status == opened`.

### `couples/{cid}/questions/{yyyy-MM-dd}` (UTC date)
`text`, `answeredBy` (string[]), `revealed` (bool), `createdAt`. Model: `DailyQuestion`.

#### `.../answers/{uid}`
`text` (≤2000), `createdAt`. Model: `Answer`.

### `couples/{cid}/taps/{tapId}`
`fromUid`, `createdAt`. No model. Grows unbounded.

## Indexes
| Collection | Scope | Fields | Used by |
|---|---|---|---|
| moments | collection | authorId ↑, createdAt ↓ | `watchLatestBy` |
| letters | collection group | status ↑, unlockType ↑, unlockAt ↑ | Worker `unlockDueLetters` |
| couples | collection | status ↑, purgeAfter ↑ | Worker `purgeEndedCouples` |

## Planned additions _(proposals, not implemented)_
- `couples/{cid}/messages/{messageId}`: `authorId`, `type` (`text`|`image`), `text?`, `mediaPublicId?`, `createdAt`, `replyTo?`, `reactions`, `deletedAt?`. Read state in `couples/{cid}/chatState/{uid}` { `lastReadAt` } to avoid per-message writes.
- `couples/{cid}/milestones/{id}` for Memories.
- Firestore TTL policy on `invites.expiresAt` + `taps.createdAt` (verify availability on the Spark plan before relying on it; otherwise the Worker cron deletes them).

## Albums, album photos and timeline milestones (added 2026-12-12)
`couples/{cid}/albums/{albumId}`: `name` (1-60), `createdBy`, `createdAt`. Either partner may create, rename (name only) and delete.
`couples/{cid}/albums/{albumId}/photos/{photoId}`: `authorId`, `mediaPath` (= `couples/{cid}/albums/{albumId}/{photoId}`, the Cloudinary public id), `mediaUrl` (must be that asset's Cloudinary image URL), `caption?` (<=200), `createdAt`. Either partner reads/adds/deletes; only the author edits the caption. Photos only (no video), 10 MB max.
`couples/{cid}/milestones/{id}`: `title` (1-80), `date` (timestamp), `note?` (<=1000), `photoUrl?` (a Cloudinary image of one of this couple's album photos), `createdBy`, `createdAt`. Either partner adds, edits (not createdBy/createdAt) and deletes.
The timeline also shows `couples.relationshipStart` ("We became a couple") and a future `nextVisitAt`; neither is stored as a milestone.

## Doodles (added 2026-12-12)
`couples/{cid}/doodles/{authorUid}`: one document per sender, replaced by each new doodle (no history): `authorId`, `mediaPath` (`couples/{cid}/doodles/{authorUid}/{doodleId}`, doodleId alphanumeric <=40), `mediaUrl` (that asset's Cloudinary image URL), `caption?` (<=80), `createdAt`. Only the author writes or deletes; both read. The partner's Android home-screen widget shows it (phone-local pinned photos are stored in SharedPreferences, not Firestore).

## Weekly Wrapped (branch `feature/weekly-wrapped`; nothing stored)
Wrapped has no collection and no cached numbers: the phone reads the week and counts it (`buildWrapped`), so both of you always see the same figures. The week is Monday 00:00 to Sunday 23:59 **UTC** (like the daily question's date key); on Sunday it shows that week so far, Monday to Saturday the week that just ended. Reads per open, all range queries on one field (no new indexes), each capped at 300: daily questions of the last 60 days up to the week's end (ids as dates), moments / gameSessions / quizSessions / milestones by `createdAt`, bucket items by `doneAt`, and for up to 5 finished Draw & Guess games their rounds and the word of each solved round (for the team score with bonus words).
What counts: days we both answered the daily question (and the streak: days in a row, up to the week's end, allowing the last day to be still open), finished games by kind (counted by the day the game was started), revealed quizzes, moments by who posted them, milestones added, bucket items ticked off, the reaction used most on the week's moments (ties: the emoji that sorts first) and the favorite moment (reacted to by both beats one; ties go to the newest). Not counted: chat, taps, album photos. Only the device remembers which week was opened (`SharedPreferences`), so Home announces each Wrapped once.

## Shared bucket list (branch `feature/bucket-list`; rules not deployed yet)
`couples/{cid}/bucketItems/{id}`: `title` (1..80), `category` (`places` | `food` | `experiences` | `dreams`), `note?` (<=500), `done` (bool), `doneAt?` and `doneBy?` (only while done), `photoUrls` (0..4 Cloudinary URLs of this couple's album photos), `createdBy`, `createdAt`. Either of us adds, edits, ticks off and removes. New items start open. Order is not stored: open items newest first, done items by `doneAt`. Photos come from the existing album picker (no new upload path); moment photos are not offered yet.

## Together Mode games (branch `feature/together-mode`; rules not deployed yet)
`couples/{cid}/gameSessions/{gid}`: one game: `kind` (`wyr` | `likely` | `sentence` | `trivia`), `packId` (e.g. `wyr_v1`, `likely_v1`, `sentence_v1`, `trivia_v1`), `promptIds` (the fixed list of prompts, length = `roundCount`, 1..30), `invitedBy`, `progress` (map uid -> rounds answered), `status` (`open` | `ended`), `createdAt`, `endedAt?`, `endedBy?`. Phase is derived, never stored: your turn / waiting for partner / finished (both progress == `roundCount`) / ended / expired (open after 3 days).
`couples/{cid}/gameSessions/{gid}/picks/{round}_{uid}`: `value` (option position) for the choice games, or `text` (1..280 characters) for Finish My Sentence, plus `createdAt`. Immutable, one per person per round, written in the same batch that bumps that person's `progress`. A partner's pick for round r is readable only once you have picked round r, so each round reveals at the same moment. Scores are not stored: both phones compute the share of matching picks (`summarize`). The prompts are bundled (`wyr_prompts.dart`, `likely_prompts.dart`, `sentence_prompts.dart`, `trivia_prompts.dart`, 50 each) and can be extended without an app update through `gamePacks` (below); ids are stable because sessions store them. For Would You Rather a pick is the option position (0 = A, 1 = B). For Who Is More Likely To it names a person, the same on both phones: 0 = whoever started the game (`invitedBy`), 1 = the other one; agreeing on the same person is a match. Finish My Sentence is written answers shown side by side: never scored, no match. Couple Trivia has four options per question (pick 0..3); the rounds alternate who the question is about, starting with `invitedBy` (round 0, 2, … are about them), so nothing extra is stored: the subject answers for themselves, the other guesses, and a guess is right when both picks are equal. Each person's score is their right guesses over the rounds revealed so far (`triviaScore`).

### Virtual Date Night (`kind: 'date'`)
A date is a session with `packId` = the theme id (e.g. `cozy_v1`, bundled in `date_theme.dart`), `promptIds: []`, `roundCount` = number of steps (2..12), `step` (the step we're on, from 0; equal to `roundCount` once finished), `children` (map step number -> the game played for that step), `presence` (as for Draw & Guess) and `finishedAt`. A step is either something to do together (Done moves on) or one of the games with a fixed, short prompt list. Each game step is an ordinary game session with `partOf` = the date's id, created and attached in one write; it is left out of the games hub and of invite banners. Its prompts may include date-only ones (`x01`, the closing question), which are never picked at random. A date night can be added to the timeline as a milestone, only when one of us taps it.

### Draw & Guess (live, `kind: 'draw'`)
The session has `packId` = the level (`draw_easy` 45 s, `draw_medium` 60 s, `draw_hard` 75 s; `draw_v1` = Classic, the funny phrases of the first version, 75 s, still played but no longer offered; date nights use `draw_medium`; see `DrawLevel`), `promptIds: []`, an even `roundCount` (6 in the app, at most 12), `presence` (map uid -> server time of the last "I'm here" stamp, written about every 15 seconds while the game is on screen) and `finishedAt` (set once the last round is over). No `progress` and no `picks`.
`rounds/{n}` (n = 0, 1, …): `drawerId`, `status` (`drawing` | `solved` | `timeout`), `startedAt` (server time), `solvedAt?`, `endedAt?`. Even rounds are drawn by `invitedBy`, odd rounds by the other person.
`rounds/{n}/secret/word`: `{word}` (1..60 characters), written in the same batch as the round; readable only by the drawer until the round is over.
`rounds/{n}/strokes/{k}`: `n` (= k, 0..199), `c` (palette position 0..5), `w` (pen width position 0..2), `pts` (x,y integers 0..1000, thousandths of the canvas side; 2..800 numbers, even count), `createdAt`. Written by the drawer when the finger lifts; the drawer can delete them (undo/clear). Strokes are thinned to 400 points before saving.
`rounds/{n}/guesses/{id}`: `authorId`, `text` (1..40), `createdAt`; typed by the person who isn't drawing. The drawer's phone compares guesses with the word (case, punctuation, spaces and a/an/the ignored, one typo forgiven on words of 5+ letters) and marks the round solved.
Before each round the drawer's phone offers three words: two of the level's and one romantic bonus word (none on Classic), avoiding words already played in the game; the drawer can swap them for new ones once, and the first is taken after 20 seconds. Only the chosen word is stored; nothing about the offer is.
Points are not stored: a solved round is worth 10 minus one per 8 seconds taken of a 75-second round, scaled to the level's length (never below 2), plus 3 if the word was a bonus word (known from the word once the round is over), the same for both of us; the team score is the sum (`drawTeamScore`, `drawScoreProvider`).
Rounds last as long as the level says (at most 75 seconds). Clocks: the countdown compares the phone's clock with the server's `startedAt`, so a wrong phone clock shifts the display by the difference; the rules use server time for what is allowed. "Away" is judged from the two phones' own stamps, so it does not depend on the phone clock.

## Published game prompts (branch `feature/prompt-packs`; rule on dev only)

`gamePacks/{packId}` (top level): prompts and Draw & Guess words published for every couple, added to the bundled ones. Read-only for the app; written only by `firebase/prompt-packs/publish.mjs` (admin credentials) from the JSON files in `firebase/prompt-packs/packs/`. One document per pack, so the app reads 7 small documents however many prompts there are:
- `wyr`, `likely`, `trivia`, `sentence`: `prompts` (map id -> `{a, b}` | `{text}` | `{topic, options[4]}` | `{text}`; ids `wr001`, `lr001`, `tr001`, `sr001`, …, never the bundled `w01` style) and `retired` (prompt ids, bundled or published, that new games no longer pick).
- `draw_easy`, `draw_medium`, `draw_hard`: `words` (extra words for that level) and `retired` (words no longer offered). Bonus words are never published: both phones and Wrapped score a bonus from the bundled list.

A published prompt is never reworded or removed (the script refuses): games store prompt ids, so old games must still find it; retire it instead. The app (`parseGamePacks`) skips anything malformed and never lets a published prompt replace or repeat a bundled one. Until the packs have loaded, a game that uses a prompt this phone doesn't know yet shows a spinner; once loaded (or on error) it shows "Update to open this game". Offline the last copy comes from Firestore's cache; with nothing cached, only the bundled prompts are used.

## Couple quizzes (branch `feature/couple-quizzes`; rules not deployed yet)
`couples/{cid}/quizSessions/{sid}`: one quiz sent to the partner: `quizId` (versioned, e.g. `deep_talk_v1`), `quizTitle` (<=80), `questionCount` (1..30), `invitedBy` (uid), `answeredBy` (uids), `revealed`, `createdAt`, `remindedAt?`. Status is derived, not stored: open (0 answered) / halfway (1) / revealed (2) / expired (not revealed after 3 days).
`couples/{cid}/quizSessions/{sid}/answers/{uid}`: `choices` (map questionId -> option position int, or text string; exactly `questionCount` entries), `createdAt`. Immutable. The score is not stored: both phones compute it from the two answers (`computeResult`): share of matching choice answers; written answers are shown but never scored. Bands: 90+ perfect, 70-89 close, 40-69 growing, below different.
`quizzes/{quizId}` (top level): quiz content published for every couple (`title, description, category, version, supersedes?, active, order, questions[{id,text,type: mcq|text,options[]}]`). Read-only for the app (written from the Firebase console). The app also bundles quizzes (`quiz_bank.dart`); a published quiz with the same id overrides the bundled one. Never edit a quiz that has been sent: publish a new id and set `supersedes`, so old results still open.

## Chat (branch `feature/chat`; rules not deployed yet)
`couples/{cid}/messages/{id}`: `authorId`, `kind` (`text` | `photo`), `createdAt` (server time). Text: `text` (1..2000 UTF-16 code units, not blank). Photo: `mediaPath` (`couples/{cid}/chat/{authorUid}/{id}`, the message id is the last segment, `[A-Za-z0-9]{1,40}`), `mediaUrl` (that asset's Cloudinary image URL), `width`, `height` (1..10000). No other fields; no captions in v1. Immutable; only the author can delete (unsend: the document is gone for both, nothing replaces it).
`couples/{cid}/chatState/{uid}`: `lastReadAt` (server time, the partner's "Seen"), `muted` (bool; the Worker skips chat pushes to someone who muted). Both partners read it; only its owner writes it.
Unread badge: computed on the phone from the live latest-30 messages (`orderBy createdAt desc, limit 30`): the partner's messages newer than my `lastReadAt`, shown as "30+" when all 30 are unread. No counter and no new index, so an unsent message just drops out of the page.

## Calls (branch `feature/calls`; rules not deployed yet)
`couples/{cid}/calls/{callId}` (id: 1–40 letters/digits): `callerId`, `calleeId` (the two members), `type` (`audio`|`video`), `status` (`ringing` → `accepted` → `ended`, or `declined`|`busy`|`cancelled`|`missed`), `offer`/`answer` (SDP text), `callerCandidates`/`calleeCandidates` (lists of ICE candidate maps, ≤ 60), `createdAt`, `answeredAt`, `endedAt`, `endedBy`, `endReason` (`hangup`|`network`|`error`, only on `ended`). Never deleted by clients: it doubles as the call log. One new index: collection group `calls` (`status`, `createdAt`), for the Worker's sweep of abandoned calls. The app's own queries need none (incoming calls: `calleeId ==` + `status ==`; history: `orderBy createdAt`). `busy` and `missed` may also be written by the Worker, without `endedBy`. Details: `docs/VIDEO_CALLS_PLAN.md`.

## Media locators (private media, D6; branch `feature/private-media`, not deployed)
Every media URL field (`mediaUrl`, `photoUrl`, `photoUrls`) holds an **unsigned locator**: `https://res.cloudinary.com/<cloud>/<image|video>/<authenticated|upload>/v<version>/<public_id>.<ext>`. New uploads are `authenticated`; `upload` marks one from before media became private (still accepted, and the migration script moves the asset itself, so no document changes). A locator shows nothing by itself: the app turns it into a viewable URL through the Worker's `POST /media/urls`. The rules refuse a signed URL (`/s--…--/`), so none is ever stored.

