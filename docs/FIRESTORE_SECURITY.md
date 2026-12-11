# Firestore Security

File: `firebase/firestore.rules` (rules_version 2). **Rules are the authorization layer**: pairing, answer reveal and letter opening are performed by clients and validated here. The Worker uses a service account and bypasses rules, so it re-checks membership itself.

> Changing rules requires product-owner approval (CLAUDE.md). Every change must ship with emulator tests.

## 1. Helper functions
`signedIn()`, `uid()`, `coupleDoc(cid)`, `isMember(cid)` (any status), `isActiveMember(cid)` (status `active`), `onlyChanges(keys)`, `changed()`, `unpaired(userId)`.

## 2. Business rules and how they're enforced

### Two-person pairing
| Requirement | Enforcement |
|---|---|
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

**S0 · BUG (found by the new tests, 2026-12-11): the `path(p)` helper is broken.** `function path(p) { return /databases/$(database)/documents/$(p); }` turns `p = 'couples/c1'` into one segment named `couples/c1`, so every `get()`, `getAfter()`, `exists()` and `existsAfter()` that uses it errors and the request is denied. The original rules (`91de3ab`) used direct paths and worked. Proposed fix, no policy change (every call site renamed `path(` to `docPath(`):
```
function docPath(p) { return path('/databases/' + database + '/documents/' + p); }
```
A patched copy passes all 40 tests. **`firestore.rules` is not changed yet: awaiting product-owner approval.** Do not deploy the current file.

| # | Gap | Proposed fix |
|---|---|---|
| S1 | No `keys().hasOnly()` on `users` create/update, `moments` create, `letters` create, `taps` create; couple date fields untyped | Add per-collection `validX()` functions with exact key sets and types |
| S2 | Unbounded strings (`caption`, `title`, `displayName`, question `text`) | Size limits: displayName ≤ 60, caption ≤ 200, title ≤ 120, question text ≤ 300 |
| S3 | Empty answer allowed → peek at partner's answer | `text.size() > 0` (after trimming on client) |
| S4 | Author can delete + recreate `letterContents` → rewrite a delivered letter | Content `create` only when the envelope is created in the same write (`!exists(letter) && existsAfter(letter)`); content `delete` only together with envelope delete while unopened |
| S5 | `mediaUrl` matches any Cloudinary account | Pin to `https://res.cloudinary.com/<cloud>/…/couples/<cid>/moments/<id>/media…` (or store only the public_id and build URLs in-app) |
| S6 | `taps` unthrottled | `createdAt == request.time`; optional throttle via `users/{uid}.lastTapAt` checked with `request.time > lastTapAt + duration` |
| S7 | Ended couples still readable/deletable by members for 30 days | Decide: either `isActiveMember` for read (true "lose access") or keep a read-only grace window and say so in the UI |
| S8 | Partner can read `fcmTokens`, `inviteCode` | Move tokens to `users/{uid}/devices/*` (owner-only); move invite state to `users/{uid}/private/*` |
| S9 | Invite brute force | Enable **Firebase App Check** (Play Integrity / App Attest) on Firestore; consider 8-char codes |
| S10 | `moments.create` doesn't verify `localDateKey`/`localMinutes` shape | Regex / range checks |
| S11 | `createdAt` client-controlled on answers, letters | `== request.time` |

## 4. Testing requirements
- Suite under `firebase/rules-tests/` using `@firebase/rules-unit-testing` against the Firestore emulator (`firebase emulators:exec`).
- Minimum cases: pairing happy path; reuse of a used code; expired code; self-pairing; pairing when either side already paired; forged couple members; outsider read of every collection; reveal before/after answering; empty answer (after S3); open date letter early; recipient reading body before opening; author rewriting body (after S4); reactions on someone else's key; unpair by non-member.
- Run on every PR in CI.

## 5. Deployment
`firebase deploy --only firestore:rules` and `firestore:indexes` — **only with product-owner approval**, staging project first.
