# Environments (dev / prod)

| | **prod** | **dev** |
|---|---|---|
| Firebase project | `couple-a988a` (alias `prod` in `.firebaserc`) | `couple-dev-j9ul6` (alias `dev`), created 2026-12-11 on the free Spark plan |
| Cloudflare Worker | `couple-worker` (not deployed) | `couple-worker-dev`, **deployed 2026-12-11**: `https://couple-worker-dev.rakibulislam-rahi-rir.workers.dev`, cron every 15 min |
| Cloudinary | production cloud, untagged | the **same cloud** (PO decision 2026-12-11); the dev Worker signs every upload with the tag `couple-dev` (`MEDIA_TAG`), so dev test media is identifiable and can be deleted by tag |
| App build (Android) | `flutter run` / `flutter build apk` (default flavor `prod`) | `--flavor dev` (shows a DEV banner; app name "Couple Dev"; installs next to prod) |
| Android package / iOS bundle | **`com.twogether.app`** (switched 2026-12-21; iOS bundle id set, scheme/plist wiring still to do on a Mac) | **`com.twogether.app.dev`** (Android flavor done; iOS scheme still to do on a Mac) |

**Rules of the road**
- Everything is tried on dev first. Nothing goes to prod without the product owner's explicit OK.
- **Always pass `--project dev` or `--project prod`** to Firebase CLI commands. `.firebaserc` defines both aliases and no default, so `firebase use` reports "No active project" and a bare `firebase deploy` has no target and refuses to run. (Correction: until the dev alias was added, the CLI used the single `prod` alias as its default, so a bare deploy would have targeted production. That is no longer the case. Do not run `firebase use <alias>`, it would make that alias the default again.)
- Secrets (`FIREBASE_PRIVATE_KEY`, `CLOUDINARY_API_SECRET`) are set per environment with `wrangler secret put … --env dev`. Never commit a service-account JSON or `.dev.vars`.
- Dev and prod must never share a Firebase project or Worker. They **do** share the Cloudinary cloud (and its quota); dev uploads carry the signed tag `couple-dev`. Public ids (`couples/{cid}/moments/{id}/media`) are identical in form, which is safe because couple ids are random Firestore ids; never delete media in the shared cloud except by that tag or by a specific `couples/{cid}/` prefix of a dev couple.

## What is already in the repo (2026-12-11)
- `worker/wrangler.toml`: `[env.dev]` (name, cron, empty vars). Verified with `wrangler deploy --dry-run` for both environments; nothing deployed.
- `lib/core/config/app_env.dart` + `firebase_env.dart`: `APP_ENV` selects the Firebase options; default is prod.
- `lib/firebase_options_dev.dart`: **placeholder** that throws until step 2 below overwrites it. A dev build shows "Firebase is not configured" until then.
- `.firebaserc`: alias `prod` only (no dev alias until the dev project exists).

## Private media (D6 phase 1) deployed to dev, 2026-12-21 (PO approved)
From commit `418551c` on `feature/private-media` (PR open, not merged): `firestore.rules` released to `couple-dev-j9ul6` (dry run first; indexes unchanged), accepting `upload|authenticated` media locators and refusing signed URLs; dev Worker `ff380c94-e98f-452d-8992-cf3ce332f130` (was `d62460bb`): uploads signed as `authenticated` with metadata stripping and format limits, new `POST /media/urls`, signed doodle push image, deletes covering both delivery types. Checked first that nothing live on dev is rolled back: the branch's base Worker is identical to `dfbed75`, and every branch that deployed rules is merged into main. Verified: 142 Worker tests, typecheck and 164 rules tests before deploying; afterwards `/media/urls` and `/media/sign` answer 401 without a token or with a forged one and 405 to GET; the six secrets are unchanged. Update, same day: the first end-to-end check (`firebase/rules-tests/smoke/dev-private-media-smoke.mjs`) showed Cloudinary refusing the Worker's signed URLs (401): they used the Node SDK's 32-character SHA-256 style with a `v1/` segment. Fixed in `cc20e4e` to the algorithm Cloudinary documents (SHA-1, 8 characters, over the path after the signature, no `v1/`) and the dev Worker redeployed as `0b40da06-9781-40e9-8b18-2a7c7a4de080`. Verified on dev with real Cloudinary and Firebase, 26/26 checks: private (`authenticated`) storage; a JPEG with GPS, camera make and 30 KB of metadata stored as 368 bytes; SVG refused; a signed URL refused by the rules and the unsigned locator accepted; bare, public-type and unsigned-resize URLs answer 401; the partner's signed thumbnail and full-size URLs load without EXIF/GPS; an edited size answers 401; outsiders refused (403 / null); delete removes the file (signed URL then 404); no URLs after an unpair. Not verified: the widget and doodle push on a phone, the app's `NetworkPhoto` on a device, videos. Existing assets NOT migrated (still public); console settings not changed apart from 2FA (PO, 2026-12-21). Older dev app builds can no longer save media. Prod untouched.

