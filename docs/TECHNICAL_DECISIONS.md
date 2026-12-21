# Technical Decisions (ADR log)

Format: ID · status · context · decision · consequences. "Inherited" = found in the code at handover.

## TD-1 · Firebase Spark plan, no Cloud Functions · Inherited, **needs PO confirmation**
- Context: The approved stack lists Cloud Functions, but the previous developer removed them (commit `fba67cc`) to stay on the free Spark plan; Functions require Blaze.
- Decision (current): No Cloud Functions. Server work runs on the Cloudflare Worker; multi-document invariants are enforced by Firestore rules.
- Consequences: no Firestore/Auth triggers (e.g. cleanup on Auth account deletion must be client-initiated + Worker); more complex rules; pushes are client-initiated (`/notify`) instead of trigger-driven, so a client that skips the call means no push.

## TD-2 · Cloudflare Worker is the single privileged backend · Inherited
Worker owns push sending, Cloudinary secret, scheduled jobs. Authenticates with Firebase ID tokens; uses a Google service account via REST. See CLOUDFLARE_ARCHITECTURE §2 for the boundary with Functions.

## TD-3 · Cloudinary for media, deterministic public_id · Inherited
`couples/{cid}/moments/{mid}/media`, signed direct upload, `overwrite=false`. Enables rules to bind doc ↔ asset and prefix purge. D6 (2026-12-21, branch `feature/private-media`, not deployed): delivery type `authenticated`; documents keep unsigned locators; the Worker signs delivery URLs per request after checking membership (`POST /media/urls`). Signed URLs don't expire on the free plan; streaming media through the Worker is the planned Phase 2.

## TD-4 · Client-side pairing validated by rules · Inherited
Pairing is a client transaction creating the couple, consuming the invite and setting both users' `coupleId`, all cross-checked with `getAfter`. Trade-off: intricate rules that must be tested (audit H6).

## TD-5 · Letter envelope/body split · Inherited
Body in `letterContents/{id}` so rules can hide it until opened.

## TD-6 · Feature-first layout with domain/data/application/presentation · Inherited, kept
Clean-ish architecture without use-case classes; repositories directly used by providers. Keep — no extra layers unless a feature needs them.

## TD-7 · Riverpod 3 hand-written providers (no codegen) · Inherited, kept
Adding `riverpod_generator` is optional and not planned; stay consistent.

## TD-8 · Freezed models are read-side DTOs; writes are maps · Inherited, revisit
Proposed: add `toFirestore()` helpers per model for new features (chat) so write shapes are typed and testable, without rewriting existing code.

## TD-9 · `material_ui` package instead of `flutter/material.dart` · Inherited
Matches the Flutter 3.50 decoupled Material library. Keep using `package:material_ui/material_ui.dart` in new code.

## TD-10 · Guests can browse tabs · Inherited
Tabs show `LockedFeature` explainers; pairing is offered, not forced. Keep unless onboarding (M1) changes it.

## TD-11 · Time model · Inherited
Users publish `utcOffsetMinutes`; moments store author-local day/minute; daily question keyed by **UTC** date. Proposal: per-couple question day boundary (M5).

## TD-12 · Per-device push registration · **Implemented 2026-12-11** (token as document id instead of an installation id: no new dependency)
`users.fcmTokens[]` is replaced by `users/{uid}/devices/{token}` (owner-only) so sign-out removes only this device and partners can't read tokens. The legacy field is deleted by the app on start and still read by the Worker until every install has migrated; remove both fallbacks later. The Worker's ordered query uses a single-field index, which Firestore creates automatically (the emulator doesn't enforce indexes, so confirm on the dev project).

## TD-14 · Reconnecting after an unpair is a Worker operation · Implemented 2026-12-11
Re-opening an ended couple needs writes that client rules deliberately forbid (ended couples are unreadable and immutable for members, decision D8). Rather than weaken the rules, the Worker (admin access, atomic commit with `updateTime` preconditions) re-checks everything and performs it; the code exchange supplies both people's consent. No rules change. Cost: pairing now depends on the Worker being reachable (an outage shows "try again"); and the Worker must be deployed before the app version that calls it (an old Worker answers 400 and pairing would fail).

## TD-13 · Dev and prod environments · **Partly implemented 2026-12-11**
Separate Firebase project, Worker (`--env dev`) and Cloudinary cloud, selected in the app by `--dart-define=APP_ENV` (plus Android flavors for native config). Code and runbook are in place (`docs/ENVIRONMENTS.md`); the dev project and accounts do not exist yet.
