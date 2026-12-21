import { deleteAccount } from "./account";
import { callCancelled, iceServers, ringCall, sweepAbandonedCalls } from "./calls";
import { deletePrefix, destroy, parseMediaUrl, ResourceType, signedDeliveryUrl, signUpload } from "./cloudinary";
import { and, Doc, encode, Firestore, where } from "./firestore";
import { Env, HttpError, verifyIdToken } from "./google";
import { firstName, notifyUser } from "./push";

/**
 * The couple app's only server, on Cloudflare's free plan. The app calls it with the user's
 * Firebase ID token; it checks the caller belongs to the couple before doing anything.
 *
 *   POST /notify        { coupleId, event, id? }      push to the partner after an action (incl. quiz, quiz_remind, quiz_answered, game, game_done, message)
 *   POST /media/sign    { coupleId, momentId, type }  signature for a direct Cloudinary upload
 *   POST /media/delete  { coupleId, momentId }        delete a moment's media (author only)
 *   POST /media/sign    { coupleId, doodleId }          sign an upload into the caller's own doodle folder (image)
 *   POST /media/delete  { coupleId, doodle: true }      delete the media of the caller's current doodle
 *   POST /media/sign    { coupleId, messageId }          sign an upload into the caller's own chat folder (image)
 *   POST /media/delete  { coupleId, messageId }          delete the caller's chat photo for that message id
 *   POST /media/sign    { coupleId, albumId, photoId }   same, for an album photo (always an image)
 *   POST /media/delete  { coupleId, albumId, photoId }   delete an album photo's media (either partner)
 *   POST /media/sign    { profilePhotoId }               sign an upload into the caller's own profile folder (image; no couple needed)
 *   POST /media/delete  { profilePhotoId }               delete one of the caller's own profile photos
 *   POST /media/urls    { coupleId?, items: [{ url, width?, square?, face? }] }  signed delivery URLs for stored media
 *   POST /couple/reconnect { code }                   re-open the space of two people who unpaired < 30 days ago
 *   POST /account/delete {}                          delete the caller's account and data (password typed < 5 min ago)
 *   POST /calls/ice-servers { coupleId }              STUN + short-lived TURN credentials for one call
 *   POST /calls/ring    { coupleId, callId }           ring the partner for a call the caller just created
 *   POST /calls/cancel  { coupleId, callId }           stop the ringing + "missed call" after the caller cancelled / gave up
 *   cron every 15 min                                 unlock due letters, purge ended couples, close abandoned calls
 */
export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    try {
      if (request.method !== "POST") throw new HttpError(405, "POST only");
      const { uid, emailVerified, authTime } = await verifyIdToken(request, env);
      const body = (await request.json().catch(() => ({}))) as Record<string, unknown>;
      const db = new Firestore(env);
      const route = new URL(request.url).pathname;

      // About the person, not a couple: works paired or not.
      if (route === "/account/delete") return Response.json(await deleteAccount(env, db, uid, authTime));
      // Not about a couple the caller already belongs to, so it comes before the membership check.
      // It pairs people with admin rights, so it needs the same confirmed email as pairing in the Firestore rules.
      if (route === "/couple/reconnect" && !emailVerified) throw new HttpError(403, "Email not verified");
      if (route === "/couple/reconnect") return Response.json(await handleReconnect(db, uid, body.code));
      // Viewing media works unpaired too (your own profile photo), so it checks the couple itself.
      if (route === "/media/urls") return Response.json(await handleMediaUrls(env, db, uid, body));
      // A profile photo belongs to the person, not the couple: it can be set before pairing and survives an unpair.
      if (body.profilePhotoId !== undefined && (route === "/media/sign" || route === "/media/delete")) {
        return Response.json(await handleProfilePhoto(env, uid, route, body.profilePhotoId));
      }

      const coupleId = str(body.coupleId, "coupleId");
      const couple = await requireMember(db, coupleId, uid);

      let result: unknown = { ok: true };
      if (route === "/notify") await handleNotify(env, db, couple, uid, str(body.event, "event"), body.id);
      else if (route === "/media/sign") result = await handleSign(env, couple, uid, body);
      else if (route === "/media/delete") await handleDelete(env, db, coupleId, uid, body);
      else if (route === "/calls/ice-servers") result = await iceServers(env, couple);
      else if (route === "/calls/ring") result = await ringCall(env, db, couple, uid, body.callId);
      else if (route === "/calls/cancel") await callCancelled(env, db, couple, uid, body.callId);
      else throw new HttpError(404, "Not found");

      return Response.json(result);
    } catch (e) {
      if (e instanceof HttpError) return Response.json({ error: e.message }, { status: e.status });
      console.error(e);
      return Response.json({ error: "Internal error" }, { status: 500 });
    }
  },

  async scheduled(_event: ScheduledController, env: Env, ctx: ExecutionContext): Promise<void> {
    const db = new Firestore(env);
    ctx.waitUntil(Promise.all([unlockDueLetters(env, db), purgeEndedCouples(env, db), sweepAbandonedCalls(env, db)]).then(() => undefined));
  },
};