## Account deletion deployed to dev, 2026-12-21 (PO approved)
From commit `dfbed75` on `feature/account-deletion` (stacked on `feature/login-security`, so it also carries the email-verification check of `/couple/reconnect`): dev Worker `d62460bb-d973-42e3-9a83-bbefd231c7ec` (was `83d24139`). Adds `POST /account/delete`, the `identitytoolkit` OAuth scope for every token exchange, and invite deletion in the couple purge. No rules or index change. No other branch has Worker changes this one lacks (checked by diff), so nothing deployed earlier was rolled back. Verified: 131 Worker tests and typecheck before deploying; the dry run targeted `couple-dev-j9ul6`; afterwards `/account/delete` answers 401 without a token or with a forged one and 405 to GET, and the six secrets are unchanged. Not verified: a real deletion (needs a signed-in dev account on a phone), that the service account may delete Auth users, and the partner push. Prod untouched.

## Calls: Cloudflare TURN on dev, 2026-12-18 (PO)
The PO added a card to Cloudflare, created a TURN key and set `TURN_KEY_ID`, `TURN_KEY_API_TOKEN`, `CF_ACCOUNT_ID`, `CF_ANALYTICS_API_TOKEN` on the dev Worker; the three `TURN_STATIC_*` secrets were deleted (they took precedence over Cloudflare). Secrets only, no deploy. Verified: `wrangler secret list --env dev` shows the four Cloudflare secrets; the endpoint answers 401 without a token; the PO reports a call between two different networks connected. Not verified: that the call was relayed (relay-only switch), and the analytics usage query. Prod untouched: it needs its own TURN key and secrets.

## Calls: ExpressTURN relay on dev, 2026-12-17 (PO approved)
The PO stored `TURN_STATIC_URL`, `TURN_STATIC_USERNAME`, `TURN_STATIC_PASSWORD` (free ExpressTURN account, no card) on the dev Worker, then dev Worker `1384784b-6f39-464f-bc42-f50cc1e86858` (was `2b788424`) was deployed: `/calls/ice-servers` hands paired members STUN plus that relay. Verified: 109 Worker tests and typecheck before deploying; the three secret names are present (`wrangler secret list`); the endpoint answers 401 without a token. Not verified: that the values are valid or that a call relays (needs a call between two different networks). Prod untouched.

## Profile photos deployed to dev, 2026-12-20 (PO approved)
From the working tree of branch `feature/profile-photo` (not committed at the time): `firestore.rules` released to `couple-dev-j9ul6` (dry run first; indexes unchanged), pinning `users/{uid}.photoUrl` to the owner's own Cloudinary profile folder; and dev Worker `8b9a5e77-c06c-4359-837a-a0b333ff53cf` (was `b3050b5d`): `/media/sign` and `/media/delete` with `profilePhotoId`. Prod untouched. Verified: 161 rules tests, 122 Worker tests and typecheck before deploying; both endpoints answer 401 without a token or with a forged one; the six secrets are still present. Not verified: a real upload by a signed-in user (needs a device or throwaway dev accounts).

