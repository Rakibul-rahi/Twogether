# Couple

A private space for long-distance couples. **Feel closer, every day.**

Flutter (Android + iOS) · Riverpod · go_router · freezed · Firebase (Auth, Firestore, Storage, Functions, FCM, Crashlytics)

## MVP features

| Tab | What's there |
|---|---|
| **Home** | Partner's local time + awake/asleep, next-visit countdown, days together, "Thinking of you" tap (push + haptic), latest moment |
| **Our Day** | Split view, with my day and your day lined up by each person's local time. Photo/video moments, emoji reactions |
| **Together** | Daily question. Answers stay hidden until both partners answer |
| **Letters** | "Open When" letters: mood-based (open any time) or date-locked (unlocked by a scheduled Function) |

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
      ├─ data/          repositories (Firestore/Storage/Functions)
      ├─ application/   Riverpod providers
      └─ presentation/  screens & widgets
firebase/         firestore.rules, storage.rules, firestore.indexes.json
functions/        Cloud Functions (TypeScript): pairing, reveal, notifications, scheduled jobs
```

## Data model

```
users/{uid}                          displayName, utcOffsetMinutes, sleep window, fcmTokens, coupleId (server-set)
invites/{code}                       server-only
couples/{coupleId}                   members[2], status, nextVisitAt, relationshipStart
  moments/{id}                       authorId, type, mediaUrl, caption, localDateKey, localMinutes, reactions
  letters/{id}                       envelope: title, unlockType, unlockAt, status (sealed → unlocked → opened)
  letterContents/{id}                body, readable by the recipient only once opened
  questions/{yyyy-MM-dd}             text, answeredBy, revealed (server-set)
    answers/{uid}                    partner's answer readable only after reveal
  taps/{id}                          "thinking of you" → push via Function
```

## Setup

1. **Install tools**: Node.js 22, then:
   ```powershell
   npm install -g firebase-tools
   ```
   ```powershell
   dart pub global activate flutterfire_cli
   ```
2. **Create a Firebase project** (console.firebase.google.com) and enable: Authentication → Email/Password, Firestore (Standard edition, `(default)` database, location **`us-east1`**, production mode), Storage (`us-east1`), Cloud Messaging. Functions and scheduled jobs need the **Blaze** plan. Functions are deployed to `us-east1` too; the region is set in `functions/src/admin.ts` and `lib/core/firebase/firebase_providers.dart`, so keep them in sync.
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
   cd functions; npm install; cd ..
   ```
   ```powershell
   firebase deploy --only "firestore,storage,functions"
   ```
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
`Invite.link` uses a placeholder domain (`couple.app`). Point it at your domain and set up Android App Links (`assetlinks.json`) and iOS Universal Links (`apple-app-site-association`). Until then, codes can be typed in by hand.

## TODO / next
- Video playback (`video_player`) and voice notes
- Show the latest photo in the widget (download to a file, pass its path)
- Weather in partner's city
- Per-couple timezone for the daily question (currently UTC day)
- Visit planner, quizzes, subscriptions (one purchase covers both partners)
- Migrate FCM tokens to `register()`/`onRegistered` once the server side supports it