function str(v: unknown, name: string): string {
  if (typeof v !== "string" || !v || v.includes("/")) throw new HttpError(400, `Bad ${name}`);
  return v;
}

async function requireMember(db: Firestore, coupleId: string, uid: string): Promise<Doc> {
  const couple = await db.get(`couples/${coupleId}`);
  const members = (couple?.members as string[] | undefined) ?? [];
  if (!couple || !members.includes(uid)) throw new HttpError(403, "Not your couple");
  return couple;
}

const INVITE_CODE = /^[A-HJ-NP-Z2-9]{6}$/;

/**
 * Called when someone enters an invite code, before the app creates a brand-new couple. If the two people
 * (the code's owner and the caller) already had a couple that was unpaired and is still inside its 30-day
 * grace period, that couple is re-opened, so their moments, letters and answers come back. Entering the
 * code is the consent: it takes both of them. Anything that doesn't fit answers `reconnected: false` and
 * the app carries on with the normal pairing (which also produces the usual error messages).
 *
 * Everything is checked from the stored documents, and the writes are one atomic commit that fails if any
 * of the four documents changed since they were read.
 */
async function handleReconnect(db: Firestore, uid: string, rawCode: unknown): Promise<{ reconnected: boolean; coupleId?: string }> {
  const no = { reconnected: false };
  if (typeof rawCode !== "string" || !INVITE_CODE.test(rawCode)) return no;
  const code = rawCode;

  const invite = await db.get(`invites/${code}`);
  const inviterUid = invite?.inviterUid;
  const expiresAt = invite?.expiresAt;
  if (!invite || typeof inviterUid !== "string" || inviterUid === uid) return no;
  if (invite.usedBy || !(expiresAt instanceof Date) || expiresAt.getTime() <= Date.now()) return no;

  const [me, them] = await Promise.all([db.get(`users/${uid}`), db.get(`users/${inviterUid}`)]);
  if (!me || !them || me.coupleId || them.coupleId) return no; // both must be unpaired right now

  const mine = await db.query("", {
    from: [{ collectionId: "couples" }],
    where: where("members", "ARRAY_CONTAINS", uid),
    limit: 20,
  });
  const now = Date.now();
  const candidates = mine
    .filter((c) => {
      const members = c.members as string[] | undefined;
      const purgeAfter = c.purgeAfter;
      return (
        c.status === "ended" &&
        Array.isArray(members) && members.length === 2 && members.includes(uid) && members.includes(inviterUid) &&
        purgeAfter instanceof Date && purgeAfter.getTime() > now
      );
    })
    .sort((a, b) => time(b.endedAt) - time(a.endedAt));
  const couple = candidates[0];
  if (!couple) return no;

  const exists = (d: Doc) => ({ updateTime: d._updateTime }); // fails the whole commit if it changed since we read it
  const paired = { coupleId: encode(couple._id) };
  const clearInvite = ["coupleId", "inviteCode", "inviteExpiresAt", "inviteHasLetter"];
  await db.commit([
    // The couple is active again; the unpair bookkeeping fields are dropped (omitted from `fields`, listed in the mask).
    { update: { name: couple._name, fields: { status: encode("active") } }, updateMask: { fieldPaths: ["status", "endedBy", "endedAt", "purgeAfter"] }, currentDocument: exists(couple) },
    { update: { name: me._name, fields: paired }, updateMask: { fieldPaths: clearInvite }, currentDocument: exists(me) },
    { update: { name: them._name, fields: paired }, updateMask: { fieldPaths: clearInvite }, currentDocument: exists(them) },
    {
      update: { name: invite._name, fields: { usedBy: encode(uid), coupleId: encode(couple._id) } },
      updateMask: { fieldPaths: ["usedBy", "coupleId"] },
      updateTransforms: [{ fieldPath: "usedAt", setToServerValue: "REQUEST_TIME" }],
      currentDocument: exists(invite),
    },
  ]);
  return { reconnected: true, coupleId: couple._id };
}

