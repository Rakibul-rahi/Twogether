import { randomInt } from "node:crypto";
import { FieldValue, Timestamp } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { db } from "./admin";
import { notifyUser, displayName } from "./notify";

// No 0/O/1/I to avoid confusion when reading a code aloud.
const ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const CODE_LENGTH = 6;
const INVITE_TTL_MS = 48 * 60 * 60 * 1000;
const PURGE_AFTER_MS = 30 * 24 * 60 * 60 * 1000;

function newCode(): string {
  let code = "";
  for (let i = 0; i < CODE_LENGTH; i++) code += ALPHABET[randomInt(ALPHABET.length)];
  return code;
}

function requireAuth(uid: string | undefined): string {
  if (!uid) throw new HttpsError("unauthenticated", "Sign in first.");
  return uid;
}

interface FirstLetter { title?: string; body?: string }

/** Creates a single-use, expiring invite code. Optionally carries a sealed first letter. */
export const createInvite = onCall<{ firstLetter?: FirstLetter }>(async (req) => {
  const uid = requireAuth(req.auth?.uid);
  const user = await db.doc(`users/${uid}`).get();
  if (user.get("coupleId")) throw new HttpsError("failed-precondition", "You're already paired.");

  const letter = req.data?.firstLetter;
  const firstLetter = letter?.body?.trim()
    ? { title: String(letter.title ?? "Open when you join").slice(0, 120), body: String(letter.body).slice(0, 20000) }
    : null;

  const expiresAt = Timestamp.fromMillis(Date.now() + INVITE_TTL_MS);

  for (let attempt = 0; attempt < 5; attempt++) {
    const code = newCode();
    const ref = db.doc(`invites/${code}`);
    try {
      await ref.create({ inviterUid: uid, createdAt: FieldValue.serverTimestamp(), expiresAt, firstLetter });
      return { code, expiresAt: expiresAt.toMillis() };
    } catch {
      // Code collision — try another.
    }
  }
  throw new HttpsError("internal", "Could not create an invite. Try again.");
});

/** Validates the code and creates the couple space atomically. */
export const acceptInvite = onCall<{ code?: string }>(async (req) => {
  const uid = requireAuth(req.auth?.uid);
  const code = String(req.data?.code ?? "").trim().toUpperCase();
  if (code.length !== CODE_LENGTH) throw new HttpsError("invalid-argument", "Invalid code.");

  const coupleRef = db.collection("couples").doc();

  const inviterUid = await db.runTransaction(async (tx) => {
    const inviteRef = db.doc(`invites/${code}`);
    const invite = await tx.get(inviteRef);
    if (!invite.exists) throw new HttpsError("not-found", "That code doesn't exist.");
    if (invite.get("usedBy")) throw new HttpsError("failed-precondition", "That code was already used.");
    if ((invite.get("expiresAt") as Timestamp).toMillis() < Date.now()) {
      throw new HttpsError("deadline-exceeded", "That code has expired. Ask for a new one.");
    }

    const inviter: string = invite.get("inviterUid");
    if (inviter === uid) throw new HttpsError("failed-precondition", "You can't pair with yourself 🙂");

    const inviterRef = db.doc(`users/${inviter}`);
    const joinerRef = db.doc(`users/${uid}`);
    const [inviterDoc, joinerDoc] = await Promise.all([tx.get(inviterRef), tx.get(joinerRef)]);
    if (inviterDoc.get("coupleId") || joinerDoc.get("coupleId")) {
      throw new HttpsError("failed-precondition", "One of you is already paired.");
    }

    tx.create(coupleRef, {
      members: [inviter, uid],
      status: "active",
      createdAt: FieldValue.serverTimestamp(),
    });
    tx.set(inviterRef, { coupleId: coupleRef.id }, { merge: true });
    tx.set(joinerRef, { coupleId: coupleRef.id }, { merge: true });
    tx.update(inviteRef, { usedBy: uid, usedAt: FieldValue.serverTimestamp(), coupleId: coupleRef.id });

    const firstLetter = invite.get("firstLetter") as FirstLetter | null;
    if (firstLetter?.body) {
      const letterRef = coupleRef.collection("letters").doc();
      tx.create(letterRef, {
        authorId: inviter,
        recipientId: uid,
        title: firstLetter.title ?? "Open when you join",
        unlockType: "mood",
        unlockAt: null,
        status: "sealed",
        createdAt: FieldValue.serverTimestamp(),
      });
      tx.create(coupleRef.collection("letterContents").doc(letterRef.id), {
        authorId: inviter,
        body: firstLetter.body,
      });
    }
    return inviter;
  });

  await notifyUser(inviterUid, {
    title: "You're connected 💞",
    body: `${await displayName(uid)} joined your space.`,
  }, { type: "paired" });

  return { coupleId: coupleRef.id };
});

/** Ends the couple. Data is kept for 30 days (in case of mistakes), then purged. */
export const unpair = onCall(async (req) => {
  const uid = requireAuth(req.auth?.uid);
  await db.runTransaction(async (tx) => {
    const userRef = db.doc(`users/${uid}`);
    const user = await tx.get(userRef);
    const coupleId: string | undefined = user.get("coupleId");
    if (!coupleId) throw new HttpsError("failed-precondition", "You're not paired.");

    const coupleRef = db.doc(`couples/${coupleId}`);
    const couple = await tx.get(coupleRef);
    const members: string[] = couple.get("members") ?? [];
    if (!members.includes(uid)) throw new HttpsError("permission-denied", "Not your couple.");

    tx.update(coupleRef, {
      status: "ended",
      endedBy: uid,
      endedAt: FieldValue.serverTimestamp(),
      purgeAfter: Timestamp.fromMillis(Date.now() + PURGE_AFTER_MS),
    });
    for (const m of members) tx.set(db.doc(`users/${m}`), { coupleId: FieldValue.delete() }, { merge: true });
  });
  return { ok: true };
});
