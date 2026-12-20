# Voice & Video Calls: Plan (proposal)

Status: **Approved 2026-12-14 (all six decisions in section 8). In progress on branch `feature/calls`, Android first; see section 10.**

Goal: 1:1 audio and video calls between the two partners, free while the user base is small, with a cost curve that stays reasonable as it grows.

## 1. Recommendation

Use **peer-to-peer WebRTC** (`flutter_webrtc`), with **Firestore as the signalling channel** and **Cloudflare Realtime TURN** as the relay fallback. Don't use Agora to start with.

- In a 1:1 call, media flows directly between the two phones in most cases (STUN, free). Only calls where a direct path fails are relayed through TURN, and only those use paid bandwidth.
- Cloudflare is already in the stack (Worker). Its TURN service gets the same 1,000 GB/month free allowance as the SFU.
- Agora's free tier (10,000 participant-minutes/month) covers roughly 5 active couples. After that it costs about 50× more per couple than the P2P path.
- The ringing work (CallKit / full-screen intent, VoIP push) is the same whichever media provider we pick. So Agora stays a cheap escape hatch for media quality later (section 7).

## 2. Capacity of each free tier

Assumptions (results scale in proportion if you change them):
- A typical couple makes **30 min of video calls a day**, which is 900 call-minutes a month.
- Per-participant billing (Agora, ZEGOCLOUD, LiveKit) counts each call-minute twice: **1,800 billed minutes per couple per month**.
- Video is 720p at about 1.5 Mbps each way. A relayed call-minute is about **22.5 MB** of TURN egress (both clients receive from Cloudflare).
- **20% of calls need TURN** (industry rule of thumb is 10–30%; mobile carriers sit at the high end). We'll measure the real share (section 5, phase 3).

| Provider (free tier) | Light, 10 min/day | **Typical, 30 min/day** | Heavy, 60 min/day |
|---|---|---|---|
| Agora: 10,000 min/month | 16 couples | **5** | 2 |
| ZEGOCLOUD: 10,000 min/month | 16 | **5** | 2 |
| LiveKit Cloud Build: 5,000 min, hard cap | 8 | **2** | 1 |
| **P2P + Cloudflare TURN: 1,000 GB/month**, 20% relayed | ~740 | **~250** | ~120 |
| Same, 30% relayed (pessimistic) | ~490 | ~165 | ~80 |

Audio-only calls use about 2% of a video call's bandwidth (Opus at about 40 kbps). On Cloudflare that's effectively free for thousands of couples. On Agora an audio minute still uses up a free minute.

### Monthly cost beyond the free tier (typical usage)

| Active couples | Agora (HD video, $3.99 per 1,000 min) | P2P + Cloudflare TURN ($0.05/GB after 1,000 GB) |
|---|---|---|
| 5 | $0 | $0 |
| 100 | ~$680 | $0 (~405 GB) |
| 250 | ~$1,760 | ~$0 |
| 1,000 | ~$7,140 | ~$150 |
| 10,000 | ~$71,800 | ~$2,000 |

### Other limits that apply first

- **Firestore (Spark):** 20,000 writes/day, shared with the rest of the app. With batched candidates a call costs about 8–10 writes, so about 2,000 calls/day for calls alone. Realistically this limit arrives at a few hundred active couples, before TURN does. The fix is Blaze (same free quota, then cents for signalling; see TD-1).
- **Worker free plan:** 100k requests/day. Calls need about 2 requests each (ICE servers + ring), so this isn't a constraint.

## 3. Architecture

```
Caller app ──Firestore call doc (offer / answer / status)──▶ Callee app
     │                                                         ▲
     ├─▶ Worker POST /calls/ring ──FCM data (Android) / APNs VoIP (iOS)┘   ringing while app is closed
     └─▶ Worker GET  /calls/ice-servers ──▶ Cloudflare TURN credentials    short-lived, paired users only
Media: phone ⇄ phone (STUN) · fallback relay via Cloudflare TURN
```

### Data (Firestore, paths via `firestore_paths.dart`)

`couples/{coupleId}/calls/{callId}`:

