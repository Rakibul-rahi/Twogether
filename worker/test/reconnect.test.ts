import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeBackend, ROOT, env, idToken, post, type Row } from "./helpers";

let backend: FakeBackend;
let worker: ExportedHandler<typeof env>;

const future = (days: number) => new Date(Date.now() + days * 86400_000);
const past = (days: number) => new Date(Date.now() - days * 86400_000);

/** alice enters a code made by bob; they used to be a couple that bob ended 3 days ago. */
function scene(over: { couples?: Row[]; invite?: Record<string, unknown> | null; alice?: Record<string, unknown>; bob?: Record<string, unknown> } = {}) {
  backend = new FakeBackend()
    .set("users/alice", over.alice ?? { displayName: "Alice" })
    .set("users/bob", over.bob ?? { displayName: "Bob", inviteCode: "ABC234", inviteExpiresAt: future(1) });
  if (over.invite !== null) backend.set("invites/ABC234", over.invite ?? { inviterUid: "bob", expiresAt: future(1), hasLetter: false });
  const couples = over.couples ?? [endedCouple("old1", ["bob", "alice"])];
  backend.queryRows = (_parent, q) => (q.from[0].collectionId === "couples" ? couples : []);
  backend.install();
}

const endedCouple = (id: string, members: string[], extra: Record<string, unknown> = {}): Row => ({
  path: `couples/${id}`,
  fields: { members, status: "ended", endedBy: "bob", endedAt: past(3), purgeAfter: future(27), ...extra },
});

beforeEach(async () => {
  vi.resetModules();
  worker = (await import("../src/index")).default as ExportedHandler<typeof env>;
});
afterEach(() => vi.unstubAllGlobals());

const reconnect = async (code: unknown = "ABC234", uid = "alice") => {
  const res = await worker.fetch!((await post("/couple/reconnect", { code }, { uid })) as any, env, {} as ExecutionContext);
  return { status: res.status, json: (await res.json()) as Record<string, any> };
};

