import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeBackend, env, idToken, isReservedFcmDataKey, pairedCouple, post, sha1Hex } from "./helpers";

let backend: FakeBackend;
let worker: ExportedHandler<typeof env>;

beforeEach(async () => {
  vi.resetModules(); // fresh token / JWKS caches per test
  backend = pairedCouple(new FakeBackend());
  backend.install();
  worker = (await import("../src/index")).default as ExportedHandler<typeof env>;
});
afterEach(() => vi.unstubAllGlobals());

const call = (req: Request) => worker.fetch!(req as any, env, {} as ExecutionContext);
const json = async (res: Response) => (await res.json()) as Record<string, any>;

/** The signature an image upload must carry: private delivery, phone formats only, resized and stripped of metadata on arrival. */
const imageUploadSignature = (publicId: string, timestamp: string, tags = "") =>
  sha1Hex(
    `allowed_formats=jpg,jpeg,png,webp,heic,heif,avif&overwrite=false&public_id=${publicId}${tags ? `&tags=${tags}` : ""}` +
      `&timestamp=${timestamp}&transformation=c_limit,w_2560,h_2560,fl_force_strip&type=authenticated` + "super-secret",
  );

describe("authentication", () => {
  it("only accepts POST", async () => {
    const res = await call(new Request("https://worker.test/notify", { method: "GET" }));
    expect(res.status).toBe(405);
  });

  it("rejects a missing or malformed token", async () => {
    expect((await call(await post("/notify", { coupleId: "c1" }, { token: null }))).status).toBe(401);
    expect((await call(await post("/notify", { coupleId: "c1" }, { token: "not-a-jwt" }))).status).toBe(401);
  });

  it("rejects tokens signed by someone else, for another project, from another issuer, or expired", async () => {
    const bad = [
      await idToken("alice", { signWith: "other" }),
      await idToken("alice", { audience: "other-project" }),
      await idToken("alice", { issuer: "https://securetoken.google.com/other-project" }),
      await idToken("alice", { expiresAt: Math.floor(Date.now() / 1000) - 60 }),
    ];
    for (const token of bad) {
      const res = await call(await post("/notify", { coupleId: "c1", event: "paired" }, { token }));
      expect(res.status).toBe(401);
    }
    expect(backend.pushes()).toHaveLength(0);
  });

  it("never reaches Firestore before the token is verified", async () => {
    await call(await post("/notify", { coupleId: "c1" }, { token: null }));
    expect(backend.find((c) => c.url.includes("firestore.googleapis.com"))).toHaveLength(0);
  });
});

describe("authorization and input checks", () => {
  it("requires a plain coupleId", async () => {
    expect((await call(await post("/notify", {}))).status).toBe(400);
    expect((await call(await post("/notify", { coupleId: "" }))).status).toBe(400);
    expect((await call(await post("/notify", { coupleId: 5 }))).status).toBe(400);
    // A slash would let a caller walk to other documents.
    expect((await call(await post("/notify", { coupleId: "c1/taps/x" }))).status).toBe(400);
    expect((await call(new Request("https://worker.test/notify", { method: "POST", headers: { Authorization: `Bearer ${await idToken("alice")}` }, body: "not json" }))).status).toBe(400);
  });

  it("refuses people who are not in the couple, and couples that do not exist", async () => {
    const outsider = await call(await post("/notify", { coupleId: "c1", event: "paired" }, { uid: "mallory" }));
    expect(outsider.status).toBe(403);
    expect((await json(outsider)).error).toBe("Not your couple");
    expect((await call(await post("/notify", { coupleId: "nope", event: "paired" }))).status).toBe(403);
    expect(backend.pushes()).toHaveLength(0);
  });

  it("404s unknown routes for members and hides internal errors", async () => {
    expect((await call(await post("/nope", { coupleId: "c1" }))).status).toBe(404);
    backend.firestoreError = 500;
    const res = await call(await post("/notify", { coupleId: "c1", event: "paired" }));
    expect(res.status).toBe(500);
    expect(await json(res)).toEqual({ error: "Internal error" });
  });
});

