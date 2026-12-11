# Testing Strategy

## Current state (2026-12-11)
- Flutter: 8 tests pass (`dates_test`, `application/today_key_test`, `presentation/app_lock_gate_test`). `flutter analyze` is clean.
- Firestore rules: `firebase/rules-tests/rules.test.js`, 56 tests on the emulator, all passing. Mutation-checked: weakening the media-URL, empty-answer, letter-body and ended-couple rules each makes tests fail. `RULES_PATH=<file>` tests an alternative rules file.
- Not covered yet: repositories (e.g. `AuthRepository.signOut` token removal), integration, Worker. No CI.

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

## Rules
- Every bug fix gets a regression test at the lowest layer that reproduces it.
- Every rules change ships with rules tests; CI blocks merge on failure.
- Tests never hit production Firebase, Cloudinary or the production Worker.
- Use fixed clocks (`clockProvider` override / injected `DateTime`) for time logic.

## CI (proposed GitHub Actions)
1. `flutter pub get` → `dart run build_runner build --delete-conflicting-outputs` (check no diff) → `dart format --output=none --set-exit-if-changed lib test` → `flutter analyze` → `flutter test --coverage`.
2. `worker`: `npm ci` → `npx tsc --noEmit` → `npx vitest run`.
3. `firebase/rules-tests`: `npm ci` → `firebase emulators:exec --only firestore "npm test"`.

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
