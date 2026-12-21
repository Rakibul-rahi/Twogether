import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeBackend, PROJECT, ROOT, env, idToken, post, type Row } from "./helpers";

let backend: FakeBackend;
let worker: ExportedHandler<typeof env>;

const AUTH_DELETE = `https://identitytoolkit.googleapis.com/v1/projects/${PROJECT}/accounts:delete`;
const nowSec = () => Math.floor(Date.now() / 1000);
const future = (days: number) => new Date(Date.now() + days * 86400_000);

/**
 * alice (in active couple c1 with bob) deletes her account. She has two devices, one unused invite with a
 * sealed letter and a profile photo.
 */
function scene(over: { couples?: Row[]; bob?: Record<string, unknown>; alice?: Record<string, unknown> | null } = {}) {
  backend = new FakeBackend()
    .set("users/bob", over.bob ?? { displayName: "Bob", coupleId: "c1" })
    .set("users/bob/devices/tokB", { token: "tokB", updatedAt: new Date("2026-12-01T00:00:00Z") });
  if (over.alice !== null) backend.set("users/alice", over.alice ?? { displayName: "Alice Smith", coupleId: "c1" });
  const couples = over.couples ?? [{ path: "couples/c1", fields: { members: ["alice", "bob"], status: "active" } }];
  backend.queryRows = (parent, q) => {
    const kind = q.from[0].collectionId;
    if (kind === "couples") return couples;
    if (kind === "invites") return [{ path: "invites/ABC234", fields: { inviterUid: "alice" } }];
    if (kind === "devices" && parent === "users/alice") {
      return [{ path: "users/alice/devices/tokA1", fields: {} }, { path: "users/alice/devices/tokA2", fields: {} }];
    }
    if (kind === "devices" && parent === "users/bob") {
      return [{ path: "users/bob/devices/tokB", fields: { token: "tokB", updatedAt: new Date("2026-12-01T00:00:00Z") } }];
    }
    return [];
  };
  backend.install();
}

beforeEach(async () => {
  vi.resetModules();
  worker = (await import("../src/index")).default as ExportedHandler<typeof env>;
});
afterEach(() => vi.unstubAllGlobals());

async function del(opts: { authTime?: number | null } = {}) {
  const token = await idToken("alice", { authTime: opts.authTime === undefined ? nowSec() - 30 : opts.authTime });
  const res = await worker.fetch!((await post("/account/delete", {}, { token })) as any, env, {} as ExecutionContext);
  return { status: res.status, json: (await res.json()) as Record<string, unknown> };
}

