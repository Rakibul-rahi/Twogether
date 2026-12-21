# Project Audit: Together (repo `Twogether`, Flutter package `couple`)

Audit date: 2026-12-11. Read-only audit of the working tree on `main`, including uncommitted changes.
Auditor: Claude Code (technical owner). Product owner: Rakibul Islam.

## 0. Verification performed

| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` (Flutter 3.50.2) | **No issues found** |
| Unit tests | `flutter test` | **4/4 passed** (`test/dates_test.dart` only) |
| Worker typecheck | `worker/node_modules/.bin/tsc --noEmit` (Node 22 via fnm) | **Passes** |
| Firestore rules tests | none exist | **Not verifiable** |
| Device / emulator run | not performed in this audit | Not verified |
| Deployed state (rules, Worker, legacy Functions) | not inspected (would touch production) | **Unknown — see §3 H2/H6** |

Everything below was read from source, not inferred from file names.

## 1. Repository state (important)

- `HEAD` (`fba67cc "first commit"`) **deletes** `functions/` and `firebase/storage.rules`, but the committed app code at HEAD still imports `cloud_functions` / `firebase_storage`. **HEAD does not build on its own.**
- The working tree carries the actual migration, **uncommitted**: 32 modified files (+1025/−379), plus untracked `worker/`, `lib/core/backend/`, `lib/core/widgets/access_gate.dart`.
- Migration intent (from README diff): move from Firebase Blaze (Cloud Functions + Storage) to the free Spark plan + Cloudflare Worker + Cloudinary. Pairing, answer reveal and letter opening moved **into the client**, with Firestore rules as the only enforcement.
- Commit `bd7b56a` says Cloud Functions were **deployed to `us-east1`**. Nothing in the repo shows they were removed from the Firebase project.
- Remote: `github.com/Rakibul-rahi/Twogether`, single branch `main`. No CI, no PR history.

## 2. Inventory: what exists

Legend: ✅ implemented and plausible · 🟡 partial · ❌ missing · 🔴 broken / risky

### Platform & infrastructure
| Area | State | Notes |
|---|---|---|
| Flutter root project (Android + iOS) | ✅ | Package `couple`, Dart SDK ^3.14.2, Flutter 3.50.2. Uses `material_ui` (decoupled Material package) instead of `package:flutter/material.dart`. |
| Firebase init | ✅ | `lib/bootstrap.dart`: `Firebase.initializeApp(DefaultFirebaseOptions.currentPlatform)`; falls back to a "Firebase is not configured" screen on failure. Project `couple-a988a`. |
| Android Firebase config | ✅ | `android/app/google-services.json`, google-services + Crashlytics Gradle plugins. |
| iOS Firebase config | 🟡 | iOS options only in `lib/firebase_options.dart`; no `GoogleService-Info.plist`, no push/associated-domains entitlements, no widget extension. |
| Crashlytics | 🟡 | Fatal errors in non-debug builds; since 2026-12-11 also unexpected handled errors as sanitized non-fatals (`logHandledError`, `ErrorLogObserver`). No user id set (deliberate). Not yet verified in the Firebase console: needs a release build on the dev project. |
| Analytics | ✅ 2026-12-11 | Typed, privacy-first events with an opt-out setting; see `docs/ANALYTICS.md`. Not yet seen in the Firebase console (needs a release build on dev; DebugView can be used earlier). |
| FCM | 🟡 | Token stored on `users/{uid}.fcmTokens`; foreground "tap" → haptic. No local notifications in foreground, no tap-to-open routing, deprecated `getToken()` API. |
| Cloud Functions | ❌ (removed) | Deleted from repo; confirmed not deployed (H2). |
| Cloudflare Worker | 🟡 | `worker/` is complete code but **not deployed**: `wrangler.toml` vars empty, only a `--dry-run` build in `.wrangler/dry`. |
| Cloudinary | 🟡 | Signed direct upload via Worker; app default `WORKER_URL` is a placeholder, so uploads fail unless built with `--dart-define=WORKER_URL=…`. |
| CI / GitHub Actions | ❌ | None. |

### Features
| Feature | State | Notes |
|---|---|---|
| Email/password auth (sign up, sign in, reset) | ✅ | `features/auth`. Creates `users/{uid}` on sign-up. |
| Email verification | ❌ | |
| Social sign-in (Google/Apple) | ❌ | Apple sign-in becomes mandatory on iOS if any other social login is added. |
| Account deletion | 🟡 | Built 2026-12-21 (Settings → Delete account + Worker `/account/delete`); Worker on dev only, no device run, web deletion page not published. |
| Guest browsing | ✅ | Tabs open to guests with `LockedFeature` explainer cards (`core/widgets/access_gate.dart`). |
| Onboarding | ✅ | M1: intro pages, name, sleep window, time zone, notification permission with context, then pairing. Only for accounts created on the phone. |
| Pairing (invite code, sealed first letter, deep link) | 🟡 | Client-side transactions validated by rules. Deep links not wired natively; link domain is a placeholder (`couple.app`). |
| Unpairing (30-day grace, then purge) | 🟡 | Works client-side; purge depends on undeployed Worker cron. |
| Home (partner time, sleep, countdown, days together, tap, latest moment) | ✅ | |
| Moments ("Our Day" split view, photo/video, reactions) | 🟡 | No video playback, no delete UI, no remove-reaction UI, no pagination. |
| **Chat** | ❌ | Placeholder tab only ("coming soon"). Spec tab #3. |
| **Memories** | ❌ | Not started. Spec tab #4. |
| Together: daily question with hidden answers | ✅ | Reveal enforced by rules. UTC day boundary. "Plan our next visit" is a "Coming soon" placeholder. Couple quizzes: built, see DEVELOPMENT_ROADMAP. |
| "Open When" letters (mood / date) | ✅ | Currently its own tab; spec has no Letters tab. |
| Profile (name, sleep window) | 🟡 | No photo, no timezone/city, no partner nickname. |
| Settings & privacy (app lock, sign out, unpair) | 🟡 | App lock has gaps (H7). No notification preferences, no data export. |
| Notifications (in-app centre) | ❌ | Only OS pushes. |
| Android home-screen widget | 🟡 | Text only (`CoupleWidgetProvider.kt`). iOS widget not built. |

### Architecture & code quality
| Area | Assessment |
|---|---|
| Structure | Feature-first: `features/<f>/{domain,data,application,presentation}` + `core/` + `app/`. Sound; keep it. |
| Riverpod | Riverpod 3, hand-written providers (no `riverpod_generator`). Repositories injected via `Provider`; streams via `StreamProvider`; small `Notifier`s for UI state. Side effects (`pushSetupProvider`, `presenceHeartbeatProvider`, `homeWidgetSyncProvider`) are `Provider<void>` watched from `AppShell` — works but unconventional and runs only when deps change, not on each app resume. |
| go_router | `routerProvider` with `refreshListenable` driven by auth + profile streams; `StatefulShellRoute.indexedStack` for tabs. Redirects are reasonable. |
| Freezed / json_serializable | Freezed 3 `abstract class … with _$X` style; `TimestampConverter` handles Firestore timestamps; `dataWithId()` merges doc id. Generated files are committed and current. Writes are hand-built maps (models are read-only DTOs) — acceptable but untyped on the write side. |
| Repository pattern | Present for every feature; repos take `FirebaseFirestore` + `BackendClient` — testable with fakes. |
| Error/loading/empty states | `AsyncValueView` gives loading/error; error text shows raw exception (`'Something went wrong\n$e'`). Several snackbars print raw exceptions. Empty states exist for letters & moments. |
| Tests | 4 unit tests for date helpers. No widget, repository, rules, or Worker tests. |
| Secrets | No secrets in the app. `google-services.json` / `firebase_options.dart` are public config (fine, but restrict the API key in Google Cloud). Worker secrets via `wrangler secret`. ✅ |

## 3. Findings by severity

### Critical / High

| # | Finding | Where | Impact |
|---|---|---|---|
| H1 | 🟡 **Dev backend live and verified 2026-12-11** (Worker `couple-worker-dev`, real Cloudinary upload, FCM path, authz). Production Worker still not deployed; the app default `WORKER_URL` is still a placeholder (use `--dart-define`). Was: **Backend not live.** Worker undeployed; `workerUrl` default is `https://couple-worker.YOUR-SUBDOMAIN.workers.dev`. | `lib/core/backend/backend_client.dart`, `worker/wrangler.toml` | Photo/video upload fails; no push notifications; date-letter unlock pushes and 30-day purge never run. |
| H2 | ✅ **Resolved 2026-12-11:** `firebase functions:list` reports no functions in `couple-a988a`. (Was: legacy Cloud Functions may still be deployed) in `us-east1` (`onTapCreated`, `onMomentCreated`, `onLetterCreated/Updated`, `onAnswerCreated`, `unlockDueLetters`, `purgeEndedCouples`, callables). | commit `bd7b56a` | If the project is still on Blaze: duplicate pushes, an admin transaction racing the client reveal, Storage-based purge. If downgraded to Spark they are dormant. Checked read-only with PO approval; nothing to delete. |
| H3 | ✅ **Fixed 2026-12-11 on branch `milestone-0/stabilise`; not device-tested:** sign-out now deletes this device's `users/{uid}/devices/{token}` document; tokens are no longer partner-readable (S8). Was: **Sign-out keeps the FCM token** on the user doc. | `settings_screen.dart`, `push_service.dart` | A signed-out (or handed-over) phone keeps receiving the partner's notifications, including captions and letter titles. Privacy. |
| H4 | 🟡 **Built 2026-12-21 on branch `feature/private-media` (D6 Phase 1); nothing deployed, existing assets not migrated.** New uploads are `authenticated` (private), resized to ≤2560 px with all metadata stripped on arrival, formats restricted; documents store an unsigned locator (rules refuse a signed URL); the app gets viewable URLs from the Worker's `/media/urls`, which checks couple membership (active couple) or profile ownership and never hands out an image's stored original. Remaining: signed URLs don't expire (a leaked one works until the file is deleted; Phase 2 = Worker proxy), video originals keep their metadata, the migration script and console settings (worker/README) need PO approval. Was: **Media is publicly reachable.** Cloudinary `upload` delivery type; anyone with the URL can view; URLs survive unpair. | `worker/src/cloudinary.ts` | Intimate photos accessible outside the app if a URL leaks. Consider `authenticated` delivery + short-lived signed URLs from the Worker. |
| H5 | 🟡 **Mostly fixed 2026-12-21 (not deployed):** the couple purge and account deletion now delete invites and sealed letters (Worker on dev only); unused expired invites of people who keep their account remain. Was: **Invite data never purged.** `invites/{code}` and `invites/{code}/sealed/letter` (full letter body) remain forever; purge only deletes `couples/{id}/**` and Cloudinary. | `worker/src/index.ts` `purgeEndedCouples` | Data-retention/privacy gap; contradicts "deleted after 30 days". |
| H6 | ✅ **Fixed 2026-12-11; deployed to the dev project and verified there (43-check smoke test); NOT deployed to production.** Tests found that the migrated rules file was broken.** The `path(p)` helper builds single-segment paths (`couples/c1`), so every `get()`/`exists()` errors and every membership check is denied (16 of 40 tests fail; a fixed copy passes all 40). Deployed, the shared space would not work. Proposed fix: `FIRESTORE_SECURITY.md` S0, awaiting approval. Rules tests now exist. Was: **Authorization lives only in Firestore rules, and the rules have zero tests.** Pairing, answer reveal and letter opening are client-driven. The 212-line rules change is uncommitted; deployed rules may differ. | `firebase/firestore.rules` | Any rules regression silently breaks privacy. |
| H7 | ✅ **Fixed 2026-12-11; widget-tested, Android recents preview not device-verified:** the app stays mounted under an opaque cover while the setting loads and whenever the app is not resumed. Was: **App lock leaks content.** Lock state loads asynchronously and defaults to "off", so the app renders private content before locking on cold start; lock only re-arms on `paused` (not `inactive`), and there is no app-switcher privacy cover / `FLAG_SECURE`. | `features/settings/presentation/app_lock_gate.dart` | Content visible in recents screenshot and briefly on launch. |
| H8 | 🟡 **Built 2026-12-21, Worker on dev only.** Was: **No account deletion.** | — | Store rejection (Apple 5.1.1(v), Google Play account deletion policy). |
| H9 | **Repo HEAD is inconsistent** and the whole migration is uncommitted. | git | Risk of losing work; HEAD cannot build. |