describe("POST /notify", () => {
  async function send(event: string, id?: string, uid = "alice", extra: object = {}) {
    return call(await post("/notify", { coupleId: "c1", event, id, ...extra }, { uid }));
  }

  it("tap: pushes to the partner only, with text built from stored data", async () => {
    backend.set("couples/c1/taps/t1", { fromUid: "alice" });
    const res = await send("tap", "t1", "alice", { title: "Evil title", body: "Evil body" });
    expect(res.status).toBe(200);
    expect(backend.pushes()).toEqual([
      expect.objectContaining({
        token: "tokB",
        notification: { title: "💓", body: "Alice is thinking of you" }, // first name only, caller text ignored
        data: { type: "tap" },
      }),
    ]);
  });

  it("doodle: pushes to the partner using the stored caption, only for your own doodle", async () => {
    backend.set("couples/c1/doodles/alice", { authorId: "alice", caption: "miss u", mediaPath: "couples/c1/doodles/alice/d1", mediaUrl: "https://res.cloudinary.com/demo-cloud/image/authenticated/v1/couples/c1/doodles/alice/d1.png" });
    const res = await send("doodle", "alice", "alice", { title: "Evil", body: "Evil" });
    expect(res.status).toBe(200);
    expect(backend.pushes()).toEqual([
      expect.objectContaining({
        token: "tokB",
        data: {
          type: "doodle",
          // Signed and widget-sized by the Worker: the phone downloads it natively, without asking.
          imageUrl: expect.stringMatching(/^https:\/\/res\.cloudinary\.com\/demo-cloud\/image\/authenticated\/s--[A-Za-z0-9_-]{8}--\/c_limit,w_960,q_auto,f_auto\/couples\/c1\/doodles\/alice\/d1$/),
          caption: "miss u",
          fromName: "Alice",
          title: "Alice sent you a doodle",
          body: "miss u",
        },
      }),
    ]);
    expect(backend.pushes()[0].notification).toBeUndefined(); // data-only on Android: the app shows it and updates the widget while closed
    expect(Object.keys(backend.pushes()[0].data).filter(isReservedFcmDataKey)).toEqual([]); // FCM would refuse the push
    expect((await send("doodle", "alice", "bob")).status).toBe(403); // bob has no doodle of his own
    expect((await send("doodle", undefined)).status).toBe(400);
  });

  it("tap: refuses taps that are not yours, missing ones, and a missing id", async () => {
    backend.set("couples/c1/taps/t2", { fromUid: "bob" });
    expect((await send("tap", "t2")).status).toBe(403);
    expect((await send("tap", "ghost")).status).toBe(403);
    expect((await send("tap", undefined)).status).toBe(400);
    expect(backend.pushes()).toHaveLength(0);
  });

  it("quiz: the inviter's invite pushes the stored title to the partner, nothing else, and only for your own open invite", async () => {
    backend.set("couples/c1/quizSessions/s1", { invitedBy: "alice", quizTitle: "Deep talk", answeredBy: [], revealed: false });
    const res = await send("quiz", "s1", "alice", { title: "Evil" });
    expect(res.status).toBe(200);
    expect(backend.pushes()).toEqual([
      expect.objectContaining({ token: "tokB", notification: { title: "Alice sent you a quiz", body: "Deep talk" }, data: { type: "quiz", sessionId: "s1" } }),
    ]);
    expect((await send("quiz", "s1", "bob")).status).toBe(403); // bob did not send it
    expect((await send("quiz", "ghost")).status).toBe(403);
    expect((await send("quiz", undefined)).status).toBe(400);
    backend.set("couples/c1/quizSessions/s2", { invitedBy: "alice", quizTitle: "x", answeredBy: ["alice", "bob"], revealed: true });
    expect((await send("quiz", "s2")).status).toBe(403); // already revealed: nothing to invite to
    expect(backend.pushes()).toHaveLength(1);
  });

  it("quiz_remind: only right after the app stamped a reminder, only by the inviter", async () => {
    backend.set("couples/c1/quizSessions/s1", { invitedBy: "alice", quizTitle: "Deep talk", answeredBy: ["alice"], revealed: false, remindedAt: new Date() });
    expect((await send("quiz_remind", "s1")).status).toBe(200);
    expect(backend.pushes().at(-1)!.notification).toEqual({ title: "Alice is waiting for your answers", body: "Deep talk" });
    expect((await send("quiz_remind", "s1", "bob")).status).toBe(403);
    backend.set("couples/c1/quizSessions/s1", { invitedBy: "alice", quizTitle: "Deep talk", answeredBy: ["alice"], revealed: false, remindedAt: new Date(Date.now() - 10 * 60_000) });
    expect((await send("quiz_remind", "s1")).status).toBe(403); // an old reminder cannot be replayed
    backend.set("couples/c1/quizSessions/s3", { invitedBy: "alice", quizTitle: "Deep talk", answeredBy: ["alice"], revealed: false });
    expect((await send("quiz_remind", "s3")).status).toBe(403); // never stamped
    expect(backend.pushes()).toHaveLength(1);
  });

  it("quiz_answered: tells the partner it is their turn, or that the results are ready, and needs you to have answered", async () => {
    backend.set("couples/c1/quizSessions/s1", { invitedBy: "bob", quizTitle: "Deep talk", answeredBy: ["alice"], revealed: false });
    expect((await send("quiz_answered", "s1")).status).toBe(200);
    expect(backend.pushes().at(-1)!.notification).toEqual({ title: "Alice answered a quiz", body: "Deep talk: your turn" });
    backend.set("couples/c1/quizSessions/s1", { invitedBy: "bob", quizTitle: "Deep talk", answeredBy: ["bob", "alice"], revealed: true });
    expect((await send("quiz_answered", "s1")).status).toBe(200);
    expect(backend.pushes().at(-1)!.notification).toEqual({ title: "Your quiz results are ready", body: "See how alike you and Alice are" });
    backend.set("couples/c1/quizSessions/s2", { invitedBy: "bob", quizTitle: "x", answeredBy: ["bob"], revealed: false });
    expect((await send("quiz_answered", "s2")).status).toBe(403); // alice has not answered
    expect(backend.pushes()).toHaveLength(2);
  });

  it("game: the inviter's fresh open game pushes a title built from the stored kind, and nothing else", async () => {
    const game = (over: Record<string, unknown> = {}) => ({ kind: "wyr", invitedBy: "alice", status: "open", roundCount: 10, progress: {}, createdAt: new Date(), ...over });
    backend.set("couples/c1/gameSessions/g1", game());
    const res = await send("game", "g1", "alice", { title: "Evil" });
    expect(res.status).toBe(200);
    expect(backend.pushes().at(-1)).toEqual(
      expect.objectContaining({ token: "tokB", notification: { title: "Alice wants to play", body: "Would You Rather" }, data: { type: "game", sessionId: "g1" } }),
    );
    backend.set("couples/c1/gameSessions/g4", game({ kind: "likely" }));
    expect((await send("game", "g4")).status).toBe(200);
    expect(backend.pushes().at(-1)!.notification).toEqual({ title: "Alice wants to play", body: "Who Is More Likely To" });
    backend.set("couples/c1/gameSessions/g5", game({ kind: "sentence" }));
    expect((await send("game", "g5")).status).toBe(200);
    expect(backend.pushes().at(-1)!.notification).toEqual({ title: "Alice wants to play", body: "Finish My Sentence" });
    backend.set("couples/c1/gameSessions/g6", game({ kind: "trivia" }));
    expect((await send("game", "g6")).status).toBe(200);
    expect(backend.pushes().at(-1)!.notification).toEqual({ title: "Alice wants to play", body: "Couple Trivia" });
    backend.set("couples/c1/gameSessions/g7", game({ kind: "draw" }));
    expect((await send("game", "g7")).status).toBe(200);
    expect(backend.pushes().at(-1)!.notification).toEqual({ title: "Alice wants to play", body: "Draw & Guess" });
    backend.set("couples/c1/gameSessions/g8", game({ kind: "date" }));
    expect((await send("game", "g8")).status).toBe(200);
    expect(backend.pushes().at(-1)!.notification).toEqual({ title: "Alice wants to play", body: "Virtual Date Night" });
    expect((await send("game", "g1", "bob")).status).toBe(403); // bob did not start it
    expect((await send("game", "ghost")).status).toBe(403);
    expect((await send("game", undefined)).status).toBe(400);
    backend.set("couples/c1/gameSessions/g2", game({ createdAt: new Date(Date.now() - 10 * 60_000) }));
    expect((await send("game", "g2")).status).toBe(403); // an old invite cannot be replayed
    backend.set("couples/c1/gameSessions/g3", game({ status: "ended" }));
    expect((await send("game", "g3")).status).toBe(403);
    expect(backend.pushes()).toHaveLength(6);
  });

  it("game_done: tells the partner it is their turn, or that results are ready, and needs you to have finished", async () => {
    const game = (progress: Record<string, number>) => ({ kind: "wyr", invitedBy: "bob", status: "open", roundCount: 10, progress, createdAt: new Date() });
    backend.set("couples/c1/gameSessions/g1", game({ alice: 10, bob: 4 }));
    expect((await send("game_done", "g1")).status).toBe(200);
    expect(backend.pushes().at(-1)!.notification).toEqual({ title: "Alice finished a game", body: "Would You Rather: your turn" });
    backend.set("couples/c1/gameSessions/g1", game({ alice: 10, bob: 10 }));
    expect((await send("game_done", "g1")).status).toBe(200);
    expect(backend.pushes().at(-1)!.notification).toEqual({ title: "Your game results are ready", body: "See how you and Alice did" });
    backend.set("couples/c1/gameSessions/g2", game({ alice: 9, bob: 10 }));
    expect((await send("game_done", "g2")).status).toBe(403); // alice has not finished
    expect(backend.pushes()).toHaveLength(2);
  });

  describe("message", () => {
    const sentNow = (over: Record<string, unknown> = {}) => ({ authorId: "alice", kind: "text", text: "miss you already", createdAt: new Date(), ...over });

    it("pushes the sender's first name and the message text to the partner, tagged so a burst replaces itself", async () => {
      backend.set("couples/c1/messages/m1", sentNow());
      const res = await send("message", "m1", "alice", { title: "Evil", body: "Evil" });
      expect(res.status).toBe(200);
      const [push] = backend.pushes() as any[];
      expect(push).toEqual(expect.objectContaining({
        token: "tokB",
        notification: { title: "Alice", body: "miss you already" }, // built from the stored message, never from the request
        data: { type: "message", messageId: "m1" },
      }));
      // Tray replacement: Android tag + collapse key, iOS collapse id.
      expect(push.android).toEqual({ priority: "HIGH", collapse_key: "chat", notification: { tag: "chat" } });
      expect(push.apns.headers).toEqual({ "apns-collapse-id": "chat" });
    });

    it("a photo says so instead of showing anything", async () => {
      backend.set("couples/c1/messages/p1", sentNow({ kind: "photo", text: undefined, mediaPath: "couples/c1/chat/alice/p1" }));
      await send("message", "p1");
      expect((backend.pushes()[0] as any).notification).toEqual({ title: "Alice", body: "Sent you a photo" });
    });

    it("shortens long text to about 80 characters, flattens line breaks, and never splits an emoji", async () => {
      backend.set("couples/c1/messages/m1", sentNow({ text: "line one\n\nline   two " + "x".repeat(200) }));
      await send("message", "m1");
      const body = (backend.pushes()[0] as any).notification.body as string;
      expect(body.startsWith("line one line two xxx")).toBe(true);
      expect(Array.from(body)).toHaveLength(81); // 80 characters plus the ellipsis
      expect(body.endsWith("…")).toBe(true);

      backend.set("couples/c1/messages/m2", sentNow({ text: "💞".repeat(100) }));
      await send("message", "m2");
      const emoji = (backend.pushes()[1] as any).notification.body as string;
      expect(emoji).toBe("💞".repeat(80) + "…");
      expect(emoji).not.toMatch(/[\ud800-\udbff](?![\udc00-\udfff])|(?<![\ud800-\udbff])[\udc00-\udfff]/); // no lone surrogate
    });

    it("sends nothing when the RECIPIENT has muted chat, but still says OK (and pushes again once unmuted)", async () => {
      backend.set("couples/c1/messages/m1", sentNow());
      backend.set("couples/c1/chatState/bob", { muted: true });
      expect((await send("message", "m1")).status).toBe(200);
      expect(backend.pushes()).toHaveLength(0);
      backend.set("couples/c1/chatState/bob", { muted: false });
      await send("message", "m1");
      expect(backend.pushes()).toHaveLength(1);
    });

    it("a mute only silences the person who set it: bob muting does not stop bob's own messages reaching alice", async () => {
      backend.set("couples/c1/chatState/bob", { muted: true });
      backend.set("couples/c1/messages/m2", sentNow({ authorId: "bob" }));
      await send("message", "m2", "bob");
      expect(backend.pushes()).toHaveLength(1);
      expect((backend.pushes()[0] as any).token).toBe("tokA");
      // And alice muting means bob's messages to her stay quiet while hers to bob still ring.
      backend.set("couples/c1/chatState/alice", { muted: true });
      backend.set("couples/c1/messages/m3", sentNow({ authorId: "bob" }));
      await send("message", "m3", "bob");
      backend.set("couples/c1/messages/m4", sentNow());
      backend.set("couples/c1/chatState/bob", { muted: false });
      await send("message", "m4", "alice");
      expect(backend.pushes()).toHaveLength(2);
      expect((backend.pushes()[1] as any).token).toBe("tokB");
    });

    it("refuses messages that are not yours, missing, too old to announce, or missing an id", async () => {
      backend.set("couples/c1/messages/m1", sentNow());
      expect((await send("message", "m1", "bob")).status).toBe(403); // bob did not write it
      expect((await send("message", "ghost")).status).toBe(403);
      backend.set("couples/c1/messages/old", sentNow({ createdAt: new Date(Date.now() - 5 * 60_000) }));
      expect((await send("message", "old")).status).toBe(403); // an old message cannot be replayed as a new push
      backend.set("couples/c1/messages/nodate", sentNow({ createdAt: undefined }));
      expect((await send("message", "nodate")).status).toBe(403);
      expect((await send("message", undefined)).status).toBe(400);
      expect((await send("message", "a/b")).status).toBe(400);
      expect(backend.pushes()).toHaveLength(0);
    });

    it("other pushes are untouched: no collapse key or tag on taps, doodles or quizzes", async () => {
      backend.set("couples/c1/taps/t1", { fromUid: "alice" });
      await send("tap", "t1");
      const tap = backend.pushes()[0] as any;
      expect(tap.android).toEqual({ priority: "HIGH" });
      expect(tap.apns).toEqual({ payload: { aps: { sound: "default" } } });
    });
  });

  it("rejects unknown events", async () => {
    expect((await send("explode", "x")).status).toBe(400);
  });

  it("paired: notifies the partner, but not for an ended couple", async () => {
    expect((await send("paired")).status).toBe(200);
    expect(backend.pushes()[0].notification.title).toBe("You're connected 💞");
    backend.calls.length = 0;
    backend.set("couples/c1", { members: ["alice", "bob"], status: "ended" });
    expect((await send("paired")).status).toBe(200);
    expect(backend.pushes()).toHaveLength(0);
  });

  it("does nothing when the couple has no partner yet", async () => {
    backend.set("couples/c1", { members: ["alice"], status: "active" });
    expect((await send("paired")).status).toBe(200);
    expect(backend.pushes()).toHaveLength(0);
  });

  it("moment: a photo is data-only on Android with a signed widget picture; a video stays a normal push", async () => {
    const stored = "https://res.cloudinary.com/demo-cloud/image/authenticated/v1/couples/c1/moments/m1/media.jpg";
    backend
      .set("couples/c1/moments/p1", { authorId: "alice", type: "photo", caption: "Sunset", mediaUrl: stored })
      .set("couples/c1/moments/v1", { authorId: "alice", type: "video", caption: null, mediaUrl: "https://res.cloudinary.com/demo-cloud/video/authenticated/v1/couples/c1/moments/v1/media.mp4" });
    expect((await send("moment", "p1", "alice", { title: "Evil" })).status).toBe(200);
    expect((await send("moment", "v1")).status).toBe(200);
    const [photo, video] = backend.pushes();
    expect(photo.notification).toBeUndefined(); // the app shows it natively and updates the widget, also while closed
    expect(photo.data).toEqual({
      type: "moment",
      momentId: "p1",
      imageUrl: expect.stringMatching(/^https:\/\/res\.cloudinary\.com\/demo-cloud\/image\/authenticated\/s--[A-Za-z0-9_-]{8}--\/c_limit,w_960,q_auto,f_auto\/couples\/c1\/moments\/m1\/media$/),
      caption: "Sunset",
      fromName: "Alice",
      title: "Alice shared a moment",
      body: "Sunset",
    });
    expect(Object.keys(photo.data).filter(isReservedFcmDataKey)).toEqual([]);
    expect(video.notification).toEqual({ title: "Alice shared a moment", body: "Tap to see it 📸" });
    expect(video.data).toEqual({ type: "moment", momentId: "v1" });
  });

  it("moment: a photo from another cloud is not signed, and goes as a normal push", async () => {
    backend.set("couples/c1/moments/p2", { authorId: "alice", type: "photo", caption: null, mediaUrl: "https://res.cloudinary.com/other-cloud/image/upload/v1/x.jpg" });
    await send("moment", "p2");
    expect(backend.pushes()[0].notification).toEqual({ title: "Alice shared a moment", body: "Tap to see it 📸" });
    expect(backend.pushes()[0].data).toEqual({ type: "moment", momentId: "p2" });
  });

  it("moment: uses the stored caption, or a default, and only for your own moment", async () => {
    backend.set("couples/c1/moments/m1", { authorId: "alice", caption: "Sunset" }).set("couples/c1/moments/m2", { authorId: "alice", caption: null });
    await send("moment", "m1");
    await send("moment", "m2");
    expect(backend.pushes().map((p) => p.notification)).toEqual([
      { title: "Alice shared a moment", body: "Sunset" },
      { title: "Alice shared a moment", body: "Tap to see it 📸" },
    ]);
    backend.set("couples/c1/moments/m3", { authorId: "bob" });
    expect((await send("moment", "m3")).status).toBe(403);
  });

  it("letter: only the author can announce it, and only to its recipient", async () => {
    backend.set("couples/c1/letters/L1", { authorId: "alice", recipientId: "bob", title: "Open when you miss me", status: "sealed" });
    expect((await send("letter", "L1")).status).toBe(200);
    expect(backend.pushes()[0]).toMatchObject({ token: "tokB", data: { type: "letter", letterId: "L1" } });
    expect((await send("letter", "L1", "bob")).status).toBe(403);
    backend.set("couples/c1/letters/L2", { authorId: "alice", recipientId: "alice", title: "x", status: "sealed" });
    expect((await send("letter", "L2")).status).toBe(403);
  });

  it("letter_opened: only the recipient, only once it really is opened, and it tells the author", async () => {
    backend.set("couples/c1/letters/L1", { authorId: "alice", recipientId: "bob", title: "Hi", status: "sealed" });
    expect((await send("letter_opened", "L1", "bob")).status).toBe(403); // still sealed: can't fake an "opened" push
    backend.set("couples/c1/letters/L1", { authorId: "alice", recipientId: "bob", title: "Hi", status: "opened" });
    expect((await send("letter_opened", "L1", "alice")).status).toBe(403);
    expect((await send("letter_opened", "L1", "bob")).status).toBe(200);
    expect(backend.pushes().at(-1)).toMatchObject({ token: "tokA", notification: { title: "Your letter was opened 💌", body: 'Bob just opened "Hi"' } });
  });

  it("answer: nudges the partner, announces the reveal, and needs you to have answered", async () => {
    backend.set("couples/c1/questions/2026-12-11", { answeredBy: ["alice"], revealed: false });
    await send("answer", "2026-12-11");
    expect(backend.pushes().at(-1)!.notification.title).toBe("Today's question 💭");
    backend.set("couples/c1/questions/2026-12-11", { answeredBy: ["alice", "bob"], revealed: true });
    await send("answer", "2026-12-11");
    expect(backend.pushes().at(-1)!.notification.title).toBe("Answers revealed ✨");
    backend.set("couples/c1/questions/2026-12-12", { answeredBy: ["bob"], revealed: false });
    expect((await send("answer", "2026-12-12")).status).toBe(403);
  });
});

