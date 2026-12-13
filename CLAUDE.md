# CLAUDE.md — Together (repo `Twogether`, Flutter package `couple`)

Private app for long-distance couples. Android + iOS. Product owner: Rakibul Islam. Claude Code acts as technical owner/implementer.

Read first: `docs/PROJECT_AUDIT.md`, `docs/SYSTEM_ARCHITECTURE.md`, `docs/FIRESTORE_SECURITY.md`, `docs/DEVELOPMENT_ROADMAP.md`.

## Approved stack (do not add/replace technologies without asking)
Flutter/Dart · Riverpod 3 (hand-written providers) · go_router · Freezed + json_serializable · Firebase Auth, Firestore, Security Rules, Crashlytics, Analytics, FCM, Cloud Functions (currently **not used** — Spark plan, see TD-1) · Cloudflare Workers (TypeScript) · Cloudinary.
New pub/npm packages: ask first unless trivially within the stack (e.g. a dev-only test helper still needs a mention).

## Must ask the product owner before
- Changing the stack, auth architecture, or removing working functionality.
- Changing `firebase/firestore.rules` behaviour or deploying rules/indexes.
- Deploying the Worker or any Firebase Functions; touching production Firebase/Cloudinary/Cloudflare resources.
- Destructive data operations.
- Pushing major changes to `main` (use a branch + PR).

Never commit or print secrets (service-account JSON, `FIREBASE_PRIVATE_KEY`, `CLOUDINARY_API_SECRET`, `worker/.dev.vars`). Never put them in the Flutter app.
Never claim a feature is complete without running analysis + tests and saying what was not verified (e.g. no device run, no push test).

## Layout & conventions
- Feature-first: `lib/features/<feature>/{domain,data,application,presentation}`; shared code in `lib/core`, app wiring in `lib/app`.
- Import Material via `package:material_ui/material_ui.dart` (not `flutter/material.dart`).
- Firestore paths only via `lib/core/firebase/firestore_paths.dart`. Read docs with `dataWithId()`; timestamps via `@TimestampConverter()`.
- Repositories take SDK instances / `BackendClient` through constructors; expose them with `Provider`. Streams → `StreamProvider`; UI state → `Notifier`.
- Models: Freezed `abstract class X with _$X`. After changing a model run codegen (below). Generated `*.g.dart` / `*.freezed.dart` are committed.
- Authorization lives in Firestore rules / Worker. UI gating (`accessProvider`, `ensurePaired`, `LockedFeature`) is UX only.
- Analytics: only the typed methods of `AppAnalytics` (`lib/core/analytics`), after the action succeeded; never pass user content, ids or free text. New events go in `docs/ANALYTICS.md` and `analytics_test.dart`.
- Worker calls go through `BackendClient` (`lib/core/backend/backend_client.dart`) with the Firebase ID token. Push text is built server-side from stored docs.
- Every screen handles loading / error / empty. Never show raw exception text: use `friendlyError(e, action: '…')` for messages, `guarded(context, task, action: '…')` around writes (logs via `logHandledError`, which reports unexpected errors to Crashlytics in release; shows a snackbar; returns false), and `AsyncValueView(onRetry: …)` for streams. Throw `FriendlyException` only for messages written for people; `BackendException` carries a status code for the mapper.
- Keep it simple: no new abstraction layers unless a feature needs them.

## Commands (Windows; PowerShell or Git Bash)
```
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
```
Do **not** run `dart format` over the whole tree: the repo isn't format-clean and it rewrites ~38 files. Format only files you changed (`dart format <file>`), or do a dedicated formatting commit.
CI (`.github/workflows/ci.yml`) runs codegen-freshness, analyze, tests, Worker typecheck and the rules tests on every PR: run the same locally before pushing, and regenerate + commit generated files after model changes.
Rules tests: see `docs/TESTING_STRATEGY.md` (the emulator needs Java; use Android Studio's `jbr`).
Worker (Node 22 via fnm; in Git Bash run `eval "$(fnm env --shell bash)"` first):
```
cd worker && npm install && ./node_modules/.bin/tsc --noEmit
```
Always pass `--project dev|prod` to Firebase CLI commands (`.firebaserc` has no default; never run `firebase use <alias>`). Never run `flutterfire configure` without `--android-out`/`--ios-out` pointing away from the prod files. Environments: `docs/ENVIRONMENTS.md`. Android: `flutter run --flavor dev` for dev; plain `flutter run` is prod (`default-flavor`). Each flavor has its own `android/app/src/<flavor>/google-services.json`; never add one at `android/app/`.
Worker URL is injected with `--dart-define=WORKER_URL=https://...` (default is a placeholder).
Firebase emulators: `firebase emulators:start` (auth 9099, firestore 8080).

## Feature workflow
1. Read requirements (`docs/PRODUCT_REQUIREMENTS.md`) 2. Inspect related code 3. Plan 4. Identify dependencies/approvals 5. Implement 6. Codegen 7. `flutter analyze` (format only your own files) 8. Tests (unit/widget; rules tests for rules changes; Worker tests for Worker changes) 9. Review the diff 10. Update docs (schema, security, architecture, roadmap status).

## Known high-priority issues (see audit for full list)
Worker not deployed; `firestore.rules` is fixed and hardened but **not deployed** (deploy needs PO approval, dev project first); open rules items: S9 App Check, tap rate limit, pinning the Cloudinary cloud name; no account deletion. Work is on branch `milestone-0/stabilise` (unpushed).