| Field | Notes |
|---|---|
| `callerId`, `calleeId` | Must be the couple's two members |
| `type` | `audio` \| `video` |
| `status` | `ringing` → `accepted` → `ended`; or `declined` / `missed` / `busy` / `cancelled` |
| `offer`, `answer` | SDP text (≤ 20,000 chars); offer written only by the caller, answer only by the callee. Either may be rewritten during the call for an ICE restart |
| `callerCandidates`, `calleeCandidates` | ICE candidates written in batches (arrays of `{candidate, sdpMid, sdpMLineIndex}`, ≤ 60 each), not one doc per candidate, to save writes |
| `createdAt`, `answeredAt`, `endedAt` | `@TimestampConverter()` |
| `endedBy` | uid of whoever ended it (server-time `endedAt` written with it) |
| `endReason` | only on `ended`: `hangup` \| `network` \| `error` (a ringing timeout is the `missed` status) |

Rules (a change to `firebase/firestore.rules`, so it needs PO approval, rules tests, and deploy to dev first):
- Only couple members can read or create.
- The caller creates with `status: ringing`.
- Only the callee can move `ringing → accepted|declined`. Either member can move to `ended`.
- Each side may write only its own candidates field.
- The doc stays as a call log: no deletes from the client.

### Worker

- `GET /calls/ice-servers`: verifies the Firebase ID token and that the user is paired. It then calls Cloudflare's `generate-ice-servers` with the TURN key (Worker secret). The credential lifetime is short (a few hours; Cloudflare's maximum is 48 h), and the response goes straight into `RTCPeerConnection`.
- `POST /calls/ring { callId }`: reads the call doc and checks that the caller is the requester and the status is `ringing`. It then sends the push itself, building the text server-side as the existing push convention requires.
  - Android: a high-priority FCM **data** message (no notification block).
  - iOS: an **APNs VoIP push** sent directly with a `.p8` key (ES256 JWT, signed in the Worker). FCM can't send PushKit pushes.
- `POST /calls/cancel` (or ring with `cancel`): stops ringing on the callee's devices when the caller hangs up first.

### App (`lib/features/calls/{domain,data,application,presentation}`)

- `CallRepository` handles Firestore call docs and `BackendClient` calls.
- `CallController` (Notifier) holds the state machine: idle → outgoing/incoming → connecting → connected → reconnecting → ended. All `flutter_webrtc` use lives here, so the media layer can be swapped later.
- Call screen: mute, camera on/off, switch camera, speaker/earpiece/Bluetooth, end, call timer. Loading, error and reconnecting states use `friendlyError` / `guarded`.
- Entry points: a call button on Home and in the future Chat header. Gated by `ensurePaired` (UX only; the rules enforce access).

### Ringing (the hardest part)

- **Android:**
  - The FCM data message triggers `flutter_callkit_incoming`, which shows a full-screen incoming-call UI through ConnectionService.
  - Needs `USE_FULL_SCREEN_INTENT`. On Android 14+ this is granted only to calling or alarm apps, so it's declared in Play Console.
  - The ongoing call runs a foreground service with types `phoneCall|camera|microphone`.
- **iOS:**
  - PushKit + CallKit are mandatory for ringing while the app is closed.
  - Every VoIP push **must** be reported to CallKit straight away, or iOS terminates the app and eventually stops delivering VoIP pushes. So the Worker only sends a VoIP push for a real, still-ringing call.
- Ringing times out after 45 s and becomes `missed`, with a regular push for "Missed call".
- If the callee is already in a call, they're `busy`.

## 4. Why not Agora at the start

With Agora we'd still build all of section 3 except the peer connection and TURN credentials. We'd also need an Agora token endpoint in the Worker (AccessToken2, HMAC-SHA256). Agora saves about a week of engineering. In return it costs about $7/couple/month at typical usage, versus about $0.15 on P2P + TURN.

Agora's real advantage is media quality on poor networks and long international routes. That's why the media layer stays swappable (section 7).

## 5. Phases