describe("POST /account/delete", () => {
  it("ends the couple for both, tells the partner, deletes the person's data and, last, their sign-in account", async () => {
    scene();
    const { status, json } = await del();
    expect(status).toBe(200);
    expect(json).toEqual({ ok: true });

    // The couple ends exactly like an unpair, due for purging now, and bob is unpaired in the same commit.
    const [commit, ...more] = backend.commits();
    expect(more).toHaveLength(0);
    expect(commit[0].update.name).toBe(`${ROOT}/couples/c1`);
    expect(commit[0].update.fields.status).toEqual({ stringValue: "ended" });
    expect(commit[0].update.fields.endedBy).toEqual({ stringValue: "alice" });
    const purgeAfter = new Date(commit[0].update.fields.purgeAfter.timestampValue).getTime();
    expect(Math.abs(purgeAfter - Date.now())).toBeLessThan(60_000);
    expect(commit[0].updateMask.fieldPaths).toEqual(["status", "endedBy", "purgeAfter"]);
    expect(commit[0].updateTransforms).toEqual([{ fieldPath: "endedAt", setToServerValue: "REQUEST_TIME" }]);
    expect(commit[1]).toEqual({ update: { name: `${ROOT}/users/bob`, fields: {} }, updateMask: { fieldPaths: ["coupleId"] } });

    // Bob hears about it, by first name, and the tap opens the app's home.
    const [push, ...morePushes] = backend.pushes();
    expect(morePushes).toHaveLength(0);
    expect(push.token).toBe("tokB");
    expect(push.notification).toEqual({ title: "Your shared space was closed", body: "Alice deleted their account." });
    expect(push.data).toEqual({ type: "account_closed" });

    // Invites (with the sealed letter), devices and the profile document are deleted.
    const deletes = backend.writes().filter((w) => w.delete).map((w) => w.delete);
    expect(deletes).toEqual([
      `${ROOT}/invites/ABC234/sealed/letter`,
      `${ROOT}/invites/ABC234`,
      `${ROOT}/users/alice/devices/tokA1`,
      `${ROOT}/users/alice/devices/tokA2`,
      `${ROOT}/users/alice`,
    ]);

    // Profile photos: only alice's own folder, both resource types.
    expect(backend.cloudinary().map((c) => c.url)).toEqual([
      "https://api.cloudinary.com/v1_1/demo-cloud/resources/image/upload?prefix=users%2Falice%2F",
      "https://api.cloudinary.com/v1_1/demo-cloud/resources/image/authenticated?prefix=users%2Falice%2F",
      "https://api.cloudinary.com/v1_1/demo-cloud/resources/video/upload?prefix=users%2Falice%2F",
      "https://api.cloudinary.com/v1_1/demo-cloud/resources/video/authenticated?prefix=users%2Falice%2F",
    ]);

    // The sign-in account goes last, so a failure before it leaves an account that can try again.
    const last = backend.calls[backend.calls.length - 1];
    expect(last.url).toBe(AUTH_DELETE);
    expect(last.body).toEqual({ localId: "alice" });
  });

  it("refuses unless the password was typed in the last five minutes, and touches nothing", async () => {
    for (const authTime of [nowSec() - 6 * 60, null]) {
      scene();
      const { status } = await del({ authTime });
      expect(status).toBe(401);
      expect(backend.writes()).toHaveLength(0);
      expect(backend.cloudinary()).toHaveLength(0);
      expect(backend.find((c) => c.url === AUTH_DELETE)).toHaveLength(0);
    }
  });

  it("brings forward the purge of a couple that already ended, without a push", async () => {
    scene({ couples: [{ path: "couples/old", fields: { members: ["bob", "alice"], status: "ended", purgeAfter: future(20) } }], alice: { displayName: "Alice" } });
    expect((await del()).status).toBe(200);
    expect(backend.commits()).toHaveLength(0);
    expect(backend.pushes()).toHaveLength(0);
    const update = backend.writes().find((w) => w.update);
    expect(update.update.name).toBe(`${ROOT}/couples/old`);
    expect(update.updateMask).toEqual({ fieldPaths: ["purgeAfter"] });
    expect(new Date(update.update.fields.purgeAfter.timestampValue).getTime()).toBeLessThanOrEqual(Date.now());
  });

  it("leaves the partner's profile alone when they already point at another couple", async () => {
    scene({ bob: { displayName: "Bob", coupleId: "c2" } });
    expect((await del()).status).toBe(200);
    const [commit] = backend.commits();
    expect(commit).toHaveLength(1);
    expect(commit[0].update.name).toBe(`${ROOT}/couples/c1`);
  });

  it("ignores a couple the query returned that the person is not actually in", async () => {
    scene({ couples: [{ path: "couples/zz", fields: { members: ["carol", "dan"], status: "active" } }] });
    expect((await del()).status).toBe(200);
    expect(backend.commits()).toHaveLength(0);
    expect(backend.pushes()).toHaveLength(0);
  });

  it("can be repeated after a failure part-way: no profile left, sign-in account already gone", async () => {
    scene({ couples: [], alice: null });
    backend.authDelete = { status: 400, body: '{"error":{"message":"USER_NOT_FOUND"}}' };
    expect((await del()).status).toBe(200);
    expect(backend.writes().some((w) => w.delete === `${ROOT}/users/alice`)).toBe(false);
  });

  it("fails (500) when the sign-in account can't be deleted, so the app can offer to try again", async () => {
    scene();
    backend.authDelete = { status: 403, body: '{"error":{"message":"PERMISSION_DENIED"}}' };
    vi.spyOn(console, "error").mockImplementation(() => {});
    expect((await del()).status).toBe(500);
  });
});
