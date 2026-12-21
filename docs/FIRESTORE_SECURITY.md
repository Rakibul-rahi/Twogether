# Firestore Security

File: `firebase/firestore.rules` (rules_version 2). **Rules are the authorization layer**: pairing, answer reveal and letter opening are performed by clients and validated here. The Worker uses a service account and bypasses rules, so it re-checks membership itself.

> Hardened and tested 2026-12-11 (56 emulator tests); **not yet deployed**. Open: S9, rate-limit part of S6, pinning the Cloudinary cloud name (S5).
>
> Changing rules requires product-owner approval (CLAUDE.md). Every change must ship with emulator tests.

## 1. Helper functions
`signedIn()`, `verified()` (signed in with a confirmed email, from the ID token's `email_verified`), `uid()`, `coupleDoc(cid)`, `isMember(cid)` (any status), `isActiveMember(cid)` (status `active`), `onlyChanges(keys)`, `changed()`, `unpaired(userId)`.

## 2. Business rules and how they're enforced

### Two-person pairing
| Requirement | Enforcement |
|---|---|
| Both people have a confirmed email (2026-12-20, deployed to **dev only**) | `verified()` on `invites` get/create/update and `couples` create. The Worker's `/couple/reconnect` bypasses rules, so it checks the same claim (403). Codes made before the rules change stay usable until they expire (48 h). Deploy the app first or together: older app versions can't ask for the confirmation |
| Codes are one-time, expire, can't be listed | `invites`: `get` only, `list: false`; `update` only when `usedBy == null`, before `expiresAt`, by someone other than inviter |
| Invite can only be created by an unpaired user for themself | `inviterUid == uid()`, `unpaired(uid())`, `createdAt == request.time`, TTL < 49 h |
| A couple can only contain the inviter + the code user | `couples.create`: `members.size()==2`, `members[1]==uid()`, `joinedWithInvite()` checks via `getAfter` that the invite is marked used by caller with this `coupleId`, both users were unpaired before and both get this `coupleId` after |
| Only pairing/unpairing can touch `coupleId` | `users.update`: self-edits exclude `coupleId`; `pairingUpdate` requires a brand-new active couple containing both; `unpairUpdate` requires the couple to become `ended` in the same write |
| Sealed invite letter readable only by inviter and (after use) the joiner | `invites/{code}/sealed/{doc}` read rule |

### Partner-only access
`couples/{cid}` read: `uid() in members`. All subcollections use `isMember(cid)` for read and `isActiveMember(cid)` for writes. `users/{uid}` readable by self or by a member of the user's current couple.

### Answer visibility / reveal
- Answer doc id must equal the caller's uid; answers immutable.
- Partner's answer readable only if `exists(answers/{myUid})`.
- `questions/{date}`: first answerer creates with `answeredBy == [uid]`, `revealed == false`; second appends and must set `revealed == (size >= 2)`; both checked against `existsAfter` of their own answer.

### Open When letters
- Envelope create: author = caller, recipient = the other member, `status == 'sealed'`, unlock type valid, body doc created in same write.
- Body (`letterContents`) readable by the author, or by the recipient only when envelope `status == 'opened'`.
- Open: only recipient, only `status/openedAt` change, allowed if `unlocked`, or `mood`, or `unlockAt <= request.time`.
- Invite letter claim: id == invite code, invite used by caller for this couple, body must equal the sealed body.

### Shared content
- Moments: author = caller; `storagePath` fixed to the Cloudinary public_id; `mediaUrl` must be on `res.cloudinary.com`; reactions start empty; each user may only change their own reaction key; author may edit caption; author may delete.
- Taps: `fromUid == uid()`; immutable.

## 3. Known gaps (from the audit) and proposed fixes

**S0 · BUG (found by the new tests, 2026-12-11), FIXED: the `path(p)` helper was broken.** `function path(p) { return /databases/$(database)/documents/$(p); }` turns `p = 'couples/c1'` into one segment named `couples/c1`, so every `get()`, `getAfter()`, `exists()` and `existsAfter()` that uses it errors and the request is denied. The original rules (`91de3ab`) used direct paths and worked. Proposed fix, no policy change (every call site renamed `path(` to `docPath(`):
```
function docPath(p) { return path('/databases/' + database + '/documents/' + p); }
```
**Fixed 2026-12-11 with product-owner approval** (every call site now uses `docPath`). The rules are **not deployed**: deploy only after your explicit OK, to the dev project first.

| # | Gap | Status / proposed fix |
|---|---|---|
| S1 | No `keys().hasOnly()` on `users` create/update, `moments` create, `letters` create, `taps` create; couple date fields untyped | ✅ Done 2026-12-11: exact key sets on users, moments, letters, taps, questions, answers; typed couple dates |
| S2 | Unbounded strings (`caption`, `title`, `displayName`, question `text`) | ✅ Done: displayName 1-60, caption ≤200, letter title 1-120, body 1-20000, question 1-300, answer 1-2000, reaction ≤16 chars; UI limits mirror them |
| S3 | Empty answer allowed → peek at partner's answer | ✅ Done: answers need ≥1 character |
| S4 | Author can delete + recreate `letterContents` → rewrite a delivered letter | ✅ Done: a body can only be created while its envelope does not exist yet, and deleted only together with an unopened envelope |
| S5 | `mediaUrl` matches any Cloudinary account | 🟡 Verified against a real Cloudinary upload on 2026-12-11 (the real `secure_url` matches). Cloud name still not pinned: URL must be `https://res.cloudinary.com/<any>/(image|video)/upload/[v123/]couples/<cid>/moments/<id>/media[.ext]`. Pin `<any>` once the Cloudinary cloud name is known (dev vs prod differ) |
| S6 | `taps` unthrottled | 🟡 `createdAt == request.time` and key set done; a rate throttle is still open (needs a `lastTapAt` write) |
| S7 | Ended couples still readable/deletable by members for 30 days | ✅ Done per decision D8: reads/writes of everything under an ended couple are denied immediately |
| S8 | Partner can read `fcmTokens`, `inviteCode` | ✅ Done 2026-12-11: tokens moved to owner-only `users/{uid}/devices/{token}`; `fcmTokens` can only be deleted, never written. `inviteCode` stays on the user doc but is deleted at pairing, so a partner never sees one |
| S9 | Invite brute force | Enable **Firebase App Check** (Play Integrity / App Attest) on Firestore; consider 8-char codes |
| S10 | `moments.create` doesn't verify `localDateKey`/`localMinutes` shape | ✅ Done: `localDateKey` regex, `localMinutes` 0-1439 |
| S11 | `createdAt` client-controlled on answers, letters | ✅ Done: `createdAt == request.time` on answers, questions, taps, moments, letters, users |

## 4. Testing requirements
- Suite under `firebase/rules-tests/` using `@firebase/rules-unit-testing` against the Firestore emulator (`firebase emulators:exec`).
- Minimum cases: pairing happy path; reuse of a used code; expired code; self-pairing; pairing when either side already paired; forged couple members; outsider read of every collection; reveal before/after answering; empty answer (after S3); open date letter early; recipient reading body before opening; author rewriting body (after S4); reactions on someone else's key; unpair by non-member.
- Run on every PR in CI.

## 5. Deployment
`firebase deploy --only firestore:rules` and `firestore:indexes` — **only with product-owner approval**, staging project first.

## Mood (added 2026-12-12; dev deployed, prod NOT deployed)
`users/{uid}` accepts `mood` (allow-listed key) together with `moodUpdatedAt` (must equal `request.time` when written). The partner can already read the profile. Allowed moods: happy, loved, calm, tired, sad, excited, missing, angry (stressed was retired before any release). Covered by two rules tests (58 total). Deploying this rules change needs PO approval (dev first); the app works against old rules except that saving a mood is refused.

## Profile photo (added 2026-12-20; dev deployed, prod NOT deployed)
`users/{uid}.photoUrl`: written only by its owner, readable by the partner, and pinned to an image in the owner's own folder, `https://res.cloudinary.com/<any>/image/upload/[v123/]users/{uid}/profile/{id}[.ext]` (or null/absent), so a modified client can't make the partner's phone load an outside address. It is checked on every write of the user document; no released app ever wrote another value. Cloud name not pinned, as for other media (S5). The Worker signs and deletes only `users/{callerUid}/profile/{id}`. 2 rules tests, checked against the old rules (the refusal test fails there). The photo belongs to the person, so the purge of an ended couple leaves it; account deletion (`/account/delete`, 2026-12-21) deletes `users/{uid}/`.

## Albums and timeline (added 2026-12-12; dev deployed, prod NOT deployed)
Rules for `albums`, `albums/*/photos` and `milestones` (see DATABASE_SCHEMA.md): active members only, exact key sets and bounds, server timestamps, photo media path/URL pinned to the photo's own id, milestone photo URL pinned to this couple's album area. Shared-space choice: either partner can delete any album or photo (author-only caption edits). 5 rules tests; mutation-checked (removing the album-exists check and making delete author-only both fail tests).
Worker: `/media/sign` and `/media/delete` accept `{albumId, photoId}` (image only; delete refuses a mediaPath outside `couples/{cid}/albums/`). Deployed to dev only.

## Doodles (added 2026-12-12; dev deployed, prod NOT deployed)
`doodles/{authorUid}`: write/delete only by that user (doc id = uid), media path pinned to the caller's own folder, URL pinned to that exact asset, caption <= 80, server timestamp. Worker: `/media/sign {doodleId}` signs only inside the caller's own folder; `/media/delete {doodle:true}` removes the caller's own current doodle media; `/notify doodle` builds the push text from the stored doc and sends it to Android as a data-only message (`type, imageUrl, caption, from, title, body`; the image URL is the one the rules pin) so `DoodleMessagingService.kt` can update the widget and show the notification while the app is closed; iOS gets a normal alert. 4 rules tests (mutation-checked) + Worker tests.

## Together Mode games (not deployed)
`gameSessions/{gid}`: members read; create only as `invitedBy == you`, `kind` in the allowed list (`wyr`, `likely`, `sentence`, `trivia`), `promptIds.size() == roundCount` (1..30), empty `progress`, `status == 'open'`, server `createdAt`, no other fields. Update (only while open) is exactly one of: (a) my counter goes up by exactly one, nobody else's changes, and my pick for the round I was on exists in the same batch; (b) either of us sets `status == 'ended'` with `endedAt == request.time` and `endedBy == you`. Delete: the inviter, only while nobody has played. `picks/{round}_{uid}`: readable by its owner, or by the partner once they have picked the same round; create only as yourself, with id exactly `<my current counter>_<my uid>`, in the same batch that moves my counter to that number plus one, server `createdAt`, and exactly one answer field by game kind: `value` 0 or 1 for the two-option games and 0 to 3 for `trivia`, `text` of 1..280 characters for `sentence` (the other field is refused); never updated or deleted. 10 rules tests, mutation-checked (opening the pick read, and dropping the pick-id check, each fails a test). The counter-step check is deliberately redundant with the pick-side check (defence in depth), so removing it alone is not caught.

## Weekly Wrapped (no rules change)
Wrapped only reads, with queries the existing member-only read rules already allow (checked by 2 rules tests that run its exact queries as a member and as an outsider). It writes nothing.

## Shared bucket list (not deployed)
`bucketItems/{id}`: members read, create, edit and delete. Shape: only the listed fields, `title` 1..80, `category` one of four, `note` <= 500, `done` a bool, `photoUrls` a list of at most 4 whose every entry must be a Cloudinary URL under this couple's `albums` folder (checked for each of the four positions, as milestones do for their photo). Create: as yourself, `done == false`, server `createdAt`. Update: only title, category, note, done, doneAt, doneBy and photoUrls change; ticking off (`done` false to true) must carry `doneAt == request.time` and `doneBy == you`; while done the stamp can't be rewritten; un-ticking clears both; an open item can carry neither. 7 rules tests, mutation-checked (4th photo, tick stamp, creator, photo cap).

### Virtual Date Night (kind `date`, not deployed)
Create: no prompts, 2..12 steps, `step == 0`, `children == {}`, no `partOf`; other kinds can't carry `step` or `children`. A game with `partOf` must point at an open date that lists it in `children` after the same write (so a game can't claim a date on its own). Updates on an open, unfinished date: attach the game for the current step, once (the step key must be new and the game must name this date); move on by exactly one step (either of us; a step may be skipped), and moving past the last step must also set `finishedAt == request.time`; presence stamps as for Draw & Guess. Withdrawing a date is refused once a game was attached. 9 rules tests; mutation-checked (attach in the same write, one game per step, one step at a time, finishing the last step). The "parent must be a date" check is a second line of defence: removing it alone is not caught, because only a date can hold `children`.