## Together Mode deployed to dev, 2026-12-18 (PO approved)
From branch `feature/date-night` (top of the Together Mode stack; its Worker and rules contain everything the calls work had deployed, since `feature/calls` changed neither after the stack's base): `firestore.rules` released to `couple-dev-j9ul6` (`firebase deploy --only firestore:rules --project dev`, dry run first; indexes unchanged, not redeployed), adding `gameSessions` (all games, Draw & Guess rounds, date nights), `bucketItems`. Dev Worker redeployed: version `b3050b5d-99eb-48d4-ab69-540d3a0cd490` (`/notify` events `game` and `game_done`; push titles for every game kind). Verified before deploying: 159 rules tests, 119 Worker tests and typecheck; after: the rules compiled on the real service, `/notify` answers 401 without a token or with a forged one and 405 to GET, the Worker's secrets are unchanged. Not verified: any game, bucket list or date night between real accounts on devices, and a real game push. Prod untouched.

## Calls: relay usage limit deployed to dev, 2026-12-17 (PO approved)
Dev Worker `2b788424-69fb-48e5-af3f-c369cd1b0974` (was `6c218a7d`): `/calls/ice-servers` checks the 800 GB / 31 days relay limit before handing out TURN. No TURN or analytics secrets are set yet, so it still answers STUN only. Verified: 104 Worker tests and typecheck before deploying; the endpoint answers 401 without a token. Not verified: the Cloudflare analytics query and real TURN credentials (need the four secrets). Prod untouched.

## Calls: dev Worker redeployed for layer 5, 2026-12-14 (PO approved)
Dev Worker `6c218a7d-7012-4e51-9b7e-c964238d5c37` (was `bd8f52e9`): the `/calls/ring` push now also carries `coupleId` (the app uses it to decline from the lock screen and ignores a ring without it). Only the Worker changed: rules and indexes are as deployed for checkpoint A. Verified: 98 Worker tests and typecheck before deploying; the three call endpoints answer 401 without a token or with a forged one. Not verified: a real ring on a phone (checkpoint B). Prod untouched.

## Calls deploy to dev, 2026-12-14 (PO approved, checkpoint A)
From branch `feature/calls`: `firestore.rules` with the `calls` collection and the new collection-group index `calls (status, createdAt)` released to `couple-dev-j9ul6` (`firebase deploy --only firestore --project dev`, dry run first), and the dev Worker redeployed (`bd8f52e9-1399-4709-aa0d-1a13ed70e9c9`): `/calls/ice-servers`, `/calls/ring`, `/calls/cancel`, and the cron's abandoned-call sweep. No TURN secrets (PO decision: STUN only for now), so `/calls/ice-servers` answers STUN only. Verified: the rules compile on the real service; the three call endpoints answer 401 without a token or with a forged one, GET answers 405. Not verified: any call between real accounts or devices (that is checkpoint A on two phones). Prod untouched.

## Chat deploy to dev, 2026-12-14 (PO approved)
`firestore.rules` with `messages` and `chatState` released to `couple-dev-j9ul6` (no index change), and the dev Worker redeployed (`c4988239-4f53-4171-9a2e-cef6190725c4`): `/media/sign` and `/media/delete` with `messageId`, `/notify` event `message`. Prod untouched. Not yet exercised on devices (see `docs/CHAT_QA_CHECKLIST.md`). Later the same day the dev Worker was redeployed (`c84c2ea2-d038-4e6b-b5fb-2f9f698e8c6b`) for the doodle-push fix: the data key `from` (reserved by FCM, which refused every doodle push) became `fromName`, and refused pushes are now logged. Prod untouched: any prod Worker deploy must include this fix.

## App id change (D3), 2026-12-14
- Dev: new apps registered in `couple-dev-j9ul6` with PO approval: Android `com.twogether.app.dev` (`1:203397299488:android:340b0afbadef56b5346b45`) and iOS `com.twogether.app.dev` (`1:203397299488:ios:2fffe6f9c46c91fe346b45`). `android/app/src/dev/google-services.json`, `ios/config/dev/GoogleService-Info.plist` and `lib/firebase_options_dev.dart` use them. The dev APK is `com.twogether.app.dev` ("Twogether Dev") and installs next to the old "Couple Dev".
- Prod (done 2026-12-21, PO approval): Android `com.twogether.app` (`1:204269028180:android:9fa4e28baa715912557ec1`) and iOS `com.twogether.app` (`1:204269028180:ios:9dc78fc18fbe841c557ec1`) registered in `couple-a988a`. `android/app/src/prod/google-services.json` holds both the old and new clients, `ios/config/prod/GoogleService-Info.plist` added (not used by any build yet), `lib/firebase_options.dart` and the iOS `PRODUCT_BUNDLE_IDENTIFIER` use the new app, prod `applicationId` is `com.twogether.app`. The old `com.couple.couple` apps (`…a3ada0b0…` / `…7b8aad78…`) are still registered and can be removed once nothing uses them. The Kotlin `namespace` stays `com.couple.couple` (the widget class path depends on it); the iOS App Group `group.com.couple.couple` is renamed when the iOS widget is built.

## Status of the dev project (2026-12-11)
Done by Claude, all on `couple-dev-j9ul6` only (production untouched):
- Project created; `dev` alias in `.firebaserc`.
- Android app `com.couple.couple.dev` (`1:203397299488:android:e3c39d59dcebd451346b45`) and iOS app `com.couple.couple.dev` (`1:203397299488:ios:0bfccf31969fc1d5346b45`) registered.
- `lib/firebase_options_dev.dart` generated from the apps' public client config (not with `flutterfire configure`, which would overwrite the prod `android/app/google-services.json` and edit `firebase.json`). A test guards that dev and prod never share a project.
- Dev client configs stored for the future flavors: `android/app/src/dev/google-services.json`, `ios/config/dev/GoogleService-Info.plist` (not used by any build yet).
- `worker/wrangler.toml` `[env.dev.vars]` has the dev project id.

**Done by the PO in the console:** Firestore database (`(default)`, Standard, native, `us-east1`) and Email/Password sign-in (the latter not yet confirmed from the CLI; the first sign-up will show). The steps were:
1. Open https://console.firebase.google.com/project/couple-dev-j9ul6 → **Build → Firestore Database → Create database**: **Standard**, database id `(default)`, location **`us-east1`**, **production mode**. (This also enables the Firestore API.)
2. **Build → Authentication → Get started → Sign-in method → Email/Password → Enable.**
3. Stay on the **Spark** plan.

**2026-12-11, with PO approval: the hardened `firestore.rules` and the 3 indexes were deployed to dev** (`firebase deploy --only firestore --project couple-dev-j9ul6`; the dry run compiled the rules on the real service first). **Production still has the old rules; nothing was deployed there.** Not yet done: a smoke test against real dev Auth/Firestore (needs test accounts, which need PO approval), the dev Worker (needs Cloudinary + Cloudflare + service account), the Android/iOS flavors.

## Android flavors (done 2026-12-11)
`dev` and `prod` product flavors in `android/app/build.gradle.kts`:
- `dev`: application id `com.twogether.app.dev` (changed 2026-12-14 from `com.couple.couple.dev`; the old Firebase apps `…e3c39d59…` / `…0bfccf31…` are still registered and the dev `google-services.json` holds both clients), version suffix `-dev`, app name "Twogether Dev", DEV banner; native Firebase config `android/app/src/dev/google-services.json` (project `couple-dev-j9ul6`).
- `prod`: `com.twogether.app` (from 2026-12-21), "Twogether"; `android/app/src/prod/google-services.json` (`couple-a988a`).
- There is **no** `android/app/google-services.json`: a flavor without its own file fails the build (verified: "File google-services.json is missing"). `flutterfire configure` would recreate the root file (the prod config): do not run it without `--android-out`.
- `pubspec.yaml` has `default-flavor: prod`, so plain `flutter run` / `flutter build apk` are production. Dev:
  ```powershell
  flutter run --flavor dev --dart-define=WORKER_URL=https://couple-worker-dev.<you>.workers.dev
  ```
  ```powershell
  flutter build apk --debug --flavor dev
  ```
- Verified by building both and inspecting them: application id, app name, no ad permissions, and the Firebase project merged into each (`couple-dev-j9ul6` vs `couple-a988a`). Not yet run on a device.
- Guards in the app: the flavor decides the environment (`resolveAppEnv`; a contradicting `--dart-define=APP_ENV` is refused), and at startup `checkFirebaseProject` stops the app if the initialised Firebase project is not the expected one. Unit tested.
- Android Studio: pick the `dev` or `prod` build variant, or add `--flavor dev` to the run configuration's build flags. A run configuration without a flavor now uses `prod` (via `default-flavor`).

## Android release signing (2026-12-21)
Release builds (both flavors) are signed with the PO's **upload key** (Play App Signing re-signs with Google's key). The keystore lives outside the repo on the PO's machine and must be backed up off it; `android/key.properties` (git-ignored) holds `storeFile`, `storePassword`, `keyAlias`, `keyPassword`. A release build without `key.properties` fails on purpose instead of using the debug key; debug builds don't need it. Build for Play with `flutter build appbundle --flavor prod`. After Play App Signing is set up, add the SHA-1/SHA-256 of both the upload key and Google's app-signing key to the prod Firebase Android app (Play Console → App integrity) before Google sign-in or App Check.

