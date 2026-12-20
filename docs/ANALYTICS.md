# Analytics

Firebase Analytics, privacy first. Code: `lib/core/analytics/analytics.dart`. Tests: `test/core/analytics_test.dart`.

## Principles
- **Only typed events.** `AppAnalytics` has one method per event. There is no generic "log anything" call, so nothing free-form can be sent. String parameters are clamped to a fixed set (anything else becomes `other`); flags are `0`/`1`.
- **Never sent:** names, emails, captions, answers, letters, invite codes, couple/user ids, photos, device-identifying extras. No user id is set (`setUserId` is not used) and no user properties are set.
- **Off in debug builds**, so development never pollutes the data.
- **Opt-out in Settings:** "Share anonymous usage data" (default **on**; see Decisions). Stored in `SharedPreferences` (`analytics_enabled`).
- **Off until enabled:** the Android manifest and iOS `Info.plist` set collection to *disabled*; `applyStoredAnalyticsPreference()` turns it on at launch only if the saved choice allows it and the build is not debug. If that call ever fails, nothing is collected.
- **No advertising id:** the `AD_ID`, `ACCESS_ADSERVICES_AD_ID` and `ACCESS_ADSERVICES_ATTRIBUTION` permissions are removed from the Android manifest, and ad-id collection and ad-personalization signals are disabled on both platforms. Verified on 2026-12-11 by building a debug APK and inspecting the merged manifest (no ad permissions; collection disabled). The iOS keys are in `Info.plist` and parse correctly but have **not** been built or run (needs a Mac).

## Event catalogue
| Event | Parameters | Fired when |
|---|---|---|
| `sign_up` | `method=email` | account created |
| `login` | `method=email` | signed in |
| `account_deleted` | – | the account was deleted (logged just before this phone's Analytics data is reset) |
| `screen_view` | `firebase_screen` ∈ `home`,`moments`,`chat`,`memories`,`together`; `firebase_screen_class=Flutter` | a tab is selected (not on the first launch screen, not for pushed screens) |
| `pair_code_created` | `has_message` 0/1 | an invite code was created |
| `pairing_completed` | `had_message` 0/1 | the joiner paired (logged on the joiner's device only) |
| `unpaired` | – | unpair succeeded |
| `moment_shared` | `type` ∈ `photo`,`video`; `has_caption` 0/1 | moment saved |
| `tap_sent` | – | "Thinking of you" sent |
| `profile_photo_set` | – | I added or changed my profile photo (never the photo) |
| `mood_set` | – | A mood was set (which mood is never sent) |
| `album_created` | – | A shared album was created (names are never sent) |
| `album_photo_added` | – | A photo was added to an album |
| `milestone_added` | – | A timeline milestone was added |
| `doodle_sent` | – | A doodle was sent |
| `widget_photo_pinned` | – | A photo was pinned to the home-screen widget |
| `answer_submitted` | – | daily answer saved |
| `quiz_invited` | – | A couple quiz was sent to the partner (quiz id and title are never sent) |
| `quiz_answered` | – | I finished and sent my answers to a couple quiz |
| `quiz_reminded` | – | I sent my partner a reminder about a quiz |
| `bucket_item_added` | `category` (`places`, `food`, `experiences`, `dreams`, else `other`) | I added something to the shared bucket list (its words and photos are never sent) |
| `bucket_item_done` | – | I ticked something off the bucket list |
| `date_started` | `theme` (`cozy_v1`, `world_v1`, `throwback_v1`, `dreams_v1`, else `other`) | I started a Virtual Date Night |
| `date_completed` | `theme` | I finished the last step of a date night |
| `wrapped_viewed` | – | I opened Weekly Wrapped (none of its numbers are sent) |
| `game_started` | `kind` (`wyr`, `likely`, `sentence`, `trivia`, `draw`, `date`, else `other`) | I started a Together Mode game (the prompts are never sent) |
| `game_completed` | `kind` | I answered the last round of a game (my partner may not have finished); for Draw & Guess, the game finished |
| `game_abandoned` | `kind` | I ended a game early |
| `message_sent` | `kind` ∈ `text`,`photo` | a chat message was confirmed by the server (never its content) |
| `message_unsent` | – | I unsent one of my chat messages |
| `chat_muted` | `muted` 0/1 | I muted (1) or unmuted (0) chat notifications |
| `letter_sent` | `unlock_type` ∈ `mood`,`date` | letter sealed and sent |
| `letter_opened` | – | recipient opened a letter |

Events fire only after the action succeeded.

## Funnels to build in the Firebase console
1. Activation: `sign_up` → `pairing_completed` (or `pair_code_created` as the inviter) → `moment_shared` / `answer_submitted` / `letter_sent`.
2. Retention: users with any engagement event on day 1, 7, 30.
3. Feature use: counts of `tap_sent`, `moment_shared` by `type`, `letter_sent` by `unlock_type`.
Note: Analytics only knows an inviter paired if they later fire an event; `pairing_completed` is logged by the joiner.

## Decisions for the product owner
1. **Default on or off?** Currently on, with an easy opt-out. For users in the EU/UK, many lawyers advise opt-in consent for analytics. A private couples app may prefer opt-in. Changing the default is one line (`?? true` in `AnalyticsEnabled.build` and `applyStoredAnalyticsPreference`) plus a first-run prompt.
2. **Crashlytics** has its own collection switch and is not tied to this toggle (it only reports crashes and sanitized non-fatals, see SYSTEM_ARCHITECTURE). Decide whether the same toggle should cover it.
3. The privacy policy and store data-safety / App Privacy forms must disclose Analytics and Crashlytics collection (app interactions, diagnostics, device info).

## Adding an event
Add a typed method to `AppAnalytics`, keep parameters to labels/flags from a fixed set, call it after success, add it to the table above and to `analytics_test.dart` (the allowlist test fails on any new key).
