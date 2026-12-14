import { Env, googleAccessToken } from "./google";
import { encode, Firestore } from "./firestore";

export interface PushOptions {
  /** Android gets a data-only message (title/body travel in `data`) so the app can act even when closed. */
  dataOnlyOnAndroid?: boolean;
  /** Notifications with the same key replace each other (in the tray, and while the phone is offline). */
  collapse?: string;
  /** Drop the push if it can't be delivered within this time (a ring that arrives late is worse than none). */
  ttlSeconds?: number;
}

/** Sends a push to the user's most recently used devices and prunes tokens FCM reports as dead. */
export async function notifyUser(
  env: Env,
  db: Firestore,
  uid: string,
  notification: { title: string; body: string },
  data: Record<string, string> = {},
  opts: PushOptions = {},
): Promise<void> {
  const { dataOnlyOnAndroid = false, collapse, ttlSeconds } = opts;
  // Devices live in users/{uid}/devices/{token}, private to the user. The legacy `fcmTokens`
  // array on the user document is still read until every install has migrated.
  const [devices, user] = await Promise.all([
    db.query(`users/${uid}`, {
      from: [{ collectionId: "devices" }],
      orderBy: [{ field: { fieldPath: "updatedAt" }, direction: "DESCENDING" }],
      limit: 5,
    }),
    db.get(`users/${uid}`),
  ]);

  const deviceDocs = new Map<string, string>(); // token -> document name
  for (const d of devices) deviceDocs.set(d._id, d._name);
  const legacy = new Set<string>(((user?.fcmTokens as string[] | undefined) ?? []).filter((t) => !deviceDocs.has(t)));
  // At most a few devices per person; capped to stay well inside the Worker's subrequest limit.
  const tokens = [...deviceDocs.keys(), ...legacy].slice(0, 5);
  if (tokens.length === 0) return;

  const accessToken = await googleAccessToken(env);
  const dead: string[] = [];
  for (const token of tokens) {
    const res = await fetch(`https://fcm.googleapis.com/v1/projects/${env.FIREBASE_PROJECT_ID}/messages:send`, {
      method: "POST",
      headers: { Authorization: `Bearer ${accessToken}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        message: withTtl(dataOnlyOnAndroid
          ? {
              token,
              data: { ...data, title: notification.title, body: notification.body },
              android: { priority: "HIGH" },
              // iOS can't run code for us here, so it still gets a normal alert.
              apns: { payload: { aps: { alert: notification, sound: "default" } } },
            }
          : {
              token,
              notification,
              data,
              android: collapse
                ? { priority: "HIGH", collapse_key: collapse, notification: { tag: collapse } }
                : { priority: "HIGH" },
              apns: collapse
                ? { headers: { "apns-collapse-id": collapse }, payload: { aps: { sound: "default" } } }
                : { payload: { aps: { sound: "default" } } },
            }, ttlSeconds),
      }),
    });
    if (!res.ok) {
      const text = await res.text();
      // Only drop tokens FCM says are gone or malformed, not ones that failed for another reason.
      const gone = (res.status === 404 || res.status === 400) && (text.includes("UNREGISTERED") || /registration token/i.test(text));
      if (gone) dead.push(token);
      // Anything else is a push that never arrives: say so in the Worker log (no token, no message text).
      else console.error(`FCM refused a "${data.type ?? "?"}" push: ${res.status} ${text.slice(0, 300)}`);
    }
  }

  const writes: unknown[] = [];
  const deadLegacy = dead.filter((t) => !deviceDocs.has(t));
  for (const token of dead) {
    const name = deviceDocs.get(token);
    if (name) writes.push({ delete: name });
  }
  if (deadLegacy.length > 0) {
    writes.push({
      transform: {
        document: db.name(`users/${uid}`),
        fieldTransforms: [{ fieldPath: "fcmTokens", removeAllFromArray: encode(deadLegacy) }],
      },
    });
  }
  await db.batchWrite(writes);
}

type FcmMessage = { android: Record<string, unknown>; apns: { headers?: Record<string, string> } & Record<string, unknown> } & Record<string, unknown>;

/** Adds an expiry: FCM's `ttl` for Android, `apns-expiration` (a Unix time) for iOS. */
function withTtl(message: FcmMessage, ttlSeconds?: number): FcmMessage {
  if (ttlSeconds === undefined) return message;
  return {
    ...message,
    android: { ...message.android, ttl: `${ttlSeconds}s` },
    apns: { ...message.apns, headers: { ...message.apns.headers, "apns-expiration": String(Math.floor(Date.now() / 1000) + ttlSeconds) } },
  };
}

export async function firstName(db: Firestore, uid: string): Promise<string> {
  const user = await db.get(`users/${uid}`);
  const name = (user?.displayName as string | undefined)?.trim();
  return name ? name.split(" ")[0] : "Your partner";
}
