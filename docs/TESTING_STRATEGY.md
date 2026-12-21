# Testing Strategy

## Current state (2026-12-11)
- Flutter: 56 tests pass (`app/router_push_redirect_test`, `presentation/navigation_after_auth_test`, `presentation/settings_screen_test`, `core/app_env_test` now covers flavor/define resolution and the Firebase project guard, `core/analytics_test`, `core/error_reporting_test`, `presentation/pairing_screen_test`, `dates_test`, `application/today_key_test`, `presentation/app_lock_gate_test`, `presentation/async_value_view_test`, `core/app_env_test`, `core/friendly_error_test`). `flutter analyze` is clean.
- Firestore rules: `firebase/rules-tests/rules.test.js`, 56 tests on the emulator, all passing. Mutation-checked: weakening the media-URL, empty-answer, letter-body and ended-couple rules each makes tests fail. `RULES_PATH=<file>` tests an alternative rules file.
- Worker: `worker/test/`, 131 vitest tests (incl. `reconnect.test.ts`, `account.test.ts`; account deletion mutation-checked: dropping the recent-sign-in check or the partner's-couple guard fails a test), run with `npm test` in `worker/`. They run the Worker's real code against a fake of Firestore REST, FCM, Cloudinary and Google's token/key endpoints (`test/helpers.ts`) with real RSA keys, so ID-token verification and Cloudinary signatures are genuinely exercised. Mutation-checked: removing the tap-ownership, letter-opened, ended-couple, audience, slash-in-id, delete-author, device-cap or dead-device-pruning logic each fails a test.
- Real-service smoke tests: `firebase/rules-tests/smoke/dev-worker-smoke.mjs` (22 checks against the deployed dev Worker, Cloudinary and FCM) `firebase/rules-tests/smoke/dev-private-media-smoke.mjs` (26 checks of private media: stripping, signed delivery, outsiders; creates verified throwaway users with `firebase auth:import --project dev`), and `firebase/rules-tests/smoke/dev-smoke.mjs` (43 checks against the dev project; see `docs/ENVIRONMENTS.md`; manual, not in CI because it creates real users).
- Not covered yet: repositories (e.g. `AuthRepository.signOut` token removal), integration. CI is configured (see below) but has not run on GitHub yet.

Run the rules tests (needs Java 21+; Android Studio's `jbr` works; the first run downloads the emulator):
```
export PATH="/e/Softwares/Android Studio/jbr/bin:$PATH"
cd firebase/rules-tests && npm install   # once
cd ../.. && firebase emulators:exec --only firestore --project rules-test "npm --prefix firebase/rules-tests test"
```

## Test pyramid

| Layer | Tooling | What | Where |
|---|---|---|---|
| Pure Dart unit | `flutter_test` | date/time helpers, model `fromJson` (incl. `TimestampConverter` edge cases), `LetterX.canOpen`, `questionFor`, code generation alphabet | `test/unit/**` |
| Repository | `flutter_test` + `fake_cloud_firestore` _(new dev dependency — needs approval)_ or Firestore emulator; fake `BackendClient` via `http` `MockClient` | queries, write payloads match rules' expected shapes | `test/data/**` |
| Provider | `ProviderContainer` with overrides | auth → profile → couple chain, `accessProvider`, router redirects | `test/application/**` |
| Widget | `flutter_test`, golden tests optional | screens in loading / error / empty / data states; gating (`LockedFeature`) | `test/presentation/**` |
| **Firestore rules** | Node + `@firebase/rules-unit-testing` + Firestore emulator | every business rule in FIRESTORE_SECURITY §2 and every gap fix | `firebase/rules-tests/` |
| Worker | `vitest` + `@cloudflare/vitest-pool-workers`, mocked `fetch` for Google/FCM/Cloudinary | token verification, membership checks, each `/notify` event's authorship check, signing params, cron batching | `worker/test/` |
| Integration (device) | `integration_test` against Firebase emulators + dev Worker | sign up → pair → moment → answer → letter | `integration_test/` |
| Manual QA | checklist per release | push on real devices (Android + iOS), deep links, app lock, widget | `docs/` checklist (to add) |

## Layout on every screen size
`test/layout/` opens every screen, sheet and dialog (games and calls too) on 18 devices: phones from 320 dp wide, landscape, keyboard open, text at 130 % and 200 %, unfolded phones and tablets. It fails on overflow, overlapping or cut-off text and buttons, words broken in half and content under the notch. The screens are in `test/scenes/` (shared with the contrast tests): **add a scene there for every new screen**.
- One screen: `flutter test test/layout --dart-define=ONLY=chat`
- Save pictures to look at: `--dart-define=OUT=<empty folder>`. Do look: a page that shows nothing has no overlaps, so it passes.

## Rules
- Every bug fix gets a regression test at the lowest layer that reproduces it.
- Every rules change ships with rules tests; CI blocks merge on failure.
- Tests never hit production Firebase, Cloudinary or the production Worker.
- Use fixed clocks (`clockProvider` override / injected `DateTime`) for time logic.

## CI (GitHub Actions: `.github/workflows/ci.yml`)
Runs on every PR and on pushes to `main`; three parallel jobs, no secrets or real Firebase project needed:
1. **flutter**: `flutter pub get` → `build_runner build` and fail if any committed generated file changes → `flutter analyze` → `flutter test` (Flutter 3.50.2).
2. **worker**: `npm ci` → `tsc --noEmit` (src and tests) → `npm test` (Node 22).
3. **rules**: `npm ci` in `firebase/rules-tests` → the published prompt packs are valid (`firebase/prompt-packs`: `publish.mjs --check` and `validate.test.mjs`, no install needed) → Firestore emulator (`firebase-tools@15.38.1`, Java 21, emulator jar cached) → rules tests.

Not in CI yet: `dart format` (the repo isn't format-clean; do a dedicated formatting commit first), coverage, integration tests. Status: each command was run locally; the workflow itself has not run on GitHub yet (it needs a push), and action versions (`@v4`/`@v2`) were not checked against the current releases. To make it a merge gate, enable branch protection on `main` with the three jobs as required checks.

## Coverage targets
Domain/data/application ≥ 80 %; rules: 100 % of rule branches listed in FIRESTORE_SECURITY §4; presentation: key screens' states.

## Local commands
```powershell
flutter test
```
```powershell
flutter analyze
```
Worker (Node via fnm):
```powershell
cd worker; npx tsc --noEmit
```
