# Environments (dev / prod)

| | **prod** | **dev** |
|---|---|---|
| Firebase project | `couple-a988a` (alias `prod` in `.firebaserc`) | _to be created_ (alias `dev`) |
| Cloudflare Worker | `couple-worker` (`wrangler deploy --env ""`) | `couple-worker-dev` (`wrangler deploy --env dev`) |
| Cloudinary | production cloud | **separate free cloud** (public ids carry no environment prefix, so never share a cloud) |
| App build | default (`APP_ENV=prod`) | `--dart-define=APP_ENV=dev` (shows a DEV banner) |
| Android package | `com.couple.couple` (final id: decision D3) | `<prod id>.dev` via a Gradle flavor (phase 2) |

**Rules of the road**
- Everything is tried on dev first. Nothing goes to prod without the product owner's explicit OK.
- **Always pass `--project dev` or `--project prod`** to Firebase CLI commands. `.firebaserc` only defines the `prod` alias; the CLI also remembers an "active project" per machine, and on this machine it is currently **prod** (`firebase use` prints `couple-a988a`), so a bare `firebase deploy` would hit production. To remove that footgun run `firebase use --clear` (undo: `firebase use prod`); it only changes local tool config.
- Secrets (`FIREBASE_PRIVATE_KEY`, `CLOUDINARY_API_SECRET`) are set per environment with `wrangler secret put … --env dev`. Never commit a service-account JSON or `.dev.vars`.
- Dev and prod must never share a Firebase project, Cloudinary cloud or Worker.

## What is already in the repo (2026-12-11)
- `worker/wrangler.toml`: `[env.dev]` (name, cron, empty vars). Verified with `wrangler deploy --dry-run` for both environments; nothing deployed.
- `lib/core/config/app_env.dart` + `firebase_env.dart`: `APP_ENV` selects the Firebase options; default is prod.
- `lib/firebase_options_dev.dart`: **placeholder** that throws until step 2 below overwrites it. A dev build shows "Firebase is not configured" until then.
- `.firebaserc`: alias `prod` only (no dev alias until the dev project exists).

## Setup steps for dev

Who: **PO** = needs your account or console; **Claude** = I can do it with the CLI once you approve creating the project.

1. **Create the Firebase dev project** (PO or Claude via CLI). Suggested id `couple-dev-<random suffix>` (ids are global). Console steps CLI can't do:
   - Authentication → Sign-in method → **Email/Password** on.
   - Firestore → create database: **Standard**, `(default)`, location **`us-east1`**, **production mode**.
   - Cloud Messaging is on by default. Crashlytics: enable in the console, then it activates after the first crash report.
   - Stay on the **Spark** plan.
   Then add the alias: `firebase use --add` (alias `dev`).
2. **Register apps and generate options** (Claude):
   ```powershell
   flutterfire configure --project=<dev-project-id> --out=lib/firebase_options_dev.dart --platforms=android,ios --android-package-name=com.couple.couple.dev --ios-bundle-id=<dev bundle id> --yes
   ```
   This overwrites the placeholder and writes a dev `google-services.json` (moved into the Android dev flavor in step 3).
3. **Android flavors** (Claude, after step 2): `dev` and `prod` product flavors with `applicationIdSuffix ".dev"` for dev, each with its own `google-services.json` (`android/app/src/<flavor>/`). Needed so FCM and Crashlytics report to the right project; Dart-level options alone are not enough. iOS equivalents (schemes + `GoogleService-Info.plist` per config) need a Mac.
4. **Deploy rules and indexes to dev** (Claude; dev only):
   ```powershell
   firebase deploy --only firestore --project dev
   ```
5. **Cloudinary dev cloud** (PO): free signup; note Cloud name, API Key, API Secret.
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
- [ ] Sign up both; pair with a code (with a sealed first letter) → both land on Home; letter opens.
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
