import { FieldValue } from "firebase-admin/firestore";
import { db, messaging } from "./admin";

/** Sends a push to every device of `uid` and prunes tokens FCM reports as dead. */
export async function notifyUser(
  uid: string,
  notification: { title: string; body: string },
  data: Record<string, string> = {},
): Promise<void> {
  const snap = await db.doc(`users/${uid}`).get();
  const tokens: string[] = snap.get("fcmTokens") ?? [];
  if (tokens.length === 0) return;

  const res = await messaging.sendEachForMulticast({
    tokens,
    notification,
    data,
    android: { priority: "high" },
    apns: { payload: { aps: { sound: "default" } } },
  });

  const dead = res.responses
    .map((r, i) => (r.success ? null : { code: r.error?.code, token: tokens[i] }))
    .filter((x): x is { code: string | undefined; token: string } =>
      x !== null &&
      (x.code === "messaging/registration-token-not-registered" ||
        x.code === "messaging/invalid-registration-token"))
    .map((x) => x.token);

  if (dead.length > 0) {
    await snap.ref.update({ fcmTokens: FieldValue.arrayRemove(...dead) });
  }
}

export async function displayName(uid: string): Promise<string> {
  const name: string | undefined = (await db.doc(`users/${uid}`).get()).get("displayName");
  return name?.trim().split(" ")[0] || "Your partner";
}

export async function partnerOf(coupleId: string, uid: string): Promise<string | null> {
  const members: string[] = (await db.doc(`couples/${coupleId}`).get()).get("members") ?? [];
  return members.find((m) => m !== uid) ?? null;
}