### Medium

| # | Finding | Where |
|---|---|---|
| M1 | ✅ Fixed 2026-12-11 (S1/S2): Was: Rules lack schema validation on most writes: no `keys().hasOnly()` on users/moments/letters/taps/couple updates; unbounded `caption`, `title`, `displayName`; `nextVisitAt`/`relationshipStart` types unchecked; `mediaUrl` accepts **any** Cloudinary account's URL. | `firestore.rules` |
| M2 | ✅ Fixed 2026-12-11 (S3): Was: Rules allow an **empty answer** (`text.size() <= 2000`, no minimum) — a partner can "answer" blank to read the other's answer. UI blocks it, rules don't. | `questions/answers` rule |
| M3 | ✅ Fixed 2026-12-11 (S4): Was: A letter's author can delete and recreate `letterContents/{id}` at any time, i.e. **rewrite a letter after delivery/opening**. | `letterContents` create/delete rules |
| M4 | Invite codes are 6 chars × 32 symbols (~1.07e9) and any signed-in user may `get` any code; no App Check or rate limit → enumeration is possible in principle. | `invites` rule |
| M5 | ✅ Fixed 2026-12-11 (`todayKeyProvider` follows `clockProvider`; unit-tested; the UTC day boundary itself is still open, see roadmap M5). Was: `todayKeyProvider` is computed once, so the daily question goes stale across UTC midnight while the app is open; UTC boundary is a poor experience for most couples. | `together_providers.dart`, `dates.dart` |
| M6 | Worker cron unlocks at most 8 letters per 15 min (~768/day globally) and purges 2 couples per run. Fine now, won't scale. | `worker/src/index.ts` |
| M7 | Worker free plan CPU limit (10 ms) vs RS256 JWT signing on a cold isolate — may hit "CPU exceeded". Verify after first deploy. | `worker/src/google.ts` |
| M8 | No rate limiting on `/notify` (tap spam) or `/media/sign` (Cloudinary quota burn). Upload signature doesn't restrict format/size. | Worker |
| M9 | Upload-then-write is not atomic: a failed Firestore write leaves orphaned media. Moment delete exists in the repo but has no UI and swallows media-delete errors. | `moments_repository.dart` |
| M10 | 🟡 Mitigated 2026-12-11 (decision D7): the "Copy invite link" button is removed, so users are no longer handed a link on a domain we do not own; codes are typed by hand. Still open: a real domain plus App Links / Universal Links, and the deep-link listener in `app.dart` stays dormant. Was: Invite deep links: no Android `intent-filter`/App Links, no iOS Associated Domains; placeholder domain `couple.app` is a real domain we don't control — "Copy invite link" hands users a third-party URL. | `pairing_repository.dart`, manifests |
| M11 | ✅ Fixed 2026-12-21: release builds are signed with the upload key from the git-ignored `android/key.properties` (fail without it); id and label final (`com.twogether.app`, "Twogether"). | `android/app/build.gradle.kts` |
| M12 | Presence (`utcOffsetMinutes`, `lastActiveAt`) only refreshes when the provider rebuilds, not on every resume; partner's "local time" drifts after DST/travel until a cold start. | `profile_providers.dart` |
| M13 | ✅ Fixed 2026-12-11 (`friendlyError`/`guarded` in `lib/core/errors`; unit + widget tested; not checked on a device). Was: Raw exceptions shown to users in several places. | `async_value_view.dart`, screens |
| M14 | Letter body has no UI length limit (rules cap 20 000) → opaque permission error; title unlimited. | `write_letter_screen.dart` |
| M15 | Notification permission requested immediately after sign-in with no context (hurts opt-in rate, esp. iOS). | `push_service.dart` |
| M16 | `taps` collection grows forever. | Worker / rules |
| M17 | Naming mismatch: product "Together", repo "Twogether", app/package "Couple". | — |
| M18 | Navigation mismatch with spec: today 4 tabs (Home · Our Day · Together · Letters); spec is 5 (Home · Moments · Chat · Memories · Together). | `app_shell.dart`, `router.dart` |