function time(v: unknown): number {
  return v instanceof Date ? v.getTime() : 0;
}

/** First ~80 characters of a message for the lock screen: line breaks become spaces, emoji are never split. */
function chatPreview(text: string): string {
  const chars = Array.from(text.replace(/\s+/g, " ").trim());
  return chars.length > 80 ? chars.slice(0, 80).join("").trimEnd() + "…" : chars.join("");
}

function partnerOf(couple: Doc, uid: string): string {
  return ((couple.members as string[]) ?? []).find((m) => m !== uid) ?? "";
}

/** Builds the partner's notification from the stored document, so the app can't push arbitrary text. */
async function handleNotify(env: Env, db: Firestore, couple: Doc, uid: string, event: string, rawId: unknown) {
  const coupleId = couple._id;
  const partner = partnerOf(couple, uid);
  if (!partner) return;
  const name = await firstName(db, uid);
  const id = event === "paired" ? "" : str(rawId, "id");

  switch (event) {
    case "paired":
      if (couple.status !== "active") return;
      return notifyUser(env, db, partner, { title: "You're connected 💞", body: `${name} joined your space.` }, { type: "paired" });

    case "tap": {
      const tap = await db.get(`couples/${coupleId}/taps/${id}`);
      if (tap?.fromUid !== uid) throw new HttpError(403, "Not your tap");
      return notifyUser(env, db, partner, { title: "💓", body: `${name} is thinking of you` }, { type: "tap" });
    }

    case "doodle": {
      const doodle = await db.get(`couples/${coupleId}/doodles/${uid}`);
      if (!doodle || doodle.authorId !== uid) throw new HttpError(403, "Not your doodle");
      return notifyUser(env, db, partner, {
        title: `${name} sent you a doodle`,
        body: (doodle.caption as string | null) ?? "It's on your home screen",
      }, {
        type: "doodle",
        // Signed and already widget-sized: the phone downloads it natively, without asking the Worker.
        imageUrl: await widgetImageUrl(env, doodle.mediaUrl),
        caption: (doodle.caption as string | null) ?? "",
        fromName: name, // not "from": FCM reserves it and refuses the whole message
      }, { dataOnlyOnAndroid: true });
    }

    case "quiz": {
      const session = await db.get(`couples/${coupleId}/quizSessions/${id}`);
      if (!session || session.invitedBy !== uid || session.revealed === true) throw new HttpError(403, "Not your quiz invite");
      return notifyUser(env, db, partner, {
        title: `${name} sent you a quiz`,
        body: String(session.quizTitle ?? "A quiz for the two of you"),
      }, { type: "quiz", sessionId: id });
    }

    case "quiz_remind": {
      const session = await db.get(`couples/${coupleId}/quizSessions/${id}`);
      // The rules allow one reminder a day and stamp `remindedAt`; only push right after it was stamped.
      const stamped = session?.remindedAt instanceof Date ? session.remindedAt.getTime() : 0;
      if (!session || session.invitedBy !== uid || session.revealed === true || Date.now() - stamped > 2 * 60_000) {
        throw new HttpError(403, "No reminder to send");
      }
      return notifyUser(env, db, partner, {
        title: `${name} is waiting for your answers`,
        body: String(session.quizTitle ?? "A quiz for the two of you"),
      }, { type: "quiz", sessionId: id });
    }

    case "quiz_answered": {
      const session = await db.get(`couples/${coupleId}/quizSessions/${id}`);
      const answeredBy = (session?.answeredBy as string[] | undefined) ?? [];
      if (!session || !answeredBy.includes(uid)) throw new HttpError(403, "You haven't answered");
      return notifyUser(env, db, partner, session.revealed === true
        ? { title: "Your quiz results are ready", body: `See how alike you and ${name} are` }
        : { title: `${name} answered a quiz`, body: `${String(session.quizTitle ?? "A quiz")}: your turn` },
      { type: "quiz", sessionId: id });
    }

    case "game": {
      const game = await db.get(`couples/${coupleId}/gameSessions/${id}`);
      if (!game || game.invitedBy !== uid || game.status !== "open") throw new HttpError(403, "Not your game invite");
      // The app announces a game right after creating it: refuse to replay an old one.
      const startedAt = game.createdAt instanceof Date ? game.createdAt.getTime() : 0;
      if (Date.now() - startedAt > 2 * 60_000) throw new HttpError(403, "Too late to announce this game");
      return notifyUser(env, db, partner, {
        title: `${name} wants to play`,
        body: gameTitle(game.kind),
      }, { type: "game", sessionId: id });
    }

    case "game_done": {
      const game = await db.get(`couples/${coupleId}/gameSessions/${id}`);
      const progress = (game?.progress as Record<string, number> | undefined) ?? {};
      const rounds = Number(game?.roundCount ?? 0);
      if (!game || rounds < 1 || (progress[uid] ?? 0) < rounds) throw new HttpError(403, "You haven't finished");
      const both = (progress[partner] ?? 0) >= rounds;
      return notifyUser(env, db, partner, both
        ? { title: "Your game results are ready", body: `See how you and ${name} did` }
        : { title: `${name} finished a game`, body: `${gameTitle(game.kind)}: your turn` },
      { type: "game", sessionId: id });
    }

    case "message": {
      const message = await db.get(`couples/${coupleId}/messages/${id}`);
      if (!message || message.authorId !== uid) throw new HttpError(403, "Not your message");
      // The app announces a message right after sending it: refuse to replay an old one.
      const sentAt = message.createdAt instanceof Date ? message.createdAt.getTime() : 0;
      if (Date.now() - sentAt > 2 * 60_000) throw new HttpError(403, "Too late to announce this message");
      // Muted chat: no push (the unread badge in the app still counts it).
      const state = await db.get(`couples/${coupleId}/chatState/${partner}`);
      if (state?.muted === true) return;
      const body = message.kind === "photo" ? "Sent you a photo" : chatPreview(String(message.text ?? ""));
      // One tag for the whole chat, so a burst of messages replaces itself in the tray instead of piling up.
      return notifyUser(env, db, partner, { title: name, body }, { type: "message", messageId: id }, { collapse: "chat" });
    }

    case "moment": {
      const moment = await db.get(`couples/${coupleId}/moments/${id}`);
      if (moment?.authorId !== uid) throw new HttpError(403, "Not your moment");
      const caption = (moment.caption as string | null) ?? "";
      const notification = { title: `${name} shared a moment`, body: caption || "Tap to see it 📸" };
      // A photo also goes onto the partner's home-screen widget, even while their app is closed: like a doodle,
      // a data-only push on Android with the picture signed and widget-sized. Videos can't be drawn there.
      const imageUrl = moment.type === "photo" ? await widgetImageUrl(env, moment.mediaUrl) : "";
      if (imageUrl) {
        return notifyUser(env, db, partner, notification, {
          type: "moment",
          momentId: id,
          imageUrl,
          caption,
          fromName: name, // not "from": FCM reserves it and refuses the whole message
        }, { dataOnlyOnAndroid: true });
      }
      return notifyUser(env, db, partner, notification, { type: "moment", momentId: id });
    }

    case "letter": {
      const letter = await db.get(`couples/${coupleId}/letters/${id}`);
      if (letter?.authorId !== uid || letter.recipientId !== partner) throw new HttpError(403, "Not your letter");
      return notifyUser(env, db, partner, {
        title: "You have a new letter 💌",
        body: `${name}: "${letter.title}"`,
      }, { type: "letter", letterId: id });
    }

    case "letter_opened": {
      const letter = await db.get(`couples/${coupleId}/letters/${id}`);
      if (letter?.recipientId !== uid || letter.status !== "opened") throw new HttpError(403, "Not opened by you");
      return notifyUser(env, db, letter.authorId as string, {
        title: "Your letter was opened 💌",
        body: `${name} just opened "${letter.title}"`,
      }, { type: "letter_opened", letterId: id });
    }

    case "answer": {
      const question = await db.get(`couples/${coupleId}/questions/${id}`);
      const answeredBy = (question?.answeredBy as string[] | undefined) ?? [];
      if (!answeredBy.includes(uid)) throw new HttpError(403, "You haven't answered");
      return notifyUser(env, db, partner, question!.revealed
        ? { title: "Answers revealed ✨", body: `See what ${name} said about today's question` }
        : { title: "Today's question 💭", body: `${name} answered. Your turn!` },
      { type: "question", dateKey: id });
    }

    default:
      throw new HttpError(400, "Unknown event");
  }
}

