# Database Schema (Cloud Firestore, `(default)`, us-east1)

Source of truth for paths: `lib/core/firebase/firestore_paths.dart`. Rules: `firebase/firestore.rules`. Indexes: `firebase/firestore.indexes.json`.
"Writer" = who writes the field: **C** client (rules-validated), **W** Worker (admin, bypasses rules).

## `users/{uid}`
| Field | Type | Writer | Notes |
|---|---|---|---|
| displayName | string | C | set at sign-up, editable |
| photoUrl | string? | — | in model, never written |
| utcOffsetMinutes | int | C | refreshed by presence heartbeat |
| sleepStartMinutes / sleepEndMinutes | int? | C | minutes since local midnight |
| createdAt / lastActiveAt | timestamp | C | server timestamps |
| fcmTokens | string[] | legacy | **Deprecated.** Rules no longer accept writes (delete only); the app deletes it on start. Worker still reads it until all installs migrate. Moved to `devices` (S8). |
| coupleId | string? | C (pair/unpair only) | rules forbid other changes |
| inviteCode / inviteExpiresAt / inviteHasLetter | string / ts / bool | C | the user's live invite |
| mood / moodUpdatedAt | string / ts | C | how they feel (one of happy, loved, excited, calm, tired, missing, sad, stressed) and when; both set together, `moodUpdatedAt` = server time. Partner-readable. The app ignores a mood older than 24 h and tints its colour with the latest current mood of either partner |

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
`title` (≤120), `body` (≤20 000). **Never deleted** after use (audit H5).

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
`authorId`, `type` (`photo`|`video`), `storagePath` (= Cloudinary public_id `couples/{cid}/moments/{id}/media`), `mediaUrl` (Cloudinary `secure_url`), `caption?`, `localDateKey` (author-local `yyyy-MM-dd`), `localMinutes` (0–1439), `reactions` (map uid → emoji), `createdAt`. Model: `Moment`.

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