### Draw & Guess (kind `draw`, not deployed)
Create: no prompts, even `roundCount` up to 12. Session updates added for live games: (a) presence: my own stamp only, `== request.time`, while the game is open and not finished; (b) `finishedAt == request.time`, only once the last round is `solved` or `timeout`, once. Picks are refused in a live game. Withdrawing a live game is refused once round 0 exists.
`rounds/{n}`: members read. Create: only the round's drawer (even rounds `invitedBy`, odd the other person), `n < roundCount`, round n-1 over, `drawerId == you`, `status == drawing`, server `startedAt`, and the secret word in the same batch. Update (while `drawing`): the drawer marks `solved` with `solvedAt == request.time` within 80 s of the start; either of us marks `timeout` after 75 s; the drawer can give up (`timeout`) at any time. Never deleted. Levels (Easy 45 s, Medium 60 s) need no rules change: the drawer's phone ends a shorter round on time (an early `timeout` by the drawer is allowed), and if the drawer's phone is gone the guesser's can end it only at 75 s.
`rounds/{n}/secret/word`: readable by the drawer, and by both once the round is over; created once, with the round, by its drawer; never changed.
`strokes/{k}`: members read; only the drawer creates, while the round runs (80 s), at most 200 per round, `n == k`, colour 0..5, width 0..2, 2..800 numbers in pairs; the drawer can delete (undo). Known limit: the rules can't check the values inside `pts`, so a bad client can send out-of-range points (the app clamps when drawing).
`guesses/{id}`: members read; only the person who isn't drawing creates, as themself, 1..40 characters, while the round runs; never changed.
17 rules tests. Mutation-checked: opening the secret read, letting the guesser draw, dropping the turn order, letting anyone time a round out early, letting the drawer guess, and finishing before the last round each fail a test. Cheating note: the drawer's phone judges guesses, so a drawer who edits their app can mark a round solved; the guesser cannot read the word during the round.