| Phase | Scope | Rough effort |
|---|---|---|
| 0. Approvals | Section 8 | — |
| 1. In-app calls | Audio + video while both apps are open; Firestore signalling; `/calls/ice-servers`; rules + rules tests; call screen | 1–1.5 weeks |
| 2. Ringing | `/calls/ring` + cancel; Android full-screen call; iOS PushKit/CallKit; decline / busy / missed / 45 s timeout; call log entries | 1.5–2 weeks |
| 3. Robustness | ICE restart when switching between Wi-Fi and mobile data, with a "Reconnecting…" UI; video bitrate cap (about 1–1.5 Mbps); audio-only fallback; Bluetooth/headset routing; background audio; proximity sensor on audio calls | ~1 week |

Phase 3 also adds analytics (typed `AppAnalytics` methods, plus entries in `docs/ANALYTICS.md` and `analytics_test.dart`):
- `call_started { type }`
- `call_connected { type, relayed: bool }`
- `call_ended { type, duration_bucket, end_reason }`

`relayed` gives us the real TURN share for the capacity model. No ids and no free text.

**Blocker:** calls depend on the Worker and the hardened rules being deployed (Milestone 0).

## 6. Testing

- Unit: `CallController` state transitions (fake repository), timeout/busy/cancel paths.
- Rules tests: membership, status transitions, offer/answer ownership, candidate field ownership, no delete.
- Worker: typecheck, plus tests for `/calls/ring` authorization (non-member, wrong status, not the caller).
- Device matrix (manual, needs 2 physical devices): Android↔Android, Android↔iOS, iOS↔iOS. For each: app open / backgrounded / killed; Wi-Fi↔Wi-Fi, Wi-Fi↔mobile data, mobile data↔mobile data (forces TURN often); switching networks mid-call; Bluetooth headset.
- The iOS simulator can't receive VoIP pushes or use the camera properly, so iOS must be tested on a real device.

## 7. Scaling triggers

| Trigger | Action |
|---|---|
| Cloudflare Realtime egress > ~800 GB/month | Billing alert in Cloudflare; pay $0.05/GB. No code change. |
| Firestore writes near the Spark limit | Move to Blaze (also unblocks TD-1). Signalling costs stay at cents. |
| Poor quality on specific routes or countries | Swap only the media layer in `CallController` to Agora (or Cloudflare Realtime SFU). Signalling, ringing and UI stay. About 1 week. |
| Group calls or recording | Cloudflare Realtime SFU (same 1,000 GB pool) or LiveKit. |

## 8. Decisions (PO, all approved 2026-12-14)

1. **Approach:** P2P + Cloudflare TURN (recommended) or Agora.
2. **New packages:** `flutter_webrtc`, `flutter_callkit_incoming`. `firebase_messaging` is already present.
3. **New Cloudflare product:** Realtime TURN. Create a TURN key in the Cloudflare account. **Found 2026-12-14: activating Realtime requires a card on file**, even for the free allowance. **PO decision 2026-12-14: STUN only for now**; **superseded 2026-12-18: the PO added a card and the dev Worker now uses a Cloudflare TURN key** (see section 9). Prod still needs its own key.
4. **Rules change:** a new `calls` collection in `firestore.rules`, with tests, deployed to dev first.
5. **Apple:** an APNs `.p8` key with VoIP push enabled, stored only as a Worker secret (never in the app or the repo).
6. **Play Console:** declare full-screen intent use for calling.

## 10. Implementation plan (approved 2026-12-14)

