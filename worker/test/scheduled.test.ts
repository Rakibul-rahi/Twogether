import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeBackend, ROOT, env, type Row } from "./helpers";

let backend: FakeBackend;
let worker: ExportedHandler<typeof env>;

beforeEach(async () => {
  vi.resetModules();
  backend = new FakeBackend();
  backend.install();
  worker = (await import("../src/index")).default as ExportedHandler<typeof env>;
});
afterEach(() => vi.unstubAllGlobals());

/** Runs the cron handler and waits for the work it hands to waitUntil. */
async function runCron() {
  const pending: Promise<unknown>[] = [];
  await worker.scheduled!({} as ScheduledController, env, { waitUntil: (p: Promise<unknown>) => pending.push(p) } as unknown as ExecutionContext);
  await Promise.all(pending);
}

/** "letters" / "couples" / "devices" for collection queries; "descendants" for the purge's all-documents-below query. */
const kinds = (q: any): string => q.from[0].collectionId ?? "descendants";

describe("cron: unlock due letters", () => {
  const letter: Row = {
    path: "couples/c1/letters/L1",
    fields: { recipientId: "bob", authorId: "alice", title: "Open on our day", status: "sealed", unlockType: "date", unlockAt: new Date("2026-12-01T00:00:00Z") },
  };

  it("asks for sealed date letters whose time has come, in small batches", async () => {
    let letterQuery: any;
    backend.queryRows = (_parent, q) => {
      if (kinds(q) === "letters") letterQuery = q;
      return [];
    };
    await runCron();
    expect(letterQuery.from).toEqual([{ collectionId: "letters", allDescendants: true }]);
    expect(letterQuery.limit).toBe(8);
    const filters = letterQuery.where.compositeFilter.filters.map((f: any) => [f.fieldFilter.field.fieldPath, f.fieldFilter.op]);
    expect(filters).toEqual([["status", "EQUAL"], ["unlockType", "EQUAL"], ["unlockAt", "LESS_THAN_OR_EQUAL"]]);
  });

  it("marks the letter unlocked with a server timestamp and tells the recipient", async () => {
    backend.set("users/bob/devices/tokB", { token: "tokB", updatedAt: new Date("2026-12-01T00:00:00Z") });
    backend.queryRows = (parent, q) => (kinds(q) === "letters" ? [letter] : kinds(q) === "devices" ? [{ path: "users/bob/devices/tokB", fields: { token: "tokB" } }] : []);
    await runCron();
    expect(backend.writes()).toContainEqual({
      update: { name: `${ROOT}/couples/c1/letters/L1`, fields: { status: { stringValue: "unlocked" } } },
      updateMask: { fieldPaths: ["status"] },
      updateTransforms: [{ fieldPath: "unlockedAt", setToServerValue: "REQUEST_TIME" }],
    });
    expect(backend.pushes()).toEqual([
      expect.objectContaining({
        token: "tokB",
        notification: { title: "A letter just unlocked 💌", body: '"Open on our day" is ready to open' },
        data: { type: "letter", letterId: "L1" },
      }),
    ]);
  });
});

describe("cron: purge ended couples", () => {
  const ended: Row = { path: "couples/c9", fields: { status: "ended", purgeAfter: new Date("2026-11-01T00:00:00Z") } };

  it("only looks at ended couples past their purge date, a couple at a time", async () => {
    let q: any;
    backend.queryRows = (_p, query) => {
      if (kinds(query) === "couples") q = query;
      return [];
    };
    await runCron();
    expect(q.limit).toBe(2);
    expect(q.where.compositeFilter.filters.map((f: any) => [f.fieldFilter.field.fieldPath, f.fieldFilter.op])).toEqual([
      ["status", "EQUAL"],
      ["purgeAfter", "LESS_THAN_OR_EQUAL"],
    ]);
  });

  it("deletes the couple's media, then every document below it, and the couple last", async () => {
    let descendantPages = 0;
    backend.queryRows = (parent, q) => {
      if (kinds(q) === "couples") return [ended];
      if (kinds(q) === "descendants") {
        expect(parent).toBe("couples/c9");
        return descendantPages++ === 0
          ? [{ path: "couples/c9/moments/m1", fields: {} }, { path: "couples/c9/questions/d/answers/alice", fields: {} }]
          : [];
      }
      return [];
    };
    await runCron();

    // Cloudinary: both resource types, scoped to this couple only.
    const prefixes = backend.cloudinary().map((c) => c.url);
    expect(prefixes).toEqual([
      "https://api.cloudinary.com/v1_1/demo-cloud/resources/image/upload?prefix=couples%2Fc9%2F",
      "https://api.cloudinary.com/v1_1/demo-cloud/resources/image/authenticated?prefix=couples%2Fc9%2F",
      "https://api.cloudinary.com/v1_1/demo-cloud/resources/video/upload?prefix=couples%2Fc9%2F",
      "https://api.cloudinary.com/v1_1/demo-cloud/resources/video/authenticated?prefix=couples%2Fc9%2F",
    ]);
    expect(backend.cloudinary().every((c) => c.method === "DELETE")).toBe(true);

    // Firestore: children first, couple document last.
    expect(backend.writes()).toEqual([
      { delete: `${ROOT}/couples/c9/moments/m1` },
      { delete: `${ROOT}/couples/c9/questions/d/answers/alice` },
      { delete: `${ROOT}/couples/c9` },
    ]);
  });

  it("does nothing when no couple is due", async () => {
    await runCron();
    expect(backend.cloudinary()).toHaveLength(0);
    expect(backend.writes()).toHaveLength(0);
  });

  it("also deletes the couple's invites and their sealed letters, before the couple itself", async () => {
    let inviteQuery: any;
    backend.queryRows = (_parent, q) => {
      if (kinds(q) === "couples") return [ended];
      if (kinds(q) === "invites") {
        inviteQuery = q;
        return [{ path: "invites/ABC234", fields: { coupleId: "c9" } }];
      }
      return [];
    };
    await runCron();
    expect(inviteQuery.where.fieldFilter).toEqual({ field: { fieldPath: "coupleId" }, op: "EQUAL", value: { stringValue: "c9" } });
    expect(backend.writes()).toEqual([
      { delete: `${ROOT}/invites/ABC234/sealed/letter` },
      { delete: `${ROOT}/invites/ABC234` },
      { delete: `${ROOT}/couples/c9` },
    ]);
  });
});
