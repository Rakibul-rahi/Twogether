# couple-worker

The app's only server, on **Cloudflare Workers' free plan**. It replaces the Firebase Cloud Functions, which need the paid Blaze plan.

| What | How |
|---|---|
| Push notifications to the partner | `POST /notify`. The app calls it after each action; the Worker re-reads the document to build the message, then sends it with FCM |
| Photo/video uploads | `POST /media/sign` returns a Cloudinary signature for exactly `couples/{coupleId}/moments/{momentId}/media` |
| Deleting a moment's media | `POST /media/delete` (author only) |
| Profile photos | `POST /media/sign {profilePhotoId}` / `POST /media/delete {profilePhotoId}`, always inside the caller's own `users/{uid}/profile/` folder; no couple needed |
| Chat photos | `POST /media/sign {messageId}` / `POST /media/delete {messageId}`, always inside the caller's own `couples/{coupleId}/chat/{uid}/` folder |
| Viewing media | `POST /media/urls {coupleId?, items}` turns stored locators into signed delivery URLs, only for the caller's active couple and both partners' profile photos (see "Private media") |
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
- Media is private (see below). Signed delivery URLs don't expire on the free plan (expiring token URLs are a paid Cloudinary add-on).

## Private media

Uploads are stored with Cloudinary's `authenticated` delivery type, so a file can only be opened through a URL this Worker signed. Documents keep an unsigned locator; the app asks `POST /media/urls` for viewable URLs, and the Worker checks who is asking first. Images are always delivered resized (never the stored original), and are resized to at most 2560 px with all metadata (GPS position, camera details) removed when they arrive. Only the phone's photo and video formats are accepted.

What a signed URL still allows: whoever holds one can open that one picture at that one size, until the file is deleted (unpair purge, account deletion, unsend). Phase 2 (planned) streams media through the Worker so a copied link is useless.

### Rollout (each step needs the product owner's approval)

1. Deploy the rules (dev first) and this Worker (dev first), then install a matching app build. Older app builds can neither show media nor save new media after this (they store the signed URL Cloudinary returns, which the rules refuse), so update every test phone.
2. Move existing media to private delivery. Dry run first, it only lists:
   ```powershell
   node scripts/migrate-private-media.mjs
   ```
   then the same with `--apply`. It needs `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY` and `CLOUDINARY_API_SECRET` in the environment (never commit them). Dev and prod share one cloud, so this moves both. Documents need no change.
3. Cloudinary console → Settings → Security:
   - **Strict transformations**: on (only signed transformations can be generated).
   - **Restricted media types**: block *Resource list* and *Fetched URL*.
   - Account: 2-step verification on, as few users as possible; separate API keys for dev and prod, rotated if one ever leaks.

Logs: `npx wrangler tail`.
