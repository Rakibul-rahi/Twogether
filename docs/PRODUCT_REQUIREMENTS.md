# Product Requirements: Together

Status: **Draft for product-owner review.** Built from the handover brief (2026-12-11) and the existing app. Items marked _(proposed)_ are my suggestions, not approved scope. Items marked _(decision)_ need your answer.

## 1. Vision
A private mobile space for two people in a long-distance relationship to communicate, share their days, keep memories and do small things together, so distance feels smaller. Android and iOS.

## 2. Principles
- **Two people only.** Every piece of shared content belongs to exactly one couple; nobody else can read it, including after unpairing.
- **Privacy by default.** Server-enforced authorization (Firestore rules / Worker), never UI-only checks. Media not publicly reachable _(decision: see H4 in audit)_.
- **Warm, low-effort interactions.** One tap to say "thinking of you"; nothing feels like work.
- **Time-zone aware.** Every time shown says whose time it is.

## 3. Users & access levels
| Level | Can do |
|---|---|
| Guest | Browse the tabs' explainers, sign up / sign in. (Exists today.) |
| Signed in, unpaired | Edit profile, create or enter an invite code. |
| Paired | Everything below. |

## 4. Navigation (target)
Five tabs: **Home · Moments · Chat · Memories · Together**. Settings/Profile from the Home app bar. _(Built in Milestone 1, 2026-12-14.)_

- "Our Day" → **Moments** (`/moments`; `/our-day` redirects).
- **Chat** is a "coming soon" placeholder until Milestone 2.
- **Memories** (`/memories`) holds the Open When letters (`/memories/letters`, `/letters/<id>` redirects) and **Doodles** (`/memories/doodles`; PO decision 2026-12-14).
- **Together** holds the daily question, quizzes, albums and timeline.

## 5. Feature requirements

