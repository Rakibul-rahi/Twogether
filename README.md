# Couple

A private space for long-distance couples. **Feel closer, every day.**

Flutter (Android + iOS) · Riverpod · go_router · freezed · Firebase free Spark plan (Auth, Firestore, FCM, Crashlytics) · Cloudflare Worker (free) · Cloudinary (free)

## MVP features

| Tab | What's there |
|---|---|
| **Home** | Partner's local time + awake/asleep, next-visit countdown, days together, "Thinking of you" tap (push + haptic), latest moment |
| **Our Day** | Split view, with my day and your day lined up by each person's local time. Photo/video moments, emoji reactions |
| **Together** | Daily question. Answers stay hidden until both partners answer |
| **Letters** | "Open When" letters: mood-based (open any time) or date-locked (open once the date passes; the Worker's job sends the "unlocked" push) |

Also: email auth, invite-code pairing with an optional sealed first letter, unpairing (30-day grace period, then purge), app lock (biometrics), and an Android home-screen widget.

## Project layout

```
lib/
  app/            app.dart, router.dart (auth/pairing redirects), app_shell.dart (bottom nav), theme.dart
  core/           firebase providers, Firestore paths, timestamp converter, push setup, utils
  features/
    auth/ profile/ couple/ pairing/
    home/ moments/ together/ letters/ settings/ home_widget/
      ├─ domain/        freezed models
      ├─ data/          repositories (Firestore, Worker, Cloudinary)
      ├─ application/   Riverpod providers
      └─ presentation/  screens & widgets
firebase/         firestore.rules (they enforce pairing, answer reveal, letter unlocking), firestore.indexes.json
worker/           Cloudflare Worker (TypeScript): push notifications, Cloudinary signing, scheduled jobs
```

## Data model

```
users/{uid}                          displayName, utcOffsetMinutes, sleep window, fcmTokens, coupleId, live inviteCode
invites/{code}                       one-time code: get by code only, never listed
  sealed/letter                      optional message for the partner who uses the code
couples/{coupleId}                   members[2], status, nextVisitAt, relationshipStart
  moments/{id}                       authorId, type, mediaUrl (Cloudinary), caption, localDateKey, localMinutes, reactions
  letters/{id}                       envelope: title, unlockType, unlockAt, status (sealed → unlocked → opened)
  letterContents/{id}                body, readable by the recipient only once opened
  questions/{yyyy-MM-dd}             text, answeredBy, revealed (set by the second answer)
    answers/{uid}                    partner's answer readable only once you've answered too
  taps/{id}                          "thinking of you" → push via the Worker
```

## Setup

1. **Install tools**: Node.js 22, then:
   ```powershell
   npm install -g firebase-tools
   ```
   ```powershell
   dart pub global activate flutterfire_cli
   ```
2. **Create a Firebase project** (console.firebase.google.com) and enable: Authentication → Email/Password, Firestore (Standard edition, `(default)` database, location **`us-east1`**, production mode), Cloud Messaging. Everything runs on the free **Spark** plan: there are no Cloud Functions and no Firebase Storage.
3. **Connect the app** (this overwrites the placeholder `lib/firebase_options.dart` and adds `google-services.json` / `GoogleService-Info.plist`):
   ```powershell
   firebase login
   ```
   ```powershell
   flutterfire configure
   ```
4. **Deploy backend**:
   ```powershell
   firebase use --add
   ```
   ```powershell
   firebase deploy --only firestore
   ```
   Then set up and deploy the Worker (push notifications, photo uploads, scheduled jobs): see [worker/README.md](worker/README.md).
5. **Run**:
   ```powershell
   flutter run
   ```

Until step 3 is done, the app opens on a "Firebase is not configured" screen.

After changing a freezed model, regenerate code:
```powershell
dart run build_runner build
```

### iOS extras (needs a Mac + Xcode)
- Enable **Push Notifications** and **Background Modes → Remote notifications** capabilities, and upload an APNs key to Firebase.
- Home-screen widget: add a **Widget Extension** target named `CoupleWidget`, plus an App Group `group.com.couple.couple` on both the app and the extension (see the `home_widget` package docs). The Dart side already writes `partner_name`, `visit_countdown` and `latest_caption`.

### Invite links
The app no longer offers a "Copy invite link" button (decision D7); `inviteLink()` still uses a placeholder domain (`couple.app`). Point it at your domain and set up Android App Links (`assetlinks.json`) and iOS Universal Links (`apple-app-site-association`). Until then, codes can be typed in by hand.

## TODO / next
- Video playback (`video_player`) and voice notes
- Show the latest photo in the widget (download to a file, pass its path)
- Weather in partner's city
- Per-couple timezone for the daily question (currently UTC day)
- Visit planner, quizzes, subscriptions (one purchase covers both partners)
- Migrate FCM tokens to `register()`/`onRegistered` once the server side supports it