## iOS flavors (TODO, needs a Mac with Xcode)
Not done: it means editing the Xcode project and I can't build or test it here. Until it is done, do **not** run iOS builds as dev. Steps:
1. Xcode → Runner target → Info → Configurations: duplicate Debug/Release/Profile into `Debug-dev`, `Release-dev`, `Profile-dev` (and `-prod`, or keep the originals as prod).
2. Product → Scheme: create schemes named exactly **`dev`** and **`prod`** (Flutter matches the scheme name to `--flavor`), using those configurations.
3. Build settings per configuration: `PRODUCT_BUNDLE_IDENTIFIER` = `com.couple.couple.dev` for the dev ones; `PRODUCT_NAME`/display name "Couple Dev".
4. Add a Run Script phase (before "Compile Sources") that copies `ios/config/<flavor>/GoogleService-Info.plist` into the app bundle. The dev file is already in `ios/config/dev/`; add `ios/config/prod/` from the Firebase console. Right now iOS initialises Firebase from the Dart options only.
5. Push needs an APNs key on **both** Firebase projects, the Push Notifications and Background Modes capabilities, and the App Group `group.com.couple.couple` (+ `.dev`) for the widget.
6. Then `flutter run --flavor dev`; the startup project check will refuse a wrong pairing.

## Dev Worker (deployed 2026-12-11, PO approved)
`couple-worker-dev` is live on the PO's Cloudflare account (`wrangler deploy --env dev`). Non-secret settings are in `worker/wrangler.toml` `[env.dev.vars]` (Firebase dev project id, dev service-account `client_email`, Cloudinary cloud name + API key, `MEDIA_TAG=couple-dev`). Secrets `CLOUDINARY_API_SECRET` and `FIREBASE_PRIVATE_KEY` were set by the PO with `wrangler secret put … --env dev` (names verified with `wrangler secret list`; values never seen). The `workers.dev` subdomain is the PO's (`rakibulislam-rahi-rir`, contains their name, changeable in the Cloudflare dashboard). Redeploy and logs:
```powershell
cd worker; npx wrangler deploy --env dev
```
```powershell
npx wrangler tail --env dev
```
Run the app against it: `flutter run --flavor dev --dart-define=WORKER_URL=https://couple-worker-dev.rakibulislam-rahi-rir.workers.dev`.