### 5.1 Authentication (exists)
- Email + password sign up / sign in / password reset. ✅
- New passwords: at least 10 characters, with letters, not a common password or the email name (checked in the app; existing accounts keep theirs). The matching Firebase password policy is a console setting, not set yet _(needs approval)_. ✅ app side
- Password reset gives the same answer whether or not the email has an account. ✅
- Email verification before pairing: the link is sent at sign-up and can be sent again from the pairing screen; making, reading or using a code needs a confirmed email (rules + Worker). Couples that are already paired are not affected. ✅ built 2026-12-20; rules and Worker deployed to **dev only**, not yet tried on a phone
- Google / Apple sign-in _(decision; Apple required on iOS if Google is added)_.
- **Account deletion** in-app (store requirement): Settings → Delete account. Lists what goes, asks for the password again, then a second yes. Deletes the profile, profile photos, invites, devices and the sign-in account; the shared space closes for both and is deleted within ~15 minutes (PO 2026-12-21: no 30-day wait, since the deleted person can't reconnect); the partner gets a push. This phone's widget, saved settings and Analytics id are cleared. ✅ built 2026-12-21 on `feature/account-deletion`; Worker deployed to **dev only**, not tried on a phone. Still needed for Play: a public web page about deletion (PO decision: in-app steps + a support email).

### 5.2 Onboarding (built, M1)
- Three intro screens (skippable), then name, sleep window and time zone (from the phone), then the notification permission with an explanation, then pairing. Shown once, only to accounts created on this phone (remembered on the phone, no server data). "Not now" on notifications means the app doesn't ask again on its own.

### 5.3 Partner pairing (exists, hardening needed)
- Inviter generates a one-time 6-character code, valid 48 h, optionally with a sealed first letter. ✅
- Joiner enters the code (or opens an invite link) and both are paired atomically. ✅
- If the inviter left a message, it opens by itself as soon as the joiner is connected, then leads to Home. If it couldn't be opened it stays at the top of Home. ✅
- A person can be in at most one active couple. ✅
- Unpair by either partner. Both lose access immediately; the shared space is kept for 30 days and then deleted. ✅ (purge depends on Worker)
- **Reconnect:** if the same two people pair again (a new code, entered by one, made by the other) within those 30 days, their old space comes back with all moments, letters and answers instead of starting empty. Entering the code is the consent of both. After 30 days it is a fresh start. ✅ (needs the Worker; shipped 2026-12-11)
- Couple-only settings (anniversary, Unpair) are hidden while unpaired. ✅
- Invite links work as real App Links / Universal Links _(needs a domain — decision)_.

### 5.4 Home (exists)
Partner's local time and awake/asleep, last active, next-visit countdown, days together, "Thinking of you" tap with haptic + push, latest partner moment, quick "add moment". Future: weather in partner's city _(proposed)_, mood status _(proposed)_.

### 5.5 Moments (exists as "Our Day")
- Photo (≤10 MB, downscaled) and video (≤15 s, ≤40 MB) moments with caption ≤200 chars. ✅
- One shared feed (replaced the my-day / your-day split, 2026-12-20): both partners' moments, newest first, grouped by day, each with the author's local time. Loads 20 at a time. ✅
- One emoji reaction per person per moment. ✅ Remove reaction ❌.
- Missing: video playback, delete own moment, full-screen viewer, save to device _(decision)_.

### 5.6 Chat (new)
Minimum viable chat _(proposed scope — decision)_:
- 1:1 text messages in real time, newest at bottom, paginated history.
- Sent / delivered / read state; typing indicator _(optional)_.
- Photo messages via Cloudinary (same signing path as moments).
- Reply-to and emoji reactions _(v2)_; voice notes _(v2)_.
- Push notification per message (collapsed when the app is open); mute option.
- Only the two partners can read or write; messages immutable except own delete ("unsend") _(decision)_.

### 5.7 Memories (new)
_(proposed — decision)_:
- Timeline of past moments grouped by month, "on this day" resurfacing.
- "Open When" letters (moved here).
- Milestones: anniversary, first meeting, visits — with countdowns and history.
- Favourite / pin a moment into the memory book.

### 5.8 Together (exists, partial)
- Daily question, both answers hidden until both have answered (server-enforced). ✅
- Day boundary should follow the couple, not UTC _(proposed)_.
- Question history.
- Visit planner, shared lists _(future — placeholders exist)_.
- Couple quizzes _(built, awaiting device QA)_: invite the partner to a quiz (bundled or published in Firestore); each answers alone; results revealed side by side with a compatibility score (written answers shown, not scored); invites expire after 3 days ("Send again"); a perfect match (90%+) offers to set your mood to Loved; invite banner + push.

### 5.9 Open When letters (exists)
- Mood letters: openable any time. Date letters: openable once the date passes. ✅
- Body hidden from the recipient until opened (server-enforced). ✅ Author notified on open. ✅
- Body must be immutable after sealing (currently not enforced — audit M3).

### 5.10 Profile, settings & privacy
- Name ✅, sleep window ✅, profile photo ✅ (backend on dev only), time zone display ❌.
- App lock (biometric) ✅ — must cover app-switcher and cold start.
- Notification preferences per type ❌.
- Sign out (must unregister this device's push token) — currently doesn't.
- Data export _(proposed)_.

### 5.11 Notifications
Events: paired, tap, new moment, new message, new letter, letter opened, letter unlocked, partner answered / answers revealed. Tapping a notification opens the relevant screen ✅ (M1: tap, paired, doodle, moment, letter, letter opened, question, quiz; Android doodle/quiz handled natively). In-app notification list _(decision)_.

## 6. Non-functional requirements
- Security: see `FIRESTORE_SECURITY.md`. No secrets in the app.
- Performance: Home interactive < 2 s on a mid-range Android after cold start; images cached.
- Reliability: offline reads via Firestore cache; writes queue offline where Firestore allows.
- Accessibility: dynamic type, screen-reader labels on icon buttons, contrast AA.
- Localization: English first; strings to be extracted to ARB before a second language.
- Observability: Crashlytics fatals + non-fatals; Analytics funnel events (sign-up → paired → first moment / message).
- Cost: free tiers where possible _(decision: is Firebase Blaze acceptable? — see TECHNICAL_DECISIONS TD-1)_.

## 7. Out of scope (for now)
Group/multi-partner spaces, web client, public sharing, subscriptions/payments (listed in old README TODO — revisit later).
