# Chat: manual QA checklist (two phones, dev build)

_Device run 2026-12-14 (two Android phones, dev build): A to I pass, including B (photos) with the new preview step; only the doodle notification in F is open (fixed, awaiting retest)._

Chat is built and tested in code (see the test counts in the Milestone 2 notes of `DEVELOPMENT_ROADMAP.md`), but **nothing in it has run on a real phone**. This list is what to run, riskiest first.

## Before you start (needs PO approval, dev only)
- [x] Dev **Firestore rules** deployed 2026-12-14 with PO approval (`firebase deploy --only firestore:rules --project dev`, dry run first, project `couple-dev-j9ul6` only). No new index was needed.
- [x] Dev **Worker** deployed 2026-12-14 with PO approval (`wrangler deploy --env dev`, version `c4988239-4f53-4171-9a2e-cef6190725c4`). Only checked so far: the new routes answer 401 without a token. Redeployed 2026-12-14 with PO approval for the doodle-push fix (`fromName`, refused pushes logged): version `c84c2ea2-d038-4e6b-b5fb-2f9f698e8c6b`.
- [x] A dev APK built from branch `feature/chat` installed on **both** phones (`flutter build apk --release --flavor dev --dart-define=WORKER_URL=https://couple-worker-dev.rakibulislam-rahi-rir.workers.dev`), both signed in and paired. Call them **A** and **B**.
- [x] Notifications allowed for "Twogether Dev" on both phones (Android settings).

## The riskiest paths (do these first)
1. **Push, tray and tap** (section F): never tested on a device. Tray replacement, cold-start tap and background tap all rely on real FCM behavior.
2. **Sending while offline** (section A): the "Sending…" state depends on Firestore's pending-write metadata, which only a real device proves.
3. **Unread after unsend** (section D): the phantom-badge case.
4. **Photo upload and retry** (section B): the same file name is reused on retry.
5. **Read marking** (section C): only while the Chat tab is on screen and the app is in front.

## A. Text messages
- [x] A sends "hello": B sees it appear live, left side, with a time. A sees it right side in the mood colour with a clock then a tick.
- [x] B replies: A sees it live. Day heading ("Today") appears once above the first message.
- [x] Empty box, or only spaces/new lines: the Send button does nothing and the text stays in the box.
- [x] Multi-line message (press Enter): bubble keeps the line breaks; the box grows to about 5 lines, then scrolls.
- [x] 2000 letters sends. Past about 1800 a counter "n / 2000" appears; 2001 turns red and cannot be sent and the text stays.
- [x] Emoji count double: 1000 hearts send, 1001 do not (counter shows 2002 / 2000).
- [x] Bengali text: 2000 letters send fine.
- [x] **Offline:** A turns on airplane mode and sends two messages: both show "Sending…" with a clock, in order. Turn it off: both become sent, B receives them in order, once each.
- [x] A force-closes the app while offline with a message "Sending…", reopens online: the message still goes out (Firestore keeps it).
- [x] Long-press B's message on A: only **Copy** is offered. Copy works (paste elsewhere).

## B. Photos
- [x] A taps the photo button, "Choose from gallery", picks one: a full-screen preview opens with **Cancel** (and an X) and **Send**; nothing is sent yet. Send: the picture shows at once with a spinner, then as sent. B sees it. Tapping it opens full screen; pinch to zoom; tap or swipe down closes.
- [x] "Take a photo" works and asks for the camera permission in context. Denying it shows a friendly message (no technical text).
- [x] Back out of the system picker without choosing (back gesture or its X): nothing is sent, no error. In the preview, Cancel, the X or the back gesture: nothing is sent.
- [x] Very large photo: it is downscaled and sends. (Over 10 MB after scaling is refused with a kind message.)
- [x] **Upload failure:** turn on airplane mode right after picking a photo: it shows "Not sent" with Retry and Delete. Turn the network back on, Retry: it sends once (no duplicate on B). Delete removes it.
- [x] Unsend a sent photo: it disappears on both phones. (Optional: in the Cloudinary media library, filter by tag `couple-dev`, the file under `couples/<id>/chat/<uid>/` is gone.)

## C. Seen and reading
- [x] B has the Chat tab open: A's new message is marked read within a couple of seconds, and A sees **Seen** under its newest read message (only one "Seen" in the whole chat).
- [x] A sends another: "Seen" disappears from the old message until B reads again, then moves to the newest.
- [x] B on **another tab**: A's message is **not** marked read (no Seen). B taps the Chat tab: it becomes Seen.
- [x] B with the app in the **background** (home button): A's message is **not** marked read until B returns to the Chat tab.

