import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeBackend, ROOT, env } from "./helpers";

let backend: FakeBackend;
beforeEach(() => {
  vi.resetModules();
  backend = new FakeBackend().set("users/bob", { displayName: "Bob" });
  backend.install();
});
afterEach(() => vi.unstubAllGlobals());

const msg = { title: "Hi", body: "There" };
// Imported fresh per test (see beforeEach) so the module-level token cache starts empty.
const send = async () => {
  const { Firestore } = await import("../src/firestore");
  const { notifyUser } = await import("../src/push");
  return notifyUser(env, new Firestore(env), "bob", msg, { type: "tap" });
};
const device = (token: string, day: number) => backend.set(`users/bob/devices/${token}`, { token, updatedAt: new Date(2026, 11, day) });

describe("notifyUser: choosing devices", () => {
  it("sends nothing when the user has no devices", async () => {
    await send();
    expect(backend.pushes()).toHaveLength(0);
  });

  it("exchanges the service-account token once, even on a cold start with parallel reads, and reuses it", async () => {
    device("tok1", 1);
    const exchanges = () => backend.find((c) => c.url.includes("oauth2.googleapis.com")).length;
    await send(); // reads the user and its devices in parallel, then sends
    expect(exchanges()).toBe(1);
    await send();
    expect(exchanges()).toBe(1);
  });

  it("sends the message payload to a device with an access token for the service account", async () => {
    device("tok1", 1);
    await send();
    const [fcm] = backend.find((c) => c.url.includes("fcm.googleapis.com"));
    expect(fcm.url).toBe("https://fcm.googleapis.com/v1/projects/test-proj/messages:send");
    expect(fcm.body).toEqual({
      message: {
        token: "tok1",
        notification: msg,
        data: { type: "tap" },
        android: { priority: "HIGH" },
        apns: { payload: { aps: { sound: "default" } } },
      },
    });
  });

  it("uses only the 5 most recently updated devices", async () => {
    for (let i = 1; i <= 7; i++) device(`tok${i}`, i);
    await send();
    expect(backend.pushes().map((p) => p.token)).toEqual(["tok7", "tok6", "tok5", "tok4", "tok3"]);
  });

  it("caps devices plus legacy tokens at 5 in total", async () => {
    for (let i = 1; i <= 4; i++) device(`tok${i}`, i);
    backend.set("users/bob", { displayName: "Bob", fcmTokens: ["old1", "old2", "old3"] });
    await send();
    expect(backend.pushes()).toHaveLength(5);
    expect(backend.pushes().map((p) => p.token).slice(0, 4)).toEqual(["tok4", "tok3", "tok2", "tok1"]); // devices first
  });

  it("still reaches legacy fcmTokens, without sending twice to a token that also has a device", async () => {
    device("tokNew", 2);
    backend.set("users/bob", { displayName: "Bob", fcmTokens: ["tokOld", "tokNew"] });
    await send();
    expect(backend.pushes().map((p) => p.token).sort()).toEqual(["tokNew", "tokOld"]);
  });
});

describe("notifyUser: pruning dead tokens", () => {
  const unregistered = { status: 404, body: '{"error":{"status":"NOT_FOUND","details":[{"errorCode":"UNREGISTERED"}]}}' };

  it("deletes a device document that FCM says is unregistered, and keeps the others", async () => {
    device("dead", 2);
    device("alive", 1);
    backend.fcm.set("dead", unregistered);
    await send();
    expect(backend.pushes()).toHaveLength(2);
    expect(backend.writes()).toEqual([{ delete: `${ROOT}/users/bob/devices/dead` }]);
  });

  it("removes a dead legacy token from the array instead", async () => {
    backend.set("users/bob", { displayName: "Bob", fcmTokens: ["oldDead"] });
    backend.fcm.set("oldDead", unregistered);
    await send();
    expect(backend.writes()).toEqual([
      {
        transform: {
          document: `${ROOT}/users/bob`,
          fieldTransforms: [{ fieldPath: "fcmTokens", removeAllFromArray: { arrayValue: { values: [{ stringValue: "oldDead" }] } } }],
        },
      },
    ]);
  });

  it("treats a malformed-token 400 as dead", async () => {
    device("bad", 1);
    backend.fcm.set("bad", { status: 400, body: "The registration token is not a valid FCM registration token" });
    await send();
    expect(backend.writes()).toHaveLength(1);
  });

  it("keeps tokens when FCM fails for any other reason", async () => {
    device("a", 3);
    device("b", 2);
    device("c", 1);
    backend.fcm.set("a", { status: 500, body: "internal" });
    backend.fcm.set("b", { status: 429, body: "quota" });
    backend.fcm.set("c", { status: 400, body: '{"error":"INVALID_ARGUMENT: message too big"}' });
    await send();
    expect(backend.writes()).toHaveLength(0);
  });

  it("logs a push FCM refuses (e.g. a reserved data key), without the device token", async () => {
    device("secret-token", 1);
    const log = vi.spyOn(console, "error").mockImplementation(() => {});
    const { Firestore } = await import("../src/firestore");
    const { notifyUser } = await import("../src/push");
    await notifyUser(env, new Firestore(env), "bob", msg, { type: "doodle", from: "Alice" }, { dataOnlyOnAndroid: true });
    expect(log).toHaveBeenCalledTimes(1);
    expect(String(log.mock.calls[0][0])).toContain('"doodle" push: 400');
    expect(String(log.mock.calls[0][0])).not.toContain("secret-token");
    expect(backend.writes()).toHaveLength(0); // the token is fine; the message was wrong
    log.mockRestore();
  });
});

describe("googleAccessToken", () => {
  const exchanges = () => backend.find((c) => c.url.includes("oauth2.googleapis.com")).length;

  it("shares one exchange between callers that arrive together", async () => {
    const { googleAccessToken } = await import("../src/google");
    const tokens = await Promise.all(Array.from({ length: 6 }, () => googleAccessToken(env)));
    expect(new Set(tokens)).toEqual(new Set(["access-token"]));
    expect(exchanges()).toBe(1);
  });

  it("does not cache a failure: every waiter sees it once, and the next call retries", async () => {
    const { googleAccessToken } = await import("../src/google");
    backend.oauthFailures = 1;
    const results = await Promise.allSettled([googleAccessToken(env), googleAccessToken(env)]);
    expect(results.map((r) => r.status)).toEqual(["rejected", "rejected"]);
    expect(exchanges()).toBe(1);
    expect(await googleAccessToken(env)).toBe("access-token");
    expect(exchanges()).toBe(2);
  });

  it("fetches a new token once the cached one is about to expire", async () => {
    const { googleAccessToken } = await import("../src/google");
    vi.useFakeTimers({ toFake: ["Date"] });
    try {
      await googleAccessToken(env);
      vi.setSystemTime(Date.now() + 3600_000 - 30_000); // inside the 60 s safety margin
      await googleAccessToken(env);
      expect(exchanges()).toBe(2);
    } finally {
      vi.useRealTimers();
    }
  });
});