## Published game prompts (`feature/prompt-packs`; rule deployed to dev 2026-12-21 and verified on a device with a published pack; not prod)
`gamePacks/{packId}`: any signed-in user reads, nobody writes (published with admin credentials by `firebase/prompt-packs/publish.mjs`, which needs a service-account key kept outside the repo). Content only, no user data. 1 rules test, mutation-checked (allowing writes fails it). Before this rule is deployed the read is refused and the app just uses the bundled prompts.

## Couple quizzes (not deployed)
`quizSessions/{sid}`: members read; create only as `invitedBy == you`, empty `answeredBy`, `revealed == false`, server `createdAt`, `questionCount` 1..30, no other fields. Update is exactly one of: (a) record my answers: `answeredBy` gains my uid, `revealed == (answeredBy.size() >= 2)`, my answers doc is written in the same batch and did not exist before; (b) the inviter's `remindedAt == request.time`, at most once a day, only while not revealed. Delete: the inviter, only while nobody has answered. `answers/{uid}`: readable by its owner, or by the partner once they have answered themselves; create only as yourself with `choices` a map of exactly `questionCount` entries; never updated or deleted. `quizzes/{id}`: any signed-in user reads, nobody writes. 9 rules tests (mutation-checked: opening the answer read, dropping the answer-count check, the reminder rate limit, and the delete guard each fails a test). Known limit: the rules cannot check the values inside `choices` (types/length); the app limits text to 300 chars and a partner can only fill their own document.