describe("POST /media/urls", () => {
  const cld = (path: string, kind = "image", delivery = "authenticated") => `https://res.cloudinary.com/demo-cloud/${kind}/${delivery}/v17/${path}.jpg`;
  const urls = async (body: object, uid = "alice") => call(await post("/media/urls", body, { uid }));
  const signed = /^https:\/\/res\.cloudinary\.com\/demo-cloud\/image\/authenticated\/s--[A-Za-z0-9_-]{8}--\//;

  it("signs the couple's media and both partners' profile photos, in the order asked", async () => {
    const res = await urls({
      coupleId: "c1",
      items: [
        { url: cld("couples/c1/moments/m1/media", "image", "upload"), width: 400, square: true }, // an older, public locator
        { url: cld("users/bob/profile/p1"), width: 320, square: true, face: true },
        { url: cld("users/alice/profile/p2") },
      ],
    });
    expect(res.status).toBe(200);
    const out = (await json(res)).urls as string[];
    expect(out).toHaveLength(3);
    out.forEach((u) => expect(u).toMatch(signed));
    expect(out[0]).toMatch(/\/c_fill,w_480,h_480,q_auto,f_auto\/couples\/c1\/moments\/m1\/media$/);
    expect(out[1]).toMatch(/\/c_fill,g_face,w_480,h_480,q_auto,f_auto\/users\/bob\/profile\/p1$/);
    expect(out[2]).toMatch(/\/c_limit,w_1600,q_auto,f_auto\/users\/alice\/profile\/p2$/);
    expect(JSON.stringify(out)).not.toContain("super-secret");
  });

  it("answers null for anything the caller may not see, and for foreign or malformed URLs", async () => {
    const out = (await json(await urls({
      coupleId: "c1",
      items: [
        { url: cld("couples/c2/moments/m1/media") }, // another couple
        { url: cld("users/mallory/profile/p1") }, // a stranger's profile photo
        { url: "https://res.cloudinary.com/other-cloud/image/authenticated/v1/couples/c1/moments/m1/media.jpg" },
        { url: "https://example.com/x.jpg" },
        { url: 42 },
        null,
        { url: cld("couples/c1/albums/a1/p1") },
      ],
    }))).urls as (string | null)[];
    expect(out.slice(0, 6)).toEqual([null, null, null, null, null, null]);
    expect(out[6]).toMatch(signed);
  });

  it("works unpaired, for the caller's own profile photo only", async () => {
    const out = (await json(await urls({ items: [{ url: cld("users/alice/profile/p1") }, { url: cld("users/bob/profile/p1") }, { url: cld("couples/c1/moments/m1/media") }] }))).urls;
    expect(out[0]).toMatch(signed);
    expect(out.slice(1)).toEqual([null, null]);
  });

  it("refuses outsiders, ended couples, bad lists and missing tokens", async () => {
    const item = { url: cld("couples/c1/moments/m1/media") };
    expect((await urls({ coupleId: "c1", items: [item] }, "mallory")).status).toBe(403);
    expect((await urls({ coupleId: "c1/x", items: [item] })).status).toBe(400);
    expect((await urls({ coupleId: "c1", items: [] })).status).toBe(400);
    expect((await urls({ coupleId: "c1", items: "x" })).status).toBe(400);
    expect((await urls({ coupleId: "c1", items: Array(61).fill(item) })).status).toBe(400);
    expect((await call(await post("/media/urls", { coupleId: "c1", items: [item] }, { token: null }))).status).toBe(401);
    pairedCouple(backend, "ended");
    expect((await urls({ coupleId: "c1", items: [item] })).status).toBe(403); // after an unpair, no new URLs
  });

  it("never calls Cloudinary: signing is local", async () => {
    await urls({ coupleId: "c1", items: [{ url: cld("couples/c1/moments/m1/media") }] });
    expect(backend.cloudinary()).toHaveLength(0);
  });
});