const MAX_URLS = 60;

/**
 * Signed delivery URLs for media the caller may see, in the order asked (null for any they may not, or that
 * isn't one of ours). Media is private (Cloudinary `authenticated` delivery): documents only hold an unsigned
 * locator, and this is the one way to turn it into something a phone can load. Allowed: anything in the
 * caller's active couple, and the caller's or their partner's profile photos.
 */
async function handleMediaUrls(env: Env, db: Firestore, uid: string, body: Record<string, unknown>) {
  const items = body.items;
  if (!Array.isArray(items) || items.length === 0 || items.length > MAX_URLS) throw new HttpError(400, "Bad items");
  let couple: Doc | null = null;
  if (body.coupleId !== undefined && body.coupleId !== null) {
    couple = await requireMember(db, str(body.coupleId, "coupleId"), uid);
    if (couple.status !== "active") throw new HttpError(403, "Couple is not active");
  }
  const partner = couple ? partnerOf(couple, uid) : "";
  const urls = await Promise.all(items.map(async (raw: unknown) => {
    const item = (raw ?? {}) as Record<string, unknown>;
    const ref = parseMediaUrl(item.url);
    if (!ref || ref.cloud !== env.CLOUDINARY_CLOUD_NAME || !mayView(ref.publicId, uid, couple, partner)) return null;
    return signedDeliveryUrl(env, ref, { width: Number(item.width), square: item.square === true, face: item.face === true });
  }));
  return { urls };
}