## Chat (not deployed)
`messages/{id}`: members read. Create only as yourself with a server `createdAt` and an exact key allow-list per kind: text (1..2000 UTF-16 code units, i.e. Dart's `String.length`: an emoji counts as two, a Latin or Bengali letter as one; not blank; no media fields) or photo (media path pinned to `couples/{cid}/chat/{you}/{id}`, URL pinned to that exact Cloudinary image, `width`/`height` 1..10000, no text). Never updated (a re-send over an existing id is an update, so it is refused too). Delete: the author only. `chatState/{uid}`: members read; you create or update only your own document, only `lastReadAt` (must equal the server time, so it can't be faked, moved back, cleared or set in the future) and `muted` (boolean); never deleted. Ended couples lose all access. 18 rules tests (9 denial-heavy message tests incl. the length rule, 3 chat-state tests, 6 on the unread count after unsend), mutation-checked: dropping the server-time check, the blank-text check, the media-path pin, the message-id check, making messages editable, letting the partner unsend, dropping the server-time check on `lastReadAt` and the owner check on `chatState` each fails a test. Known limits: the rules can't check the image's content or size, and a message's `width`/`height` are the sender's claim.

## Calls (not deployed)
`calls/{id}`: members read. Create only as the caller, calling your partner (not yourself, not an outsider), `type` audio|video, `status` ringing, a non-empty SDP `offer`, optional `callerCandidates`, server `createdAt`, exact key allow-list. Transitions, each requiring the current status: the callee accepts (with `answer`, server `answeredAt`, optional `calleeCandidates`) or ends a ringing call as `declined`|`busy`; the caller ends a ringing call as `cancelled`|`missed`; either partner ends an accepted call as `ended` with `endReason` hangup|network|error. Ending always writes server `endedAt` and `endedBy` = you. While ringing or live, each side may rewrite only its own signalling fields (caller: `offer`, `callerCandidates`; callee: `answer`, `calleeCandidates` once accepted), candidates capped at 60. Finished calls are frozen; never deleted. Ended couples lose all access. 13 rules tests, mutation-checked: dropping the server-time check on `answeredAt`, letting the caller answer or decline, letting a side write the other's fields, raising the candidate cap, allowing delete, dropping the callee-is-a-member check, dropping the `endedBy` check, re-opening a finished call, and accepting any `endReason` each fails a test. Known limits: the rules can't validate SDP or candidate contents, or stop a member from creating many ringing calls (the Worker's `/calls/ring` only rings for a live, still-ringing call).

## Private media (D6 Phase 1, 2026-12-21; not deployed)
Every Cloudinary URL check (profile `photoUrl`, moments, doodles, album photos, milestones, bucket items, chat photos) now accepts `/(upload|authenticated)/`: `authenticated` for new private uploads, `upload` for older documents. The check still pins the exact public id, and because a signed URL has an `s--…--` segment between the type and the path, no rule ever accepts one: documents can only hold locators that show nothing by themselves. Who may *see* media is decided by the Worker (`POST /media/urls`: members of the active couple; profile photos for the person and their partner). Rules tests: `profile photo`, `moments: mediaUrl`, `a photo message` cases.

