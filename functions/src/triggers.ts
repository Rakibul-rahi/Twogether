import { FieldValue, Timestamp } from "firebase-admin/firestore";
import { onDocumentCreated, onDocumentUpdated } from "firebase-functions/v2/firestore";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { logger } from "firebase-functions/v2";
import { db, storage } from "./admin";
import { displayName, notifyUser, partnerOf } from "./notify";

/** "Thinking of you" tap → push with a data flag the app turns into a haptic buzz. */
export const onTapCreated = onDocumentCreated("couples/{coupleId}/taps/{tapId}", async (event) => {
  const fromUid: string | undefined = event.data?.get("fromUid");
  if (!fromUid) return;
  const partner = await partnerOf(event.params.coupleId, fromUid);
  if (!partner) return;
  await notifyUser(partner, {
    title: "💓",
    body: `${await displayName(fromUid)} is thinking of you`,
  }, { type: "tap" });
});

export const onMomentCreated = onDocumentCreated("couples/{coupleId}/moments/{momentId}", async (event) => {
  const authorId: string | undefined = event.data?.get("authorId");
  if (!authorId) return;
  const partner = await partnerOf(event.params.coupleId, authorId);
  if (!partner) return;
  const caption: string | null = event.data?.get("caption") ?? null;
  await notifyUser(partner, {
    title: `${await displayName(authorId)} shared a moment`,
    body: caption ?? "Tap to see it 📸",
  }, { type: "moment", momentId: event.params.momentId });
});

export const onLetterCreated = onDocumentCreated("couples/{coupleId}/letters/{letterId}", async (event) => {
  const d = event.data?.data();
  if (!d) return;
  await notifyUser(d.recipientId, {
    title: "You have a new letter 💌",
    body: `${await displayName(d.authorId)}: "${d.title}"`,
  }, { type: "letter", letterId: event.params.letterId });
});

/** Tell the author when their letter gets opened. */
export const onLetterUpdated = onDocumentUpdated("couples/{coupleId}/letters/{letterId}", async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  if (!before || !after || before.status === "opened" || after.status !== "opened") return;
  await notifyUser(after.authorId, {
    title: "Your letter was opened 💌",
    body: `${await displayName(after.recipientId)} just opened "${after.title}"`,
  }, { type: "letter_opened", letterId: event.params.letterId });
});

/** Records who answered and reveals both answers once both partners have answered. */
export const onAnswerCreated = onDocumentCreated(
  "couples/{coupleId}/questions/{dateKey}/answers/{uid}",
  async (event) => {
    const { coupleId, dateKey, uid } = event.params;
    const qRef = db.doc(`couples/${coupleId}/questions/${dateKey}`);

    const revealed = await db.runTransaction(async (tx) => {
      const answers = await tx.get(qRef.collection("answers"));
      const isRevealed = answers.size >= 2;
      tx.update(qRef, { answeredBy: FieldValue.arrayUnion(uid), revealed: isRevealed });
      return isRevealed;
    });

    const partner = await partnerOf(coupleId, uid);
    if (!partner) return;
    const name = await displayName(uid);
    await notifyUser(partner, revealed
      ? { title: "Answers revealed ✨", body: `See what ${name} said about today's question` }
      : { title: "Today's question 💭", body: `${name} answered. Your turn!` },
    { type: "question", dateKey });
  },
);

/** Unlocks date-based "Open When" letters whose time has come. */
export const unlockDueLetters = onSchedule("every 15 minutes", async () => {
  const due = await db.collectionGroup("letters")
    .where("status", "==", "sealed")
    .where("unlockType", "==", "date")
    .where("unlockAt", "<=", Timestamp.now())
    .limit(400)
    .get();

  for (const doc of due.docs) {
    await doc.ref.update({ status: "unlocked", unlockedAt: FieldValue.serverTimestamp() });
    await notifyUser(doc.get("recipientId"), {
      title: "A letter just unlocked 💌",
      body: `"${doc.get("title")}" is ready to open`,
    }, { type: "letter", letterId: doc.id });
  }
  if (!due.empty) logger.info(`Unlocked ${due.size} letters`);
});

/** Permanently deletes couples 30 days after unpairing (Firestore + Storage). */
export const purgeEndedCouples = onSchedule("every day 03:00", async () => {
  const ended = await db.collection("couples")
    .where("status", "==", "ended")
    .where("purgeAfter", "<=", Timestamp.now())
    .limit(50)
    .get();

  for (const doc of ended.docs) {
    await storage.bucket().deleteFiles({ prefix: `couples/${doc.id}/` });
    await db.recursiveDelete(doc.ref);
    logger.info(`Purged couple ${doc.id}`);
  }
});