function mayView(publicId: string, uid: string, couple: Doc | null, partner: string): boolean {
  if (couple && publicId.startsWith(`couples/${couple._id}/`)) return true;
  const owner = /^users\/([A-Za-z0-9_-]+)\/profile\//.exec(publicId)?.[1];
  return owner !== undefined && (owner === uid || (partner !== "" && owner === partner));
}

/** A picture for the partner's home-screen widget (a doodle or a photo moment), signed and 900 px wide like the
 * app's own widget sync. Empty if it isn't one of our own stored pictures. */
async function widgetImageUrl(env: Env, stored: unknown): Promise<string> {
  const ref = parseMediaUrl(stored);
  return ref && ref.cloud === env.CLOUDINARY_CLOUD_NAME ? signedDeliveryUrl(env, ref, { width: 900 }) : "";
}

/** Signs or deletes a profile photo. The path is built from the caller's own uid, so nobody can touch anyone else's. */
async function handleProfilePhoto(env: Env, uid: string, route: string, rawId: unknown): Promise<unknown> {
  const photoId = str(rawId, "profilePhotoId");
  if (!/^[A-Za-z0-9]{1,40}$/.test(photoId)) throw new HttpError(400, "Bad profilePhotoId");
  const path = `users/${uid}/profile/${photoId}`;
  if (route === "/media/sign") return signUpload(env, path, "image");
  await destroy(env, path, "image");
  return { ok: true };
}

