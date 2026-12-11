import { Env, googleAccessToken } from "./google";
import { encode, Firestore } from "./firestore";

/** Sends a push to every device of `uid` and prunes tokens FCM reports as dead. */
export async function notifyUser(
  env: Env,
  db: Firestore,
  uid: string,
  notification: { title: string; body: string },
  data: Record<string, string> = {},
): Promise<void> {
  const user = await db.get(`users/${uid}`);
  const tokens = (user?.fcmTokens as string[] | undefined) ?? [];
  if (tokens.length === 0) return;

  const accessToken = await googleAccessToken(env);
  const dead: string[] = [];
  // At most a few devices per person; capped to stay well inside the Worker's subrequest limit.
  for (const token of tokens.slice(0, 5)) {
    const res = await fetch(`https://fcm.googleapis.com/v1/projects/${env.FIREBASE_PROJECT_ID}/messages:send`, {
      method: "POST",
      headers: { Authorization: `Bearer ${accessToken}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        message: {
          token,
          notification,
          data,
          android: { priority: "HIGH" },
          apns: { payload: { aps: { sound: "default" } } },
        },
      }),
    });
    if (res.status === 404 || res.status === 400) {
      const text = await res.text();
      // Only drop tokens FCM says are gone or malformed, not ones that failed for another reason.
      if (text.includes("UNREGISTERED") || /registration token/i.test(text)) dead.push(token);
    }
  }

  if (dead.length > 0) {
    await db.batchWrite([{
      transform: {
        document: db.name(`users/${uid}`),
        fieldTransforms: [{ fieldPath: "fcmTokens", removeAllFromArray: encode(dead) }],
      },
    }]);
  }
}

export async function firstName(db: Firestore, uid: string): Promise<string> {
  const user = await db.get(`users/${uid}`);
  const name = (user?.displayName as string | undefined)?.trim();
  return name ? name.split(" ")[0] : "Your partner";
}