### Low
- `Unpair` tile shown when not paired. Settings sign-out pops before signing out.
- Ended couples: rules still let ex-members read/delete shared content for 30 days (`isMember` ignores `status`). The app can't navigate there, but the UI text says "you will both lose access". Decide intended behaviour.
- `users` docs readable by the partner include `fcmTokens` and `inviteCode`.
- Home widget stores `latest_media_url` but never shows an image.
- `pubspec.yaml` description is still "A new Flutter project."
- `.idea/` files present locally (ignored, fine).

## 4. Existing architectural decisions (inferred from code + README history)

1. **Free-tier first**: Firebase Spark + Cloudflare Workers free + Cloudinary free. This is why Cloud Functions and Firebase Storage were removed.
2. **Rules as the authorization layer** for client-driven multi-document writes (pairing transaction, answer reveal, letter open) — each step is a single transaction/batch the rules can validate with `getAfter`.
3. **Worker as the only privileged server**, authenticated by Firebase ID token, re-reading Firestore to build push content (so clients can't push arbitrary text).
4. **Everything shared lives under `couples/{coupleId}`**; letter body split from envelope so rules can hide it.
5. **Cloudinary public_id is deterministic** (`couples/{cid}/moments/{mid}/media`) so rules can tie the doc to the upload and purge can delete by prefix.

## 5. Technical debt summary
- Uncommitted migration; no CI; rules untested.
- No tests beyond date helpers.
- Write-side models are untyped maps.
- Side-effect providers instead of a lifecycle-aware controller.
- Deprecated FCM token API in use.
- Placeholder domain, placeholder Worker URL, debug signing.

## 6. Recommended next steps (before any feature work)
1. Commit the current migration on a branch (`chore/spark-worker-migration`) so nothing is lost; open a PR rather than pushing to `main`.
2. Check whether legacy Cloud Functions are still deployed and which rules are live (needs your approval — production).
3. Add a Firestore-rules test suite against the emulator and fix M1–M3 (rules changes need your approval).
4. Fix H3 (token removal on sign-out) and H7 (app lock) — app-only, low risk.
5. Stand up a **dev/staging** Worker + Cloudinary + Firebase project and deploy there first.
6. Decide the open product questions in `DEVELOPMENT_ROADMAP.md` §Decisions, then start Milestone 1.