describe("POST /media/sign", () => {
  const sign = async (body: object, uid = "alice") => call(await post("/media/sign", { coupleId: "c1", ...body }, { uid }));

  it("signs an upload to the fixed path inside the couple's folder", async () => {
    const res = await sign({ momentId: "m1", type: "photo", publicId: "someone/elses/file" });
    expect(res.status).toBe(200);
    const out = await json(res);
    expect(out.uploadUrl).toBe("https://api.cloudinary.com/v1_1/demo-cloud/image/upload");
    expect(out.fields.public_id).toBe("couples/c1/moments/m1/media"); // client-supplied ids are ignored
    expect(out.fields.overwrite).toBe("false");
    expect(out.fields.api_key).toBe("key123");
    expect(out.fields.type).toBe("authenticated"); // private: only URLs the Worker signs can deliver it
    expect(out.fields.transformation).toBe("c_limit,w_2560,h_2560,fl_force_strip"); // stored without GPS / EXIF
    expect(out.fields.signature).toBe(await imageUploadSignature("couples/c1/moments/m1/media", out.fields.timestamp));
  });

  it("adds a signed tag when MEDIA_TAG is set (dev sharing a cloud with prod), and none otherwise", async () => {
    const untagged = await json(await sign({ momentId: "m1", type: "photo" }));
    expect(untagged.fields.tags).toBeUndefined();

    const devEnv = { ...env, MEDIA_TAG: "couple-dev" };
    const res = await worker.fetch!((await post("/media/sign", { coupleId: "c1", momentId: "m1", type: "photo" })) as any, devEnv, {} as ExecutionContext);
    const out = await json(res);
    expect(out.fields.tags).toBe("couple-dev");
    expect(out.fields.public_id).toBe("couples/c1/moments/m1/media"); // public ids, and so the security rules, are unchanged
    // The tag is covered by the signature (parameters sorted alphabetically), so it can't be removed or changed client-side.
    expect(out.fields.signature).toBe(
      await imageUploadSignature("couples/c1/moments/m1/media", out.fields.timestamp, "couple-dev"),
    );
  });

  it("never returns the API secret", async () => {
    const text = await (await sign({ momentId: "m1", type: "photo" })).text();
    expect(text).not.toContain("super-secret");
  });

  it("uses the video endpoint for videos and image for anything else", async () => {
    expect((await json(await sign({ momentId: "m1", type: "video" }))).uploadUrl).toContain("/video/upload");
    expect((await json(await sign({ momentId: "m1", type: "audio" }))).uploadUrl).toContain("/image/upload");
  });

  it("refuses an ended couple, outsiders, and path tricks", async () => {
    expect((await sign({ momentId: "../x/media" })).status).toBe(400);
    expect((await sign({})).status).toBe(400);
    expect((await sign({ momentId: "m1" }, "mallory")).status).toBe(403);
    pairedCouple(backend, "ended");
    const res = await sign({ momentId: "m1" });
    expect(res.status).toBe(403);
    expect((await json(res)).error).toBe("Couple is not active");
  });
});

