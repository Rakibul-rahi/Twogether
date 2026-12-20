import { deletePrefix } from "./cloudinary";
import { Doc, encode, Firestore, where } from "./firestore";
import { Env, googleAccessToken, HttpError } from "./google";
import { notifyUser } from "./push";

/** How recently the person must have typed their password before their account can be deleted. */
export const FRESH_LOGIN_SECONDS = 5 * 60;

/**
 * POST /account/delete: deletes everything that belongs to the caller, then their sign-in account.
 *
 *  1. Every couple they are in ends now and is due for the cron's purge at once (moments, chat, letters and
 *     their media go within ~15 minutes). An active couple ends exactly like an unpair and the partner gets a
 *     push; reconnecting is impossible because this account is gone.
 *  2. Their invites (with any sealed first letter), devices, profile photos and `users/{uid}` are deleted.
 *  3. The Firebase Auth account is deleted last, so a failure part-way leaves an account that can try again.
 *
 * Every step can be repeated safely. The caller must have typed their password in the last few minutes
 * (`auth_time`), so a phone left unlocked can't be used to do this.
 */
export async function deleteAccount(env: Env, db: Firestore, uid: string, authTime: number): Promise<{ ok: true }> {
  const now = Math.floor(Date.now() / 1000);
  if (!authTime || now - authTime > FRESH_LOGIN_SECONDS) throw new HttpError(401, "Recent sign-in required");

  const user = await db.get(`users/${uid}`);
  const name = firstNameOf(user);

  // 1. Couples.
  const couples = await db.query("", {
    from: [{ collectionId: "couples" }],
    where: where("members", "ARRAY_CONTAINS", uid),
    limit: 20,
  });
  for (const couple of couples) {
    const members = (couple.members as string[] | undefined) ?? [];
    if (!members.includes(uid)) continue;
    if (couple.status === "active") await endActiveCouple(env, db, couple, uid, name);
    else await purgeNow(db, couple);
  }

  // 2. Invites the person made (used ones also go with their couple's purge; unused ones only go here).
  const invites = await db.query("", {
    from: [{ collectionId: "invites" }],
    where: where("inviterUid", "EQUAL", uid),
    limit: 50,
  });
  const devices = await db.query(`users/${uid}`, {
    from: [{ collectionId: "devices" }],
    select: { fields: [{ fieldPath: "__name__" }] },
    limit: 100,
  });
  await db.batchWrite([
    ...invites.flatMap((i) => [{ delete: db.name(`invites/${i._id}/sealed/letter`) }, { delete: i._name }]),
    ...devices.map((d) => ({ delete: d._name })),
  ]);
  await deletePrefix(env, `users/${uid}/`);
  if (user) await db.batchWrite([{ delete: user._name }]);

  // 3. The sign-in account.
  await deleteAuthUser(env, uid);
  return { ok: true };
}

/** Ends an active couple the way an unpair does, due for purging now, and tells the partner. */
async function endActiveCouple(env: Env, db: Firestore, couple: Doc, uid: string, name: string): Promise<void> {
  const partnerUid = ((couple.members as string[]) ?? []).find((m) => m !== uid);
  const partner = partnerUid ? await db.get(`users/${partnerUid}`) : null;
  const writes: unknown[] = [
    {
      update: {
        name: couple._name,
        fields: { status: encode("ended"), endedBy: encode(uid), purgeAfter: encode(new Date()) },
      },
      updateMask: { fieldPaths: ["status", "endedBy", "purgeAfter"] },
      updateTransforms: [{ fieldPath: "endedAt", setToServerValue: "REQUEST_TIME" }],
    },
  ];
  // The partner is unpaired too, unless they already point at another couple.
  if (partner && partner.coupleId === couple._id) {
    writes.push({ update: { name: partner._name, fields: {} }, updateMask: { fieldPaths: ["coupleId"] } });
  }
  await db.commit(writes);

  if (partnerUid) {
    await notifyUser(env, db, partnerUid, {
      title: "Your shared space was closed",
      body: `${name} deleted their account.`,
    }, { type: "account_closed" });
  }
}

/** An ended couple still inside its 30-day grace: due for purging now. */
async function purgeNow(db: Firestore, couple: Doc): Promise<void> {
  const purgeAfter = couple.purgeAfter;
  if (purgeAfter instanceof Date && purgeAfter.getTime() <= Date.now()) return;
  await db.batchWrite([{
    update: { name: couple._name, fields: { purgeAfter: encode(new Date()) } },
    updateMask: { fieldPaths: ["purgeAfter"] },
  }]);
}

/** Deletes the Firebase Auth account (Identity Toolkit admin API). Already gone counts as done. */
async function deleteAuthUser(env: Env, uid: string): Promise<void> {
  const token = await googleAccessToken(env);
  const res = await fetch(`https://identitytoolkit.googleapis.com/v1/projects/${env.FIREBASE_PROJECT_ID}/accounts:delete`, {
    method: "POST",
    headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
    body: JSON.stringify({ localId: uid }),
  });
  if (res.ok) return;
  const text = await res.text();
  if (text.includes("USER_NOT_FOUND")) return;
  throw new Error(`Auth delete: ${res.status} ${text.slice(0, 300)}`);
}

function firstNameOf(user: Doc | null): string {
  const name = (user?.displayName as string | undefined)?.trim();
  return name ? name.split(" ")[0] : "Your partner";
}