async function handleSign(env: Env, couple: Doc, uid: string, body: Record<string, unknown>) {
  if (couple.status !== "active") throw new HttpError(403, "Couple is not active");
  // Doodle: always inside the caller's own folder (the rules pin the same path), image only.
  if (body.doodleId !== undefined) {
    const doodleId = str(body.doodleId, "doodleId");
    if (!/^[A-Za-z0-9]{1,40}$/.test(doodleId)) throw new HttpError(400, "Bad doodleId");
    return signUpload(env, `couples/${couple._id}/doodles/${uid}/${doodleId}`, "image");
  }
  // Chat photo: always inside the caller's own chat folder, image only; the rules pin the same path (and the
  // message id) on the message document.
  if (body.messageId !== undefined) {
    const messageId = str(body.messageId, "messageId");
    if (!/^[A-Za-z0-9]{1,40}$/.test(messageId)) throw new HttpError(400, "Bad messageId");
    return signUpload(env, `couples/${couple._id}/chat/${uid}/${messageId}`, "image");
  }
  // Album photo. The path must match the mediaPath the Firestore rules require on the photo document.
  if (body.albumId !== undefined) {
    const albumId = str(body.albumId, "albumId");
    const photoId = str(body.photoId, "photoId");
    return signUpload(env, `couples/${couple._id}/albums/${albumId}/${photoId}`, "image");
  }
  const momentId = str(body.momentId, "momentId");
  const resourceType: ResourceType = body.type === "video" ? "video" : "image";
  // Must match the storagePath the Firestore rules require on the moment document.
  return signUpload(env, `couples/${couple._id}/moments/${momentId}/media`, resourceType);
}

async function handleDelete(env: Env, db: Firestore, coupleId: string, uid: string, body: Record<string, unknown>) {
  if (body.doodle === true) {
    // Removes the media of the caller's current doodle (called before it is replaced).
    const doodle = await db.get(`couples/${coupleId}/doodles/${uid}`);
    if (!doodle) return;
    const path = doodle.mediaPath as string;
    if (!path.startsWith(`couples/${coupleId}/doodles/${uid}/`)) throw new HttpError(403, "Not your doodle");
    await destroy(env, path, "image");
    return;
  }
  if (body.messageId !== undefined) {
    // A chat photo is removed by its author. The path is built from the caller's own uid, so nobody can ever
    // destroy anything outside their own chat folder, and it works whether or not the message document still
    // exists (unsend deletes it first; a photo that never got sent leaves a file behind).
    const messageId = str(body.messageId, "messageId");
    if (!/^[A-Za-z0-9]{1,40}$/.test(messageId)) throw new HttpError(400, "Bad messageId");
    await destroy(env, `couples/${coupleId}/chat/${uid}/${messageId}`, "image");
    return;
  }
  if (body.albumId !== undefined) {
    // Album photos are shared: either partner (already verified as a member) may delete them.
    const albumId = str(body.albumId, "albumId");
    const photoId = str(body.photoId, "photoId");
    const photo = await db.get(`couples/${coupleId}/albums/${albumId}/photos/${photoId}`);
    if (!photo) return;
    const path = photo.mediaPath as string;
    if (!path.startsWith(`couples/${coupleId}/albums/`)) throw new HttpError(403, "Not an album photo");
    await destroy(env, path, "image");
    return;
  }
  const moment = await db.get(`couples/${coupleId}/moments/${str(body.momentId, "momentId")}`);
  if (!moment) return;
  if (moment.authorId !== uid) throw new HttpError(403, "Not your moment");
  await destroy(env, moment.storagePath as string, moment.type === "video" ? "video" : "image");
}