describe("POST /couple/reconnect: when the same two people connect again", () => {
  it("re-opens their old couple, in one atomic commit with the documents guarded against concurrent changes", async () => {
    scene();
    const { status, json } = await reconnect();
    expect(status).toBe(200);
    expect(json).toEqual({ reconnected: true, coupleId: "old1" });

    const [commit, ...more] = backend.commits();
    expect(more).toHaveLength(0); // exactly one commit, so all four writes succeed or none
    expect(commit).toHaveLength(4);
    const guard = { updateTime: "2026-12-01T00:00:00.000000Z" };

    // The couple is active again and the unpair bookkeeping is dropped (in the mask, absent from the fields).
    expect(commit[0]).toEqual({
      update: { name: `${ROOT}/couples/old1`, fields: { status: { stringValue: "active" } } },
      updateMask: { fieldPaths: ["status", "endedBy", "endedAt", "purgeAfter"] },
      currentDocument: guard,
    });
    // Both people point at it again and their invite fields are cleared.
    for (const [i, uid] of [[1, "alice"], [2, "bob"]] as const) {
      expect(commit[i]).toEqual({
        update: { name: `${ROOT}/users/${uid}`, fields: { coupleId: { stringValue: "old1" } } },
        updateMask: { fieldPaths: ["coupleId", "inviteCode", "inviteExpiresAt", "inviteHasLetter"] },
        currentDocument: guard,
      });
    }
    // The code is marked used, so it cannot be used again.
    expect(commit[3]).toEqual({
      update: { name: `${ROOT}/invites/ABC234`, fields: { usedBy: { stringValue: "alice" }, coupleId: { stringValue: "old1" } } },
      updateMask: { fieldPaths: ["usedBy", "coupleId"] },
      updateTransforms: [{ fieldPath: "usedAt", setToServerValue: "REQUEST_TIME" }],
      currentDocument: guard,
    });
  });

  it("refuses someone whose email is not confirmed, and changes nothing", async () => {
    scene();
    const token = await idToken("alice", { emailVerified: false });
    const res = await worker.fetch!((await post("/couple/reconnect", { code: "ABC234" }, { token })) as any, env, {} as ExecutionContext);
    expect(res.status).toBe(403);
    expect(backend.commits()).toHaveLength(0);
  });

  it("works whichever of the two ended it or was the inviter", async () => {
    scene({ couples: [endedCouple("old1", ["alice", "bob"], { endedBy: "alice" })] });
    expect((await reconnect()).json.reconnected).toBe(true);
  });

  it("picks the most recently ended of several matching couples", async () => {
    scene({ couples: [endedCouple("older", ["alice", "bob"], { endedAt: past(20) }), endedCouple("newest", ["bob", "alice"], { endedAt: past(1) }), endedCouple("middle", ["alice", "bob"], { endedAt: past(9) })] });
    expect((await reconnect()).json.coupleId).toBe("newest");
  });

  it("does nothing, and the app then pairs normally, when there is nothing to restore", async () => {
    const cases: Record<string, Parameters<typeof scene>[0]> = {
      "no previous couple": { couples: [] },
      "the grace period is over": { couples: [endedCouple("old1", ["bob", "alice"], { purgeAfter: past(1) })] },
      "the previous couple was with someone else": { couples: [endedCouple("old1", ["alice", "carol"])] },
      "the previous couple is still active": { couples: [endedCouple("old1", ["bob", "alice"], { status: "active" })] },
      "the couple is not a pair": { couples: [endedCouple("old1", ["bob", "alice", "carol"])] },
      "the code does not exist": { invite: null },
      "the code was already used": { invite: { inviterUid: "bob", expiresAt: future(1), usedBy: "someone" } },
      "the code expired": { invite: { inviterUid: "bob", expiresAt: past(1) } },
      "the code is the caller's own": { invite: { inviterUid: "alice", expiresAt: future(1) } },
      "the caller is already paired": { alice: { displayName: "Alice", coupleId: "other" } },
      "the code's owner is already paired": { bob: { displayName: "Bob", coupleId: "other" } },
    };
    for (const [name, over] of Object.entries(cases)) {
      scene(over);
      const { status, json } = await reconnect();
      expect({ name, status, reconnected: json.reconnected }).toEqual({ name, status: 200, reconnected: false });
      expect(backend.writes(), name).toHaveLength(0);
    }
  });

  it("never restores someone else's space: the caller must be one of the two members", async () => {
    // bob and carol were a couple; alice enters bob's code. Her own query only returns couples she is in.
    scene({ couples: [] });
    expect((await reconnect()).json.reconnected).toBe(false);
    // Even if a query returned a foreign couple, membership of BOTH people is re-checked from the document.
    scene({ couples: [endedCouple("bobAndCarol", ["bob", "carol"])] });
    expect((await reconnect()).json.reconnected).toBe(false);
    expect(backend.writes()).toHaveLength(0);
  });

  it("treats malformed codes as 'nothing to restore' so the app shows its usual message", async () => {
    scene();
    for (const code of ["abc234", "ABC23", "ABC2345", "ABC10O", "../x", ""]) {
      const { status, json } = await reconnect(code);
      expect({ code, status, reconnected: json.reconnected }).toEqual({ code, status: 200, reconnected: false });
    }
    expect((await reconnect(null)).json.reconnected).toBe(false);
    expect((await reconnect(12345)).json.reconnected).toBe(false);
    expect(backend.calls.filter((c) => c.url.includes("/invites/"))).toHaveLength(0); // never even looked anything up
  });

  it("needs a signed-in user, and not a coupleId", async () => {
    scene();
    const res = await worker.fetch!((await post("/couple/reconnect", { code: "ABC234" }, { token: null })) as any, env, {} as ExecutionContext);
    expect(res.status).toBe(401);
    expect(backend.writes()).toHaveLength(0);
  });

  it("fails cleanly, as a generic server error, if a document changed in the meantime (the commit is refused)", async () => {
    scene();
    backend.commitError = 409;
    const { status, json } = await reconnect();
    expect(status).toBe(500);
    expect(json).toEqual({ error: "Internal error" });
  });
});
