# couple-worker

The app's only server, on **Cloudflare Workers' free plan**. It replaces the Firebase Cloud Functions, which need the paid Blaze plan.

| What | How |
|---|---|
| Push notifications to the partner | `POST /notify`. The app calls it after each action; the Worker re-reads the document to build the message, then sends it with FCM |
| Photo/video uploads | `POST /media/sign` returns a Cloudinary signature for exactly `couples/{coupleId}/moments/{momentId}/media` |
| Deleting a moment's media | `POST /media/delete` (author only) |
| Profile photos | `POST /media/sign {profilePhotoId}` / `POST /media/delete {profilePhotoId}`, always inside the caller's own `users/{uid}/profile/` folder; no couple needed |
| Chat photos | `POST /media/sign {messageId}` / `POST /media/delete {messageId}`, always inside the caller's own `couples/{coupleId}/chat/{uid}/` folder |
| Chat message push | `POST /notify {event: "message", id}`: text preview built from the stored message, replaces itself in the tray, skipped when the partner muted chat |
| Date letters unlocking | Cron every 15 min: marks due letters `unlocked` and notifies the recipient |
| Purge 30 days after unpairing | Same cron: deletes the couple's Firestore documents and Cloudinary folder |
| Calls | `POST /calls/ice-servers` (TURN credentials), `POST /calls/ring`, `POST /calls/cancel`; the cron closes calls left ringing. A relay comes from Metered (`METERED_APP_NAME`, `METERED_API_KEY`, optional `METERED_REGION`; free Open Relay, no card), or from the `TURN_STATIC_URL` / `_USERNAME` / `_PASSWORD` secrets (a fixed login, e.g. free ExpressTURN) or from Cloudflare, which needs the `TURN_KEY_ID`, `TURN_KEY_API_TOKEN`, `CF_ACCOUNT_ID` and `CF_ANALYTICS_API_TOKEN` secrets (STUN only without them) and stops above 800 GB in 31 days |

Every request carries the user's Firebase ID token, and the Worker checks that the caller belongs to the couple.

## One-time setup

All three accounts are free and need no credit card.

1. **Firebase service account** (lets the Worker read Firestore and send pushes):
   Firebase console → Project settings → Service accounts → *Generate new private key*. Keep the JSON file private. Don't commit it.
2. **Cloudinary**: sign up at cloudinary.com. From the dashboard you need the *Cloud name*, *API Key* and *API Secret*.
3. **Cloudflare**: sign up at dash.cloudflare.com, then from this folder:
   ```powershell
   npm install
   ```
   ```powershell
   npx wrangler login
   ```
4. Fill in `wrangler.toml` → `[vars]`: `FIREBASE_CLIENT_EMAIL` (`client_email` from the JSON), `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`.
5. Add the two secrets. Each command asks you to paste the value:
   ```powershell
   npx wrangler secret put FIREBASE_PRIVATE_KEY
   ```
   (paste `private_key` from the JSON, the whole `-----BEGIN PRIVATE KEY-----...` string)
   ```powershell
   npx wrangler secret put CLOUDINARY_API_SECRET
   ```
6. Deploy:
   ```powershell
   npx wrangler deploy
   ```
   It prints the Worker's address, e.g. `https://couple-worker.<you>.workers.dev`. Put it in `workerUrl` in `lib/core/backend/backend_client.dart` (or build with `--dart-define=WORKER_URL=...`).

## Free plan limits (as of late 2026)

- Cloudflare Workers: about 100,000 requests a day, 5 cron triggers per account (this uses 1), 50 outgoing requests per call. The jobs work in small batches to stay inside that.
- Cloudinary: 25 credits a month, very roughly 10 GB of storage plus delivery combined. The app caps videos at 15 s / 40 MB.
- Photos are served from public Cloudinary links with unguessable ids: anyone who has a link can open it.

Logs: `npx wrangler tail`.