## D. Unsend and the unread badge
- [x] A unsends her own message (long-press, Unsend, confirm): gone on both phones at once. "Keep it" keeps it.
- [x] A cannot unsend B's message (no Unsend option). A message still "Sending…" or "Not sent" has no Unsend (use Delete).
- [x] **Phantom badge:** B stays on the Home tab. A sends 3 messages: B's Chat tab shows **3**. A unsends one: **2**. A unsends the others: the badge disappears. It never shows a number for messages that no longer exist.
- [x] A unsends a message that B already read: B's badge does not change.

## E. Badge and banner (app open)
- [x] B on Home: A sends: a banner slides in from the top with A's first name and the text (or "Sent you a photo"), stays about 5 seconds, tapping it opens Chat. The badge shows the count.
- [x] A sends two quickly: one banner "A sent 2 messages" with the latest text.
- [x] B already on the Chat tab: **no** banner and no badge.
- [x] B muted chat: **no** banner, **no** push, but the badge still counts.
- [x] Opening the app fresh with unread messages waiting: no banner for old messages (badge only).
- [x] (Optional, slow) 31+ unread messages: badge reads **30+**.

## F. Push notifications (riskiest)
- [x] B swipes the app away (fully closed). A sends "miss you": B gets one notification titled with A's name and the text. Lock-screen shows the text (first ~80 characters; a longer text ends with "…").
- [x] **Tray replacement:** with B's app closed, A sends 4 messages in a row: B's tray ends up with **one** chat notification (the latest), not four.
- [x] A photo shows "Sent you a photo".
- [x] **Tap, app closed:** tap the notification: the app opens on the **Chat** tab (after the splash).
- [x] **Tap, app in background:** same, lands on Chat.
- [x] **App in front on another tab:** no system notification; the in-app banner shows instead.
- [x] B mutes (bell in the chat): A sends: no notification. Unmute: notifications return.
- [x] A muted, B sends: A gets nothing. B's own mute does not stop A's messages to B.
- [ ] **FAILED 2026-12-14, fixed, retest:** the doodle notification (Milestone 1). Cause: the Worker put the sender's name in the data key `from`, which FCM reserves, so FCM refused every doodle push (the Worker didn't log it). Now `fromName`, and refused pushes are logged. Dev Worker redeployed (`c84c2ea2…`); needs the new APK on both phones. Then: send a doodle with B's app closed (also try B on the emulator, which is stock Android): one notification arrives; tapping it opens Memories > Doodles. On the Realme, if it still doesn't arrive with the app swiped away, the phone is dropping data messages (battery settings).

## G. Older messages
- [x] With more than 30 messages, scroll up: older messages load a page at a time with a small spinner, and the very first message is reachable.
- [x] Offline while scrolling up: a line "Couldn't load older messages. Try again" appears once; it does not keep retrying by itself; tapping it works once back online.
- [x] A unsends an older message (not in the newest 30) while B has the chat closed; B opens the chat and scrolls up: it is gone.

## H. Look and feel
- [x] Dark mode and light mode, and at least three moods (set the partner's mood): my bubbles stay readable (text on the coloured bubble), their bubbles on the card colour.
- [x] Large font size in system settings: nothing is cut off; the composer still works.
- [x] Keyboard open: the list stays at the newest message and the composer sits above the keyboard.
- [x] Rotating the phone, if allowed: no crash.
- [x] TalkBack: each bubble reads as "Name, time: text", with "Sending", "Not sent" or "Seen" where it applies; Send is announced as a button.
- [x] Empty chat reads "Say hello" with A's/B's name. Loading shows a spinner. Turn off the network before first opening the chat on a fresh install: it shows an error with "Try again", never raw error text.

## I. Access
- [x] An account that is not paired sees "Chat with your partner" (locked), not a conversation.
- [x] After unpairing, the chat is gone for both (the rules end access at once). Pairing again (within 30 days) brings the old conversation back.

## Known gaps (not covered by this list or not built)
- iOS has never been built or run (needs a Mac): iOS notification grouping, the image picker permissions and the collapse id are unverified.
- Read receipts only update while the chat is open in front; there is no "hide read receipts" setting yet (Milestone 6).
- Photos are private (D6, `feature/private-media`): stored as `authenticated` assets and shown through URLs the Worker signs.
- No typing indicator, "delivered" state, voice, replies/reactions, links, search (out of v1 by decision).
- A client that calls the push endpoint repeatedly for one fresh message within 2 minutes would cause repeated pushes (the tray still shows one). There is no server-side throttle.
- The real `ChatRepository` (the Firestore calls) has no unit test: the project has no Firestore fake. The queries are covered by the rules tests; the rest only by the checks above.