/** Marks date letters whose time has come as unlocked and tells the recipient. */
async function unlockDueLetters(env: Env, db: Firestore): Promise<void> {
  const due = await db.query("", {
    from: [{ collectionId: "letters", allDescendants: true }],
    where: and(
      where("status", "EQUAL", "sealed"),
      where("unlockType", "EQUAL", "date"),
      where("unlockAt", "LESS_THAN_OR_EQUAL", new Date()),
    ),
    limit: 8, // keeps each run inside the free plan's subrequest limit; the rest go next run
  });

  for (const letter of due) {
    await db.batchWrite([{
      update: { name: letter._name, fields: { status: encode("unlocked") } },
      updateMask: { fieldPaths: ["status"] },
      updateTransforms: [{ fieldPath: "unlockedAt", setToServerValue: "REQUEST_TIME" }],
    }]);
    await notifyUser(env, db, letter.recipientId as string, {
      title: "A letter just unlocked 💌",
      body: `"${letter.title}" is ready to open`,
    }, { type: "letter", letterId: letter._id });
  }
}

/** Permanently deletes couples (Firestore + Cloudinary + their invites) 30 days after they unpaired. */
async function purgeEndedCouples(env: Env, db: Firestore): Promise<void> {
  const ended = await db.query("", {
    from: [{ collectionId: "couples" }],
    where: and(where("status", "EQUAL", "ended"), where("purgeAfter", "LESS_THAN_OR_EQUAL", new Date())),
    limit: 2,
  });

  for (const couple of ended) {
    await deletePrefix(env, `couples/${couple._id}/`);
    // The invites that created or re-opened this couple, with any sealed first letter (they live outside it).
    const invites = await db.query("", {
      from: [{ collectionId: "invites" }],
      where: where("coupleId", "EQUAL", couple._id),
      limit: 20,
    });
    await db.batchWrite(invites.flatMap((i) => [{ delete: db.name(`invites/${i._id}/sealed/letter`) }, { delete: i._name }]));
    // Every document below the couple, any depth, in pages of 400.
    for (let page = 0; page < 5; page++) {
      const descendants = await db.query(`couples/${couple._id}`, {
        from: [{ allDescendants: true }],
        select: { fields: [{ fieldPath: "__name__" }] },
        limit: 400,
      });
      if (descendants.length === 0) {
        await db.batchWrite([{ delete: couple._name }]);
        break;
      }
      await db.batchWrite(descendants.map((d) => ({ delete: d._name })));
    }
  }
}

/** The game's name for push text, from the stored kind (never from the client). */
function gameTitle(kind: unknown): string {
  if (kind === "wyr") return "Would You Rather";
  if (kind === "likely") return "Who Is More Likely To";
  if (kind === "sentence") return "Finish My Sentence";
  if (kind === "trivia") return "Couple Trivia";
  if (kind === "draw") return "Draw & Guess";
  if (kind === "date") return "Virtual Date Night";
  return "A game for the two of you";
}
