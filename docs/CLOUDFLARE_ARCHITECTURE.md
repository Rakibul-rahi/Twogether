# Cloudflare Worker Architecture

Code: `worker/` (TypeScript, `jose` only runtime dependency). Name `couple-worker`. Status: **dev deployed and verified end to end (2026-12-11)**: `couple-worker-dev`, see `docs/ENVIRONMENTS.md`. Production Worker: not deployed (prod vars/secrets not set).

## 1. Responsibilities today
| Endpoint / trigger | Purpose | Auth & validation |
|---|---|---|
| `POST /notify {coupleId, event, id?}` | Push to partner for `paired`, `tap`, `moment`, `letter`, `letter_opened`, `answer` | Firebase ID token verified against Google JWKS (issuer/audience = project). Caller must be in `couples/{coupleId}.members`. Worker re-reads the referenced doc and checks the caller authored it, then builds the text server-side. |
| `POST /media/sign {coupleId, momentId, type}` | Cloudinary signed-upload params for public_id `couples/{cid}/moments/{mid}/media`, `overwrite=false` | Member + couple `active` |
| `POST /media/delete {coupleId, momentId}` | Destroy a moment's asset | Member + moment author |
| `POST /media/sign {coupleId, messageId}` | Signed-upload params for public_id `couples/{cid}/chat/{callerUid}/{messageId}` (image only; id `[A-Za-z0-9]{1,40}`); takes precedence over `momentId` if both are sent | Member + couple `active` |
| `POST /media/delete {coupleId, messageId}` | Destroy the caller's own chat photo for that id (path built from the caller's uid, so nothing outside their own chat folder; works if the message is already unsent or never sent) | Member (also after unpairing, like other kinds) |
| `POST /media/sign {profilePhotoId}` | Signed-upload params for public_id `users/{callerUid}/profile/{profilePhotoId}` (image only; id `[A-Za-z0-9]{1,40}`). Dev only so far | Signed-in caller; no couple needed |
| `POST /media/delete {profilePhotoId}` | Destroy one of the caller's own profile photos (path built from the caller's uid). Dev only so far | Signed-in caller |
| `POST /notify {coupleId, event: "message", id}` | Push the stored message to the partner: sender's first name + first ~80 characters (photo: "Sent you a photo"); tagged `chat` so a burst replaces itself (Android tag + collapse key, iOS collapse id); nothing if the recipient muted chat; refused if not the author's or older than 2 minutes | Member + message author |
| `POST /couple/reconnect {code}` | Caller's email must be confirmed (403 otherwise). If the code's owner and the caller were a couple that was unpaired < 30 days ago, re-open that couple (status active, both `coupleId`s restored, code marked used) in ONE atomic commit with updateTime preconditions. Otherwise `{reconnected:false}` and the app pairs normally | Signed-in caller; everything re-checked from stored documents: code valid, unused, unexpired and not the caller's own; both users unpaired; an ended couple with exactly these two members and `purgeAfter` in the future. Malformed codes are "nothing to restore", never an error |
| `POST /account/delete {}` | Deletes the caller's account (built 2026-12-21, deployed to **dev only**): every couple they are in ends now with `purgeAfter = now` (an active one exactly like an unpair, partner's `coupleId` cleared in one commit, partner gets an `account_closed` push; an ended one has its purge brought forward), so the cron deletes the shared space within ~15 min; then their invites (+ `sealed/letter`), `users/{uid}/devices/*`, Cloudinary `users/{uid}/`, `users/{uid}`, and last the Firebase Auth account (Identity Toolkit `accounts:delete`; `USER_NOT_FOUND` counts as done, so the call can be repeated) | Signed-in caller whose ID token has `auth_time` < 5 min old (the app re-asks for the password); 401 otherwise. Needs the service account to hold the `identitytoolkit` scope's permission (Firebase Admin SDK service account: yes; not yet checked on dev) |
| `POST /calls/ice-servers {coupleId}` | Cloudflare Realtime TURN credentials (TTL 4 h) for one call, `{iceServers, relay}`; with `METERED_APP_NAME` + `METERED_API_KEY` it answers Metered's server list (used first, cached 10 minutes; falls through if Metered fails); with the three `TURN_STATIC_*` secrets it answers STUN plus that fixed-login relay; without those or the `TURN_KEY_ID`/`TURN_KEY_API_TOKEN` secrets it answers STUN only (`relay:false`), and also once 800 GB were relayed in the last 31 days or the usage can't be read (needs the `CF_ACCOUNT_ID` and `CF_ANALYTICS_API_TOKEN` secrets); Cloudflare refusing → 502 | Member of an active couple |
| `POST /calls/ring {coupleId, callId}` | Data-only push to the callee (`type: call`, Android TTL / APNs expiry 45 s), text built from the stored call. If an earlier call between the two is still ringing (both called at once), this call is closed as `busy` (updateTime precondition) and doesn't ring. Returns `{rang, status}` | Member of an active couple; the requester is the call's caller, the callee is the other member, status `ringing`, created < 60 s ago |
| `POST /calls/cancel {coupleId, callId}` | Data-only `call_missed` push to the callee: stops the ringing and shows "Missed call" | Caller only; status `cancelled` or `missed`, ended < 2 min ago (409 otherwise / 403 for replays) |
| cron `*/15 * * * *` | `unlockDueLetters` (8/run), `purgeEndedCouples` (2/run: Cloudinary prefix delete + all Firestore descendants) and `sweepAbandonedCalls` (8/run: calls still `ringing` 2 min after creation → `missed` with an updateTime precondition; `call_missed` push if < 1 h old and the couple is active) | — |