describe("POST /media/sign for album photos", () => {
  const sign = async (body: object, uid = "alice") => call(await post("/media/sign", { coupleId: "c1", ...body }, { uid }));

  it("signs an image upload to the album path (client-supplied ids and types cannot change it)", async () => {
    const out = await json(await sign({ albumId: "a1", photoId: "p1", type: "video", publicId: "x/y" }));
    expect(out.uploadUrl).toBe("https://api.cloudinary.com/v1_1/demo-cloud/image/upload");
    expect(out.fields.public_id).toBe("couples/c1/albums/a1/p1");
    expect(out.fields.signature).toBe(await imageUploadSignature("couples/c1/albums/a1/p1", out.fields.timestamp));
  });

  it("is tagged in dev like moments", async () => {
    const res = await worker.fetch!((await post("/media/sign", { coupleId: "c1", albumId: "a1", photoId: "p1" })) as any, { ...env, MEDIA_TAG: "couple-dev" }, {} as ExecutionContext);
    expect((await json(res)).fields.tags).toBe("couple-dev");
  });

  it("refuses outsiders, ended couples and path tricks", async () => {
    expect((await sign({ albumId: "a1", photoId: "p1" }, "mallory")).status).toBe(403);
    expect((await sign({ albumId: "../x", photoId: "p1" })).status).toBe(400);
    expect((await sign({ albumId: "a1", photoId: "p/1" })).status).toBe(400);
    expect((await sign({ albumId: "a1" })).status).toBe(400);
    pairedCouple(backend, "ended");
    expect((await sign({ albumId: "a1", photoId: "p1" })).status).toBe(403);
  });
});