**End-to-end check (31/31 passed, 2026-12-12, after the reconnect release; the first run after deploying had one request answered by the previous Worker version while Cloudflare was still rolling out, and passed on re-run)**, `firebase/rules-tests/smoke/dev-worker-smoke.mjs <worker url> <manifest>` (dev only; creates 3 throwaway users and one 1x1 test image, cleans up): no/forged token → 401; an outsider cannot sign or notify (403); path-walking ids refused (400); `/media/sign` returns the fixed public id and the `couple-dev` tag, never the secret; **Cloudinary accepted the Worker-signed upload** into cloud `ddb4m0rqx` and recorded the tag; **Firestore accepted a moment holding the real Cloudinary `secure_url`** (`https://res.cloudinary.com/<cloud>/image/upload/v<n>/couples/<cid>/moments/<id>/media.png`, which the media-URL rule matches); `/notify` for moment and tap → 200; non-authors → 403; **FCM v1 + the service account work** (a fake token was rejected by FCM and the Worker pruned its device document); `/media/delete` removed the test image; after unpair, signing is refused. Cleanup verified: 0 Auth users, test documents deleted, no leftover media.

Reconnect is covered live: strangers, malformed and own codes do not reconnect; the same two people do, to the same couple id; the old couple is active again without unpair fields, both profiles point at it, the old moment is back, the code is single-use, uploads work again.