Android first; iOS ringing waits for a Mac (iOS flavors aren't set up yet). Same pattern as Chat: one layer at a time, a checkpoint after each.

| # | Layer | Status |
|---|---|---|
| 1 | Rules + rules tests (`calls` collection) | **Done** (not deployed): 13 tests, mutation-checked (10 mutations, each caught) |
| 2 | Worker: `POST /calls/ice-servers`, `POST /calls/ring` (busy check, data-only push), `POST /calls/cancel`; the 15-min cron marks abandoned `ringing` calls `missed` and sends "Missed call" | **Done** (not deployed): 22 Worker tests, mutation-checked. Needs a Cloudflare TURN key (secrets `TURN_KEY_ID`, `TURN_KEY_API_TOKEN`); without it the Worker hands out STUN only |
| 3 | `Call` model, paths, `CallRepository`, `CallController` (state machine; all `flutter_webrtc` use behind `CallMedia`), 45 s timeout, 30 s connect timeout, batched candidates (≤ 60), incoming-call watcher; unit tests | **Done**: 34 tests (fakes enforce the rules' status moves), mutation-checked. `WebRtcCallMedia` is untested until a device run |
| 4 | Call screen + Chat-header / Home entry points; in-app incoming-call screen while the app is open | **Done**: `/call` full-screen route opened by `callNavigationProvider`; ringing / connecting / timer / ended states, mute, camera, flip, speaker; screen kept on for video (`wakelock_plus`); back button can't leave a live call; Android camera/mic/audio/Bluetooth permissions declared (flutter_webrtc asks at call time), iOS usage texts updated. 12 widget tests. Dev APK builds; never run on a device |
| — | Checkpoint A: rules + index + Worker **deployed to dev 2026-12-14** (Worker `bd8f52e9`); next: two Android phones, two Android phones, both apps open. STUN only: test once on the same Wi-Fi and once Wi-Fi↔mobile data, and note any call that never connects (that's the share TURN would have rescued) | |
| 5 | Android ringing: data push → `flutter_callkit_incoming` full-screen UI from the background handler, stale-push guard, foreground service, manifest permissions, missed-call notification → Chat | **Built, not run on a device** (see "Layer 5 notes"). 33 new tests, mutation-checked; release dev APK builds with the plugin's components merged. Dev Worker redeployed 2026-12-14 (`6c218a7d`: the ring push carries `coupleId`; without it the app ignores rings) |
| — | Checkpoint B: device QA (open / background / killed; decline, busy, missed) | |
| 6 | Robustness + analytics: ICE restart on network change, bitrate cap, audio fallback, Bluetooth/proximity, `call_*` events, call history, `docs/CALLS_QA_CHECKLIST.md` | |
| 7 | iOS: flavors, APNs VoIP key (Worker secret), PushKit/CallKit, Info.plist; real-device test (needs a Mac) | |

Worker notes (layer 2):
- All routes are POST with `coupleId`, like the rest of the Worker (the proposal's `GET` became `POST`).
- "Busy" inside a couple can only mean both partners called each other at the same moment: the later call is closed as `busy` and doesn't ring, so the apps show the earlier call (incoming on one phone, outgoing on the other). An accepted call left open by a crashed app is not treated as busy; layer 6 handles stale calls.
- Ring pushes carry `createdAt` and expire after 45 s; the app must also ignore a ring whose call is no longer `ringing`.
- `/calls/cancel` is called by the caller after writing `cancelled` or `missed`; from the callee's side both are a missed call, so one `call_missed` push stops the ringing and leaves the notice. iOS gets ordinary alerts for these pushes until layer 7 (VoIP).

Layer 5 notes:
- New package (approved): `flutter_callkit_incoming` 3.1.6. On Android it brings its own full-screen incoming-call screen, lock-screen ring, missed-call notification, a Telecom connection, and the foreground service (`phoneCall|microphone|camera`) with its permissions (merged into our manifest). `proguard-rules.pro` keeps its classes in release builds.
- Flow, app closed or in the background: Worker `/calls/ring` sends a data-only push (`type: call`, `callId`, `coupleId`, `callerName`, `callType`, `createdAt`) → `DoodleMessagingService` passes it on → Dart background handler (`push_service.dart`) → `handleCallPush` → ring screen. A ring older than 75 s is ignored (FCM's own 45 s TTL comes first; 75 s leaves room for a fast phone clock). `call_missed` stops the ring and leaves a "Missed call" notification, but only for a call still ringing here.
- Accept: the plugin starts the app; the app finds the accepted call through `activeCalls()` (or the tap event if it was already running), waits until it is signed in and the couple is loaded, reads the call document and answers it. An answer that waited more than 90 s is dropped.
- Decline with the app closed: the plugin's own background engine runs `callkitBackgroundHandler`, which starts Firebase, takes the saved sign-in and writes `declined`, so the caller sees it at once. With the app running, the controller does it.
- With the app open the call shows from Firestore as before; the push is ignored (foreground messages aren't handled), so nothing rings twice. If both are up (app opened while the ring screen is showing), answering in the app takes the ring screen down.
- A call in progress (started here, or answered in the app) starts the plugin's ongoing-call notification: that is the foreground service that keeps the microphone and camera alive in the background. "Hang up" on it ends the call.
- `MainActivity` stays `singleTop` (the plugin's README suggests `singleInstance`, which could break the photo picker). If Accept from the lock screen doesn't bring the app to the front on a device, that is the first thing to change.
- Not built: Android 14+ full-screen-intent permission prompt (`canUseFullScreenIntent`); Play Console declaration (decision 6); battery-optimisation tips; iOS (layer 7: the callkit ids must become UUIDs there).

Checkpoint B (device QA, two Android phones, dev build + redeployed dev Worker):
1. App open on both: unchanged from checkpoint A.
2. Callee's app in the background (home screen), then closed (swiped away), then screen locked: the caller starts a voice call, then a video call. The callee's phone rings with the full-screen call screen.
3. Accept from the ring screen in each state above: the call connects. Decline: the caller sees "Call declined" within a few seconds.
4. Caller cancels while it rings: the ring stops and a "Missed call" notification appears. Let it ring out (45 s): the same.
5. During a call, press Home on one phone for a minute: the audio keeps going and an ongoing-call notification is shown; "Hang up" on it ends the call.
6. Try a phone with aggressive battery saving (Xiaomi, Oppo, Samsung "sleeping apps"): note whether a closed app still rings.

Rules notes: a race (callee answers while the caller cancels) is settled by the rules, since each transition requires the current status, so the second write is refused and the client must treat that as "the call already ended". The Worker (admin) is the only writer of `busy`/`missed` when a client can't do it.

## 9. Open questions & caveats

- **Loudspeaker on voice calls (2026-12-21):** reported: the speaker button had no effect, voice calls stayed on the earpiece. Cause: `flutter_callkit_incoming` 3.1.6 registers every call as a self-managed Telecom call, and Telecom then owns the audio route, so WebRTC's `Helper.setSpeakerphoneOn` (AudioManager) is overridden; the plugin's own `setAudioRoute` is an empty stub on Android. Fix: `NativeCallUi.routeAudio` asks `MainActivity` (channel `couple/call_audio`) to call `setAudioRoute` on the plugin's `CallkitConnection` (speaker, else Bluetooth if available, else earpiece/wired), once the media connects, again a second later, and on every tap of the speaker button; WebRTC's switch stays as the fallback. Not verified on a phone.
- **Connection details back on the call screen in dev builds (2026-12-21):** to find why calls between two networks stay on "Connecting…" although the dev Worker hands out the Cloudflare relay (the Worker log showed no relay warning). `callDiagnosticsVisibleProvider` is `!appEnv.isProd`; remove again once the cause is found.
- **Cloudflare TURN on dev (2026-12-18, PO has a card on file):** the PO created a TURN key and set `TURN_KEY_ID`, `TURN_KEY_API_TOKEN`, `CF_ACCOUNT_ID` and `CF_ANALYTICS_API_TOKEN` (analytics token: Account Analytics: Read only) as dev Worker secrets, and the three `TURN_STATIC_*` secrets were deleted so the fixed-login relay no longer takes precedence (no Metered secrets are set on dev either). No Worker redeploy was needed (secrets apply at once, code unchanged). **Result: a call between two different networks connected** (reported by the PO on a dev build). Not verified: whether the relay-only switch was on, so the call may have gone direct rather than through TURN; the analytics usage query against the real API (check the Worker log for `TURN usage could not be checked`, which means it failed and the Worker fell back to STUN only). Prod untouched; prod needs its own TURN key and secrets.
- **Result (2026-12-17):** with the Metered login saved as the fixed-login relay (`TURN_STATIC_*`), a call between two networks connected (`ICE Completed`, path `srflx ↔ relay`). Video then showed only the caller's own preview: the partner's stream was announced before the screen listened (lost: plain broadcast stream) and the video track arrives in a second announcement of the same stream that the renderer ignored. Fixed with a replaying stream (`LatestValue`) and re-attaching the renderer on every announcement. Not yet confirmed on a device.
- **Metered Open Relay (2026-12-17, PO choice, after ExpressTURN's free server didn't connect two phones on different networks although both got relay candidates):** the Worker calls Metered's credentials API with the app name and the credential's API key (`METERED_APP_NAME`, `METERED_API_KEY`, optional `METERED_REGION`), hands the list to paired members, reuses it for 10 minutes, and uses it before the fixed-login and Cloudflare relays. If Metered doesn't answer properly it falls through to those, then STUN only. The key is credential-scoped (Metered says it is safe for clients) and doesn't expire: same accepted risk as below. The free allowance is unclear: Metered's Open Relay page says 20 GB a month, its pricing page says 500 MB; check the dashboard. Not yet verified on a real call.
- **Relay provider (2026-12-17, PO):** a free ExpressTURN account (sign-up needed no card). The Worker hands its server and fixed login to paired members (`TURN_STATIC_URL`, `TURN_STATIC_USERNAME`, `TURN_STATIC_PASSWORD`); it takes precedence over Cloudflare, and the 800 GB guard doesn't apply to it (no card, so the provider's own free limit is the limit). Seen 2026-12-17: the first version of the Worker rejected the pasted address as malformed (log: "incomplete or malformed") and silently gave STUN only, so calls between networks stayed on "Connecting…"; the parser now accepts the usual spellings (`turn:`/`turns:`/none, `//`, `?transport=`, trailing slash, no port) and the log names the setting that is wrong. Accepted risk: the login doesn't expire and anyone signed in and paired can read it from their phone and use up the allowance. Before a public release, move to short-lived credentials. Not yet verified: a real relayed call, the free plan's server locations, and ExpressTURN's terms.

- **Relay limit (2026-12-17, PO):** the Worker hands out TURN credentials only while the account has relayed less than 800 GB in the last 31 days (`TURN_MONTHLY_LIMIT_GB` overrides), read from Cloudflare's analytics (`callsTurnUsageAdaptiveGroups`); the reading is reused for 5 minutes. If usage can't be read (no `CF_ACCOUNT_ID` / `CF_ANALYTICS_API_TOKEN`, error, unexpected answer) the answer is STUN only. Not a hard guarantee: analytics are sampled, credentials already issued live for up to 4 hours, and a leaked TURN key bypasses the Worker. The analytics query has only been run against a fake; check it on dev once the token exists (a `TURN usage could not be checked` line in the Worker log means it failed). Seen on a real call 2026-12-17: without TURN, two phones on different networks ring but stay on "Connecting…".

- **TURN relay vs. a card on file (PO chose STUN only for now, 2026-12-14; revisit before release):** Cloudflare Realtime needs a card even for the free 1,000 GB. Without TURN, calls where no direct path exists (some mobile carriers, strict NATs: the 10–30% estimate) fail to connect. Switching the TURN provider later is a Worker-only change (`/calls/ice-servers`); the app doesn't care where the servers come from.

- The 20% TURN share is the biggest unknown in section 2. Phase 3 analytics will measure it.
- Agora's docs conflict on whether the 10,000 free minutes still apply to newer accounts on package pricing. Not relevant if we go P2P, but check the console if we ever switch.
- LiveKit's free-tier figures came from third-party pages, not LiveKit's own pricing page.
- Pricing checked 2026-12-13. Re-check before committing to any provider.

## Sources

- Agora pricing: https://www.agora.io/en/pricing/
- Agora 10,000 free minutes: https://docs.agora.io/en/api-reference/faq/account/billing_free
- Agora billing policies: https://docs.agora.io/en/introduction/billing/billing-policies
- Cloudflare Realtime SFU/TURN pricing: https://developers.cloudflare.com/realtime/sfu/pricing/
- Cloudflare TURN FAQ: https://developers.cloudflare.com/realtime/turn/faq/
- Cloudflare TURN credentials: https://developers.cloudflare.com/realtime/turn/generate-credentials/
- ZEGOCLOUD pricing: https://www.zegocloud.com/pricing
- LiveKit quotas and limits: https://docs.livekit.io/deploy/admin/quotas-and-limits/