describe("doodles", () => {
  const sign = async (body: object, uid = "alice") => call(await post("/media/sign", { coupleId: "c1", ...body }, { uid }));
  const del = async (uid = "alice") => call(await post("/media/delete", { coupleId: "c1", doodle: true }, { uid }));

  it("signs an image upload inside the CALLER's own doodle folder, whoever the body names", async () => {
    const out = await json(await sign({ doodleId: "abc123", type: "video", userId: "bob" }));
    expect(out.uploadUrl).toBe("https://api.cloudinary.com/v1_1/demo-cloud/image/upload");
    expect(out.fields.public_id).toBe("couples/c1/doodles/alice/abc123");
    const bobs = await json(await sign({ doodleId: "abc123" }, "bob"));
    expect(bobs.fields.public_id).toBe("couples/c1/doodles/bob/abc123");
  });

  it("refuses odd ids, outsiders and ended couples", async () => {
    expect((await sign({ doodleId: "a/b" })).status).toBe(400);
    expect((await sign({ doodleId: "bad-id!" })).status).toBe(400);
    expect((await sign({ doodleId: "x".repeat(41) })).status).toBe(400);
    expect((await sign({ doodleId: "ok" }, "mallory")).status).toBe(403);
    pairedCouple(backend, "ended");
    expect((await sign({ doodleId: "ok" })).status).toBe(403);
  });

  it("deletes only the caller's own current doodle media", async () => {
    backend.set("couples/c1/doodles/alice", { authorId: "alice", mediaPath: "couples/c1/doodles/alice/d1" });
    expect((await del("bob")).status).toBe(200); // bob has no doodle: nothing happens
    expect(backend.cloudinary()).toHaveLength(0);
    expect((await del("alice")).status).toBe(200);
    const [destroy] = backend.cloudinary();
    expect(destroy.url).toBe("https://api.cloudinary.com/v1_1/demo-cloud/image/destroy");
    expect((destroy.body as Record<string, string>).public_id).toBe("couples/c1/doodles/alice/d1");
    expect((await del("mallory")).status).toBe(403);
  });

  it("never destroys a path outside the caller's doodle folder", async () => {
    backend.set("couples/c1/doodles/alice", { authorId: "alice", mediaPath: "couples/c1/doodles/bob/d1" });
    expect((await del("alice")).status).toBe(403);
    expect(backend.cloudinary()).toHaveLength(0);
  });
});