Push targets: `notifyUser` reads `users/{uid}/devices` (5 most recently updated, via Firestore REST `runQuery`, shape verified against the emulator) plus the legacy `fcmTokens` array until migrated, and deletes devices FCM reports as unregistered.

Modules: `index.ts` (routing, handlers, jobs) · `google.ts` (Env, service-account OAuth token cached per isolate, ID-token verification, `HttpError`) · `firestore.ts` (minimal REST client) · `push.ts` (FCM v1 send, dead-token pruning) · `cloudinary.ts` (sign uploads, signed delivery URLs, destroy, delete-by-prefix).

Config: optional var `MEDIA_TAG` (dev only: added to every signed upload, covered by the signature; see ENVIRONMENTS.md); vars `FIREBASE_PROJECT_ID`, `FIREBASE_CLIENT_EMAIL`, `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`; secrets `FIREBASE_PRIVATE_KEY`, `CLOUDINARY_API_SECRET` (via `wrangler secret put`; local `.dev.vars`, git-ignored).

## 2. Ownership boundary: Cloudflare Worker vs Firebase Cloud Functions

Overlap: both could send pushes, run schedules, react to data, and hold the Firebase admin credential.

**Rule: one owner per capability. The Worker owns everything server-side today.**

| Capability | Owner | Why |
|---|---|---|
| Push notification sending (FCM v1) | **Worker** | Specified in brief; works on Spark |
| Cloudinary signing / deletion / purge | **Worker** | Cloudinary secret must live in one place |
| Scheduled jobs (letter unlock, purge, cleanup of invites/taps) | **Worker** (Cron Triggers) | Specified in brief; Functions schedules need Blaze |
| Signed media delivery URLs (`POST /media/urls`, authenticated delivery, D6) | **Worker** | Cloudinary secret |
| Authorization of client writes | **Firestore rules** | Not a server job |
| Firebase-event reactions (Auth user deleted, Firestore onWrite integrity, counters) | **Cloud Functions — only if Blaze is approved** (TD-1) | Requires Eventarc triggers the Worker can't receive |
| Server-authoritative callables (e.g. pairing, account deletion) | Worker by default; Functions only if Blaze is approved and we move pairing server-side | Keep one HTTP API surface |

If Functions are adopted: they **must not** send pushes or touch Cloudinary directly — they call the Worker (internal shared-secret endpoint) or write a doc the Worker processes. Legacy Functions in `us-east1` must be confirmed deleted to avoid double pushes (audit H2).

## 3. Known gaps
| # | Gap | Fix |
|---|---|---|
| W1 | Not deployed; app has placeholder `WORKER_URL` | Create `dev` + `production` envs in `wrangler.toml`; pass URL via `--dart-define` per flavor |
| W2 | 🟡 Built 2026-12-21 (`feature/private-media`, not deployed): uploads are `type=authenticated`; `POST /media/urls` signs delivery URLs (Cloudinary's documented SHA-1 signature, pinned to the docs' worked example; checked end to end on dev) for the caller's active couple and both partners' profile photos; images always go through a transformation. Open: signed URLs don't expire (token auth is a paid add-on; Phase 2 = stream media through the Worker); migrate existing assets with `worker/scripts/migrate-private-media.mjs` | |
| W3 | 🟡 Formats restricted and images capped at 2560 px with metadata stripped (signed `allowed_formats` + incoming transformation, 2026-12-21, not deployed). Open: no byte-size cap for uploads | Upload preset with max file size |
| W4 | No rate limiting | Cloudflare Rate Limiting binding or Durable Object/KV counter per uid on `/notify` & `/media/sign` |
| W5 | ✅ Invites fixed 2026-12-21 (dev only): the purge also deletes `invites` whose `coupleId` is the couple, with their `sealed/letter`. Still open: taps never cleaned | Extend cron |
| W6 | Cron throughput (8 letters / 2 couples per run) | Batch writes, paginate until the subrequest budget is used; Paid plan if needed |
| W7 | Free-plan CPU limit vs RS256 signing on a cold isolate | ✅ Double signing fixed 2026-12-11: concurrent callers now share one in-flight token exchange, and a failed exchange is retried by the next caller (tested). Still unmeasured on the real runtime: check `wrangler tail --env dev` for "exceeded CPU"; cache in KV if needed |
| W8 | ✅ Unit tests added 2026-12-11 (`worker/test`, vitest in plain Node with a fake Google/FCM/Cloudinary backend; 37 tests). Not covered: behaviour inside the real Workers runtime (CPU limits, `wrangler dev`); consider `@cloudflare/vitest-pool-workers` later | |
| W9 | `scheduled` swallows per-job failures silently | `Promise.allSettled` + structured `console.error` |
| W10 | Ended couples can still trigger `/notify` | Require `status == active` except for system events |

## 4. Deploy (approval required)
```powershell
cd worker; npm install; npx wrangler deploy --env dev
```
Production deploy only after PO approval. Logs: `npx wrangler tail`.