Not verified: the reconnect flow in the app UI, a push delivered to a real phone, the cron jobs (unlock and purge; they run every 15 min but nothing exercised them), CPU limits under load (the cold-start calls succeeded), the Flutter app against this Worker, large video uploads. Test media in the shared cloud carries the tag `couple-dev`.

## Smoke test against the real dev service (2026-12-11, PO approved)
`firebase/rules-tests/smoke/dev-smoke.mjs` runs the app's real write patterns (the same transactions and batches as the repositories) with the Firebase JS SDK against the **real** dev Auth + Firestore, using two throwaway users with random passwords. It refuses to run on any project other than `couple-dev-j9ul6`. Result: **43/43 passed**: sign-up, pairing (code, sealed letter, reuse and self-join refused), profile and device registration (partner cannot read devices), moments (foreign URL refused, reactions, caption), the deployed composite indexes (Home's latest-moment query and Our Day's day query), letters (body hidden until opened, no early open, no rewrite), the daily question (hidden until both answered, empty refused), tap, dates, unpair and immediate loss of access.

What this proves: the rules and indexes behave on the real service exactly as in the emulator, and Email/Password auth works. What it does **not** prove: the Flutter UI, FCM pushes, the Worker, real Cloudinary uploads (the moment used a Cloudinary-*shaped* URL), cron jobs, or the Android build against dev.

Run it (creates real users; cleans up its Auth users itself, and writes the document paths it created to the file you pass):
```powershell
cd firebase/rules-tests; node smoke/dev-smoke.mjs ../../.smoke-manifest.json
```
then delete the documents it lists (rules forbid client deletes of users/couples), exact paths only:
```powershell
firebase firestore:delete users/<uid> --recursive --force --project couple-dev-j9ul6
```
(also `couples/<id>` and `invites/<code>` from the manifest; delete the manifest afterwards). Verify with `firebase auth:export out.json --project couple-dev-j9ul6` (expect 0 users).