describe("profile photos", () => {
  const send = async (action: string, body: object, uid = "alice") => call(await post(`/media/${action}`, body, { uid }));

  it("signs an image upload in the CALLER's own folder, also for someone without a partner", async () => {
    const out = await json(await send("sign", { profilePhotoId: "p1", type: "video", uid: "bob", coupleId: "c1" }));
    expect(out.uploadUrl).toBe("https://api.cloudinary.com/v1_1/demo-cloud/image/upload"); // never video
    expect(out.fields.public_id).toBe("users/alice/profile/p1");
    expect(out.fields.overwrite).toBe("false");
    expect(JSON.stringify(out)).not.toContain("super-secret");
    expect((await json(await send("sign", { profilePhotoId: "p1" }, "single"))).fields.public_id).toBe("users/single/profile/p1");
  });

  it("deletes only inside the caller's own folder", async () => {
    expect((await send("delete", { profilePhotoId: "p1", uid: "bob" })).status).toBe(200);
    const [destroy] = backend.cloudinary();
    expect(destroy.url).toBe("https://api.cloudinary.com/v1_1/demo-cloud/image/destroy");
    expect((destroy.body as Record<string, string>).public_id).toBe("users/alice/profile/p1");
  });

  it("refuses bad ids and callers who are not signed in, and opens no other route", async () => {
    for (const bad of ["a/b", "bad-id", "x".repeat(41), "", "..", 7, null]) {
      expect((await send("sign", { profilePhotoId: bad })).status).toBe(400);
      expect((await send("delete", { profilePhotoId: bad })).status).toBe(400);
    }
    expect((await call(await post("/media/sign", { profilePhotoId: "p1" }, { token: null }))).status).toBe(401);
    expect((await call(await post("/notify", { profilePhotoId: "p1" }))).status).toBe(400); // still needs a couple
    expect(backend.cloudinary()).toHaveLength(0);
  });
});