**2026-12-20, with PO approval: the confirmed-email check was deployed to dev (rules and Worker); production was not touched.** Only checked live without signing in (the Worker answers 401, the rules refuse a guest). **Both smoke scripts now stop at pairing** (their throwaway `@example.com` users can't confirm an address). They need a way to mark those users as verified, with admin credentials, before they can run again.

## Setup steps for dev

Who: **PO** = needs your account or console; **Claude** = I can do it with the CLI once you approve creating the project.

1. ~~Create the Firebase dev project~~ **done** (see status above). Console steps the CLI couldn't do (also done):
   - Authentication → Sign-in method → **Email/Password** on.
   - Firestore → create database: **Standard**, `(default)`, location **`us-east1`**, **production mode**.
   - Cloud Messaging is on by default. Crashlytics: enable in the console, then it activates after the first crash report.
   - Stay on the **Spark** plan.
   Then add the alias: `firebase use --add` (alias `dev`).
2. ~~Register apps and generate options~~ **done** (see status above).
3. **Android flavors** (Claude, after step 2): `dev` and `prod` product flavors with `applicationIdSuffix ".dev"` for dev, each with its own `google-services.json` (`android/app/src/<flavor>/`). Needed so FCM and Crashlytics report to the right project; Dart-level options alone are not enough. iOS equivalents (schemes + `GoogleService-Info.plist` per config) need a Mac.
4. **Deploy rules and indexes to dev** (Claude; dev only):
   ```powershell
   firebase deploy --only firestore --project dev
   ```
5. **Cloudinary** (PO): the existing cloud is reused. Needed: Cloud name, API Key (both go in `[env.dev.vars]`), and the API Secret (only via `wrangler secret put CLOUDINARY_API_SECRET --env dev`). To clean up dev test media later: Media Library → filter by tag `couple-dev` → delete (or the Admin API's delete-by-tag).
6. **Dev service account** (PO): Firebase console (dev project) → Project settings → Service accounts → Generate new private key. Keep the JSON private.
7. **Cloudflare dev Worker** (PO account, Claude can run the commands): fill the `[env.dev.vars]` in `worker/wrangler.toml` (`FIREBASE_PROJECT_ID`, `FIREBASE_CLIENT_EMAIL`, `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`), then:
   ```powershell
   cd worker; npx wrangler login
   ```
   ```powershell
   npx wrangler secret put FIREBASE_PRIVATE_KEY --env dev
   ```
   ```powershell
   npx wrangler secret put CLOUDINARY_API_SECRET --env dev
   ```
   ```powershell
   npx wrangler deploy --env dev
   ```
   It prints `https://couple-worker-dev.<you>.workers.dev`.
8. **Run the app against dev**:
   ```powershell
   flutter run --dart-define=APP_ENV=dev --dart-define=WORKER_URL=https://couple-worker-dev.<you>.workers.dev
   ```

## Deploy order for any rules/app/Worker change touching push tokens (S8)
Rules → Worker → app.

## End-to-end checklist on dev (turns "implemented" into "verified")
Two phones or an emulator + phone, two accounts.
- [ ] Sign up both; pair with a code (with a sealed first letter) → both land on Home; letter opens. _(Backend part verified by the smoke test; the UI is not.)_
- [ ] `users/{uid}/devices/{token}` exists for each signed-in device; `fcmTokens` absent on the profile.
- [ ] Moment upload (photo + short video): Worker signs, Cloudinary stores, Firestore write passes the **mediaUrl rule** (the pattern has never been tested against a real `secure_url`).
- [ ] "Thinking of you" tap → push + haptic on the other phone. New moment / letter / answer pushes arrive with the right text.
- [ ] Daily question: answer hidden until both answered; reveal works; cross UTC midnight with the app open.
- [ ] Date letter: unlocks within ~15 min of its date (cron) and pushes.
- [ ] Sign out → this device's `devices` doc is gone and pushes stop; sign in again → it returns.
- [ ] Unpair → both return to the pairing screen without an error flash; after the grace period the cron purges couple docs and Cloudinary assets (shorten `purgeAfter` by hand on dev to test).
- [ ] App lock: cold start, background → resume, recents preview.
- [ ] The Worker's ordered `devices` query works (single-field index; confirm no "index required" error in `wrangler tail --env dev`).
- [ ] Worker CPU limit: no "exceeded CPU" errors on a cold start (`wrangler tail --env dev`).