describe("chat photos", () => {
  const sign = async (body: object, uid = "alice") => call(await post("/media/sign", { coupleId: "c1", ...body }, { uid }));
  const del = async (body: object, uid = "alice") => call(await post("/media/delete", { coupleId: "c1", ...body }, { uid }));

  it("signs an image upload inside the CALLER's own chat folder, whoever the body names", async () => {
    const out = await json(await sign({ messageId: "abc123", type: "video", userId: "bob", publicId: "x/y" }));
    expect(out.uploadUrl).toBe("https://api.cloudinary.com/v1_1/demo-cloud/image/upload"); // never video
    expect(out.fields.public_id).toBe("couples/c1/chat/alice/abc123");
    expect(out.fields.overwrite).toBe("false");
    expect(out.fields.signature).toBe(await imageUploadSignature("couples/c1/chat/alice/abc123", out.fields.timestamp));
    expect((await json(await sign({ messageId: "abc123" }, "bob"))).fields.public_id).toBe("couples/c1/chat/bob/abc123");
    expect(JSON.stringify(out)).not.toContain("super-secret");
  });

  it("tags dev uploads like every other kind", async () => {
    const devEnv = { ...env, MEDIA_TAG: "couple-dev" };
    const res = await worker.fetch!((await post("/media/sign", { coupleId: "c1", messageId: "m1" })) as any, devEnv, {} as ExecutionContext);
    expect((await json(res)).fields.tags).toBe("couple-dev");
  });

  it("refuses ids that the rules would refuse, outsiders and ended couples", async () => {
    for (const bad of ["a/b", "bad-id", "x".repeat(41), "", "..", "a b", "é"]) {
      expect((await sign({ messageId: bad })).status).toBe(400);
    }
    expect((await sign({ messageId: 7 })).status).toBe(400);
    expect((await sign({ messageId: "ok" }, "mallory")).status).toBe(403);
    pairedCouple(backend, "ended");
    expect((await sign({ messageId: "ok" })).status).toBe(403);
  });

  it("moment signing is exactly as before: the chat branch only applies when messageId is present", async () => {
    const moment = await json(await sign({ momentId: "m1", type: "video" }));
    expect(moment.uploadUrl).toContain("/video/upload");
    expect(moment.fields.public_id).toBe("couples/c1/moments/m1/media");
    expect((await json(await sign({ momentId: "m1", type: "photo" }))).fields.public_id).toBe("couples/c1/moments/m1/media");
    expect((await sign({})).status).toBe(400); // still needs something to sign
    // If both are sent, the chat id wins (a moment id can never turn into a chat path or the reverse).
    expect((await json(await sign({ momentId: "m1", messageId: "c9" }))).fields.public_id).toBe("couples/c1/chat/alice/c9");
  });

  it("deletes only a file inside the caller's own chat folder, even if the message is gone or someone else's", async () => {
    expect((await del({ messageId: "p1" })).status).toBe(200);
    const [destroy] = backend.cloudinary();
    expect(destroy.url).toBe("https://api.cloudinary.com/v1_1/demo-cloud/image/destroy");
    expect((destroy.body as Record<string, string>).public_id).toBe("couples/c1/chat/alice/p1");

    backend.set("couples/c1/messages/p2", { authorId: "alice", kind: "photo", mediaPath: "couples/c1/chat/alice/p2" });
    expect((await del({ messageId: "p2" }, "bob")).status).toBe(200); // bob asks to delete alice's message id…
    expect((backend.cloudinary()[1].body as Record<string, string>).public_id).toBe("couples/c1/chat/bob/p2"); // …and can only touch his own folder
    expect(backend.cloudinary()).toHaveLength(2);
  });

  it("refuses odd ids and outsiders when deleting; after unpairing a member can still clean up their own file (like every other kind)", async () => {
    expect((await del({ messageId: "a/b" })).status).toBe(400);
    expect((await del({ messageId: "bad-id" })).status).toBe(400);
    expect((await del({ messageId: 7 })).status).toBe(400);
    expect((await del({ messageId: "p1" }, "mallory")).status).toBe(403);
    expect(backend.cloudinary()).toHaveLength(0);
    pairedCouple(backend, "ended");
    expect((await del({ messageId: "p1" })).status).toBe(200);
    expect((backend.cloudinary()[0].body as Record<string, string>).public_id).toBe("couples/c1/chat/alice/p1");
    expect((await del({ messageId: "p1" }, "mallory")).status).toBe(403);
  });
});

describe("POST /media/delete for album photos", () => {
  const del = async (body: object, uid = "alice") => call(await post("/media/delete", { coupleId: "c1", ...body }, { uid }));

  it("either partner can delete an album photo's media (image resource)", async () => {
    backend.set("couples/c1/albums/a1/photos/p1", { authorId: "alice", mediaPath: "couples/c1/albums/a1/p1" });
    expect((await del({ albumId: "a1", photoId: "p1" }, "bob")).status).toBe(200);
    const [destroy] = backend.cloudinary();
    expect(destroy.url).toBe("https://api.cloudinary.com/v1_1/demo-cloud/image/destroy");
    expect((destroy.body as Record<string, string>).public_id).toBe("couples/c1/albums/a1/p1");
  });

  it("outsiders are refused; a missing photo is a no-op; a path outside the album area is never destroyed", async () => {
    backend.set("couples/c1/albums/a1/photos/p1", { authorId: "alice", mediaPath: "couples/c1/albums/a1/p1" });
    expect((await del({ albumId: "a1", photoId: "p1" }, "mallory")).status).toBe(403);
    expect((await del({ albumId: "a1", photoId: "ghost" })).status).toBe(200);
    backend.set("couples/c1/albums/a1/photos/p2", { authorId: "alice", mediaPath: "couples/OTHER/albums/a1/p2" });
    expect((await del({ albumId: "a1", photoId: "p2" })).status).toBe(403);
    expect(backend.cloudinary()).toHaveLength(0);
  });
});

describe("POST /media/delete", () => {
  const del = async (momentId: string, uid = "alice") => call(await post("/media/delete", { coupleId: "c1", momentId }, { uid }));

  it("lets the author delete their own media, signed with the right resource type", async () => {
    backend.set("couples/c1/moments/m1", { authorId: "alice", type: "video", storagePath: "couples/c1/moments/m1/media" });
    expect((await del("m1")).status).toBe(200);
    const [destroy] = backend.cloudinary();
    expect(destroy.url).toBe("https://api.cloudinary.com/v1_1/demo-cloud/video/destroy");
    const b = destroy.body as Record<string, string>;
    expect(b.public_id).toBe("couples/c1/moments/m1/media");
    expect(b.type).toBe("authenticated");
    expect(b.signature).toBe(await sha1Hex(`invalidate=true&public_id=couples/c1/moments/m1/media&timestamp=${b.timestamp}&type=authenticated` + "super-secret"));
  });

  it("also deletes media from before the switch to private delivery (public `upload` type)", async () => {
    backend.set("couples/c1/moments/m1", { authorId: "alice", type: "photo", storagePath: "couples/c1/moments/m1/media" });
    backend.cloudinaryAnswers = [{ result: "not found" }];
    expect((await del("m1")).status).toBe(200);
    expect(backend.cloudinary().map((c) => (c.body as Record<string, string>).type)).toEqual(["authenticated", "upload"]);
  });

  it("refuses someone else's moment and does nothing for a missing one", async () => {
    backend.set("couples/c1/moments/m1", { authorId: "bob", type: "photo", storagePath: "couples/c1/moments/m1/media" });
    expect((await del("m1")).status).toBe(403);
    expect((await del("ghost")).status).toBe(200);
    expect(backend.cloudinary()).toHaveLength(0);
  });
});
