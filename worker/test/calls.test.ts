import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { FakeBackend, ROOT, env, pairedCouple, post, type Row } from "./helpers";

let backend: FakeBackend;
let worker: ExportedHandler<typeof env>;

beforeEach(async () => {
  vi.resetModules();
  backend = pairedCouple(new FakeBackend());
  backend.install();
  worker = (await import("../src/index")).default as ExportedHandler<typeof env>;
});
afterEach(() => vi.unstubAllGlobals());

const ACCOUNT = "0123456789abcdef0123456789abcdef";
const turnEnv = {
  ...env, TURN_KEY_ID: "key-1", TURN_KEY_API_TOKEN: "turn-secret",
  CF_ACCOUNT_ID: ACCOUNT, CF_ANALYTICS_API_TOKEN: "analytics-secret",
};
const call = (req: Request, e = env) => worker.fetch!(req as any, e, {} as ExecutionContext);
const json = async (res: Response) => (await res.json()) as Record<string, any>;
const ago = (ms: number) => new Date(Date.now() - ms);
const K = "couples/c1/calls/k1";

/** Call k1 from alice to bob, ringing, created just now (override any field). */
function seedCall(over: Record<string, unknown> = {}, path = K) {
  backend.set(path, { callerId: "alice", calleeId: "bob", type: "video", status: "ringing", offer: "v=0", createdAt: ago(1000), ...over });
}

/** Answers runQuery: the given calls for "calls" queries, each user's devices otherwise. */
function rows(calls: Row[], onCallsQuery?: (parent: string, q: any) => void) {
  backend.queryRows = (parent, q) => {
    if (q.from[0].collectionId === "calls") {
      onCallsQuery?.(parent, q);
      return calls;
    }
    const prefix = `${parent}/devices/`;
    return [...backend.docs.entries()].filter(([p]) => p.startsWith(prefix)).map(([path, fields]) => ({ path, fields }));
  };
}

describe("POST /calls/ice-servers", () => {
  it("returns Cloudflare's ICE servers with short-lived TURN credentials, asked for with the secret key", async () => {
    const res = await call(await post("/calls/ice-servers", { coupleId: "c1" }), turnEnv);
    expect(res.status).toBe(200);
    const body = await json(res);
    expect(body.relay).toBe(true);
    expect(body.iceServers).toEqual((backend.turn.body as any).iceServers);
    const [req] = backend.find((c) => c.url.includes("rtc.live.cloudflare.com"));
    expect(req.url).toBe("https://rtc.live.cloudflare.com/v1/turn/keys/key-1/credentials/generate-ice-servers");
    expect(req.method).toBe("POST");
    expect(req.body).toEqual({ ttl: 4 * 3600 });
  });

  it("sends the TURN token only to Cloudflare, as a bearer token", async () => {
    let auth = "";
    const original = globalThis.fetch;
    vi.stubGlobal("fetch", (input: RequestInfo | URL, init?: RequestInit) => {
      if (String(input).includes("rtc.live.cloudflare.com")) auth = String((init?.headers as Record<string, string>).Authorization);
      return original(input, init);
    });
    await call(await post("/calls/ice-servers", { coupleId: "c1" }), turnEnv);
    expect(auth).toBe("Bearer turn-secret");
  });

  it("falls back to STUN only when no TURN key is configured", async () => {
    const body = await json(await call(await post("/calls/ice-servers", { coupleId: "c1" })));
    expect(body.relay).toBe(false);
    expect(body.iceServers[0].urls[0]).toMatch(/^stun:/);
    expect(backend.find((c) => c.url.includes("rtc.live.cloudflare.com"))).toHaveLength(0);
  });

  it("answers 502 when Cloudflare refuses or answers without servers", async () => {
    backend.turn = { status: 401, body: { error: "bad key" } };
    expect((await call(await post("/calls/ice-servers", { coupleId: "c1" }), turnEnv)).status).toBe(502);
    backend.turn = { status: 201, body: { iceServers: [] } };
    expect((await call(await post("/calls/ice-servers", { coupleId: "c1" }), turnEnv)).status).toBe(502);
  });

  it("is only for members of an active couple", async () => {
    expect((await call(await post("/calls/ice-servers", { coupleId: "c1" }, { uid: "carol" }), turnEnv)).status).toBe(403);
    backend.set("couples/c1", { members: ["alice", "bob"], status: "ended" });
    expect((await call(await post("/calls/ice-servers", { coupleId: "c1" }), turnEnv)).status).toBe(403);
    expect(backend.find((c) => c.url.includes("rtc.live.cloudflare.com"))).toHaveLength(0);
  });
});

describe("the Metered relay (Open Relay)", () => {
  const meteredEnv = { ...env, METERED_APP_NAME: "couple-dev", METERED_API_KEY: "key_ABCDEFGH12345" } as typeof env;
  const ice = async (e: typeof env = meteredEnv, uid = "alice") => call(await post("/calls/ice-servers", { coupleId: "c1" }, { uid }), e);
  const meteredCalls = () => backend.find((c) => c.url.includes(".metered.live"));

  it("asks Metered once with the app name and key, and hands its servers to the phones as they are", async () => {
    const res = await ice();
    expect(res.status).toBe(200);
    const body = await json(res);
    expect(body.relay).toBe(true);
    expect(body.iceServers).toEqual(backend.metered.body);
    expect(meteredCalls()).toHaveLength(1);
    expect(meteredCalls()[0].url).toBe("https://couple-dev.metered.live/api/v1/turn/credentials?apiKey=key_ABCDEFGH12345");
  });

  it("can ask for a region", async () => {
    await ice({ ...meteredEnv, METERED_REGION: "asia" } as any);
    expect(meteredCalls()[0].url).toContain("&region=asia");
  });

  it("is used before the fixed-login relay and Cloudflare", async () => {
    const body = await json(await ice({
      ...meteredEnv, TURN_STATIC_URL: "turn:free.example.com:3478", TURN_STATIC_USERNAME: "u", TURN_STATIC_PASSWORD: "p",
      TURN_KEY_ID: "k", TURN_KEY_API_TOKEN: "t",
    } as any));
    expect(JSON.stringify(body)).not.toContain("free.example.com");
    expect(backend.find((c) => c.url.includes("rtc.live.cloudflare.com"))).toHaveLength(0);
  });

  it("reuses its answer for ten minutes, then asks again", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    try {
      await ice();
      await ice();
      expect(meteredCalls()).toHaveLength(1);
      vi.setSystemTime(Date.now() + 10 * 60_000 + 1);
      await ice();
      expect(meteredCalls()).toHaveLength(2);
    } finally {
      vi.useRealTimers();
    }
  });

  it("falls back to the fixed-login relay, then to STUN only, when Metered doesn't answer properly", async () => {
    const log = vi.spyOn(console, "error").mockImplementation(() => {});
    const fixed = { ...meteredEnv, TURN_STATIC_URL: "turn:free.example.com:3478", TURN_STATIC_USERNAME: "u", TURN_STATIC_PASSWORD: "p" } as any;
    for (const answer of [
      { status: 401, body: { error: "Invalid API Key" } },
      { status: 500, body: {} },
      // An error status never counts, even with a plausible list in it.
      { status: 503, body: [{ urls: "turn:x.example.com:80", username: "u", credential: "c" }] },
      { status: 200, body: { iceServers: [] } },
      { status: 200, body: [] },
      { status: 200, body: [{ urls: "stun:x.example.com:80" }] }, // no relay in it
      { status: 200, body: [{ urls: "turn:x.example.com:80" }] }, // a relay without a login
      { status: 200, body: "nope" },
    ]) {
      vi.resetModules();
      worker = (await import("../src/index")).default as ExportedHandler<typeof env>;
      backend.metered = answer;
      const viaFixed = await json(await ice(fixed));
      expect(viaFixed.iceServers[1].urls[0], JSON.stringify(answer)).toContain("free.example.com");
      const stunOnly = await json(await ice(meteredEnv));
      expect(stunOnly.relay, JSON.stringify(answer)).toBe(false);
    }
    expect(log).toHaveBeenCalled();
    log.mockRestore();
  });

  it("is ignored when badly set up, and the log names the setting, never the key", async () => {
    const log = vi.spyOn(console, "error").mockImplementation(() => {});
    for (const [over, mentions] of [
      [{ METERED_APP_NAME: undefined }, "APP_NAME"],
      [{ METERED_APP_NAME: "my app.metered.live" }, "APP_NAME"],
      [{ METERED_API_KEY: undefined }, "API_KEY"],
      [{ METERED_API_KEY: "short" }, "API_KEY"],
      [{ METERED_REGION: "Asia West!" }, "REGION"],
    ] as [Record<string, unknown>, string][]) {
      log.mockClear();
      backend.calls = [];
      const body = await json(await ice({ ...meteredEnv, ...over } as any));
      expect(body.relay, JSON.stringify(over)).toBe(false);
      expect(meteredCalls()).toHaveLength(0);
      const line = String(log.mock.calls[0]?.[0]);
      expect(line, JSON.stringify(over)).toContain(mentions);
      expect(line).not.toContain("key_ABCDEFGH12345");
    }
    log.mockRestore();
  });

  it("is only for members of an active couple", async () => {
    expect((await ice(meteredEnv, "carol")).status).toBe(403);
    backend.set("couples/c1", { members: ["alice", "bob"], status: "ended" });
    expect((await ice()).status).toBe(403);
    expect(meteredCalls()).toHaveLength(0);
  });
});

describe("a relay with a fixed login (ExpressTURN)", () => {
  const fixedEnv = {
    ...env, TURN_STATIC_URL: "turn:free.example.com:3478",
    TURN_STATIC_USERNAME: "user-1", TURN_STATIC_PASSWORD: "pass-1",
  } as typeof env;
  const ice = async (e: typeof env = fixedEnv, uid = "alice") => call(await post("/calls/ice-servers", { coupleId: "c1" }, { uid }), e);
  const outside = () => backend.find((c) => c.url.includes("cloudflare.com"));

  it("hands out STUN plus the relay over both transports, without asking anyone", async () => {
    const body = await json(await ice());
    expect(body.relay).toBe(true);
    expect(body.iceServers).toHaveLength(2);
    expect(body.iceServers[0].urls[0]).toMatch(/^stun:/);
    expect(body.iceServers[1]).toEqual({
      urls: ["turn:free.example.com:3478?transport=udp", "turn:free.example.com:3478?transport=tcp"],
      username: "user-1",
      credential: "pass-1",
    });
    expect(outside()).toHaveLength(0);
  });

  it("is used instead of Cloudflare when both are set", async () => {
    await ice({ ...turnEnv, ...fixedEnv, TURN_KEY_ID: "key-1", TURN_KEY_API_TOKEN: "t" } as any);
    expect(outside()).toHaveLength(0);
  });

  it("trims pasted spaces and accepts turns:", async () => {
    const body = await json(await ice({ ...fixedEnv, TURN_STATIC_URL: " turns:free.example.com:5349\n", TURN_STATIC_USERNAME: "user-1\n" } as any));
    expect(body.iceServers[1].urls[0]).toBe("turns:free.example.com:5349?transport=udp");
    expect(body.iceServers[1].username).toBe("user-1");
  });

  it("accepts the address the way people paste it", async () => {
    const urls = async (url: string) => (await json(await ice({ ...fixedEnv, TURN_STATIC_URL: url } as any))).iceServers[1]?.urls[0];
    expect(await urls("turn:relay1.example.com:3478?transport=udp")).toBe("turn:relay1.example.com:3478?transport=udp");
    expect(await urls("turn://relay1.example.com:3478")).toBe("turn:relay1.example.com:3478?transport=udp");
    expect(await urls("relay1.example.com:3478")).toBe("turn:relay1.example.com:3478?transport=udp");
    expect(await urls("TURN:Relay1.Example.com:80/")).toBe("turn:Relay1.Example.com:80?transport=udp");
    expect(await urls("turn:relay1.example.com")).toBe("turn:relay1.example.com:3478?transport=udp");
    expect(await urls("turns:relay1.example.com")).toBe("turns:relay1.example.com:5349?transport=udp");
  });

  it("is ignored (STUN only) when incomplete or malformed, and the log names the setting, not its value", async () => {
    const log = vi.spyOn(console, "error").mockImplementation(() => {});
    for (const [over, mentions] of [
      [{ TURN_STATIC_PASSWORD: undefined }, "PASSWORD"],
      [{ TURN_STATIC_USERNAME: "  " }, "USERNAME"],
      [{ TURN_STATIC_URL: undefined }, "URL"],
      [{ TURN_STATIC_URL: "stun:free.example.com:3478" }, "URL"],
      [{ TURN_STATIC_URL: "hello" }, "URL"],
      [{ TURN_STATIC_URL: "turn:" }, "URL"],
      [{ TURN_STATIC_URL: "turn:free example.com:3478" }, "URL"],
      [{ TURN_STATIC_URL: "https://free.example.com:3478" }, "URL"],
    ] as [Record<string, unknown>, string][]) {
      log.mockClear();
      const body = await json(await ice({ ...fixedEnv, ...over } as any));
      expect(body.relay, JSON.stringify(over)).toBe(false);
      expect(JSON.stringify(body)).not.toContain("pass-1");
      const line = String(log.mock.calls[0]?.[0]);
      expect(line, JSON.stringify(over)).toContain(mentions);
      expect(line).not.toContain("pass-1");
      expect(line).not.toContain("user-1");
    }
    log.mockRestore();
  });

  it("is only for members of an active couple", async () => {
    expect((await ice(fixedEnv, "carol")).status).toBe(403);
    backend.set("couples/c1", { members: ["alice", "bob"], status: "ended" });
    expect((await ice()).status).toBe(403);
  });
});

describe("the relay usage limit", () => {
  const ice = async (e: typeof env = turnEnv) => json(await call(await post("/calls/ice-servers", { coupleId: "c1" }), e));
  const used = (bytes: unknown) => ({
    status: 200,
    body: { data: { viewer: { accounts: [{ callsTurnUsageAdaptiveGroups: [{ sum: { egressBytes: bytes } }] }] } }, errors: null },
  });
  const analyticsCalls = () => backend.find((c) => c.url.includes("/graphql"));
  const credentialCalls = () => backend.find((c) => c.url.includes("rtc.live.cloudflare.com"));
  const stunOnly = (body: Record<string, any>) => {
    expect(body.relay).toBe(false);
    expect(JSON.stringify(body.iceServers)).not.toContain("turn:");
    expect(credentialCalls()).toHaveLength(0);
  };

  it("asks for the account's relayed bytes over the last 31 days", async () => {
    await ice();
    const query = (analyticsCalls()[0].body as any).query as string;
    expect(query).toContain(`accountTag: "${ACCOUNT}"`);
    expect(query).toContain("callsTurnUsageAdaptiveGroups");
    expect(query).toContain("egressBytes");
    const day = (t: number) => new Date(t).toISOString().slice(0, 10);
    expect(query).toContain(`date_geq: "${day(Date.now() - 30 * 86_400_000)}", date_leq: "${day(Date.now())}"`);
    expect(query).not.toContain("key-1"); // every key: the free allowance is per account
  });

  it("hands out the relay just under 800 GB and stops at 800 GB", async () => {
    backend.analytics = used(799.9e9);
    expect((await ice()).relay).toBe(true);
    vi.resetModules();
    worker = (await import("../src/index")).default as ExportedHandler<typeof env>;
    backend.calls = [];
    backend.analytics = used(800e9);
    stunOnly(await ice());
  });

  it("takes the limit from TURN_MONTHLY_LIMIT_GB, and a nonsense limit means no relay", async () => {
    backend.analytics = used(20e9);
    stunOnly(await ice({ ...turnEnv, TURN_MONTHLY_LIMIT_GB: "10" } as any));
    stunOnly(await ice({ ...turnEnv, TURN_MONTHLY_LIMIT_GB: "lots" } as any));
    stunOnly(await ice({ ...turnEnv, TURN_MONTHLY_LIMIT_GB: "0" } as any));
    expect((await ice({ ...turnEnv, TURN_MONTHLY_LIMIT_GB: "50" } as any)).relay).toBe(true);
  });

  it("never hands out the relay when the usage can't be read", async () => {
    const bad = [
      { status: 403, body: {} },
      { status: 200, body: { data: null, errors: [{ message: "not allowed" }] } },
      { status: 200, body: { data: { viewer: { accounts: [] } }, errors: null } },
      { status: 200, body: {} },
      // A partial answer: some usage, but an error too, so the number can't be trusted.
      { status: 200, body: { ...used(1).body, errors: [{ message: "partial" }] } },
      used("lots"),
    ];
    for (const answer of bad) {
      backend.analytics = answer;
      stunOnly(await ice());
    }
  });

  it("never hands out the relay without the analytics token or a proper account id", async () => {
    stunOnly(await ice({ ...turnEnv, CF_ANALYTICS_API_TOKEN: undefined } as any));
    stunOnly(await ice({ ...turnEnv, CF_ACCOUNT_ID: undefined } as any));
    stunOnly(await ice({ ...turnEnv, CF_ACCOUNT_ID: 'x" }) { evil' } as any));
    expect(analyticsCalls()).toHaveLength(0);
  });

  it("reuses a reading for five minutes, then asks again; a failure is not remembered", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    try {
      backend.analytics = { status: 500, body: {} };
      expect((await ice()).relay).toBe(false);
      backend.analytics = used(1e9);
      expect((await ice()).relay).toBe(true);
      expect((await ice()).relay).toBe(true);
      expect(analyticsCalls()).toHaveLength(2);
      vi.setSystemTime(Date.now() + 5 * 60_000 + 1);
      backend.analytics = used(900e9);
      expect((await ice()).relay).toBe(false);
      expect(analyticsCalls()).toHaveLength(3);
    } finally {
      vi.useRealTimers();
    }
  });
});

describe("POST /calls/ring", () => {
  const ring = async (body: Record<string, unknown> = { coupleId: "c1", callId: "k1" }, uid = "alice") =>
    call(await post("/calls/ring", body, { uid }));

  it("rings the partner with a data-only push built from the stored call, which expires with the ring", async () => {
    seedCall();
    rows([{ path: K, fields: backend.docs.get(K)! }]);
    const res = await ring({ coupleId: "c1", callId: "k1", title: "Evil" });
    expect(await json(res)).toEqual({ rang: true, status: "ringing" });
    const pushes = backend.pushes() as any[];
    expect(pushes).toHaveLength(1);
    expect(pushes[0].token).toBe("tokB");
    expect(pushes[0].notification).toBeUndefined(); // Android: data only, so the app shows the call screen
    expect(pushes[0].data).toEqual({
      type: "call", callId: "k1", coupleId: "c1", callType: "video", callerName: "Alice",
      createdAt: String((backend.docs.get(K)!.createdAt as Date).getTime()),
      title: "Alice", body: "Incoming video call",
    });
    expect(pushes[0].android).toEqual({ priority: "HIGH", ttl: "45s" });
    expect(Number(pushes[0].apns.headers["apns-expiration"])).toBeGreaterThan(Date.now() / 1000);
  });

  it("says voice call for audio calls", async () => {
    seedCall({ type: "audio" });
    rows([]);
    await ring();
    expect((backend.pushes()[0] as any).data.body).toBe("Incoming voice call");
  });

  it("refuses anyone but the caller, unknown calls, bad ids and calls to an outsider", async () => {
    seedCall();
    rows([]);
    expect((await ring(undefined, "bob")).status).toBe(403);
    expect((await ring({ coupleId: "c1", callId: "nope" })).status).toBe(403);
    expect((await ring({ coupleId: "c1", callId: "../k1" })).status).toBe(400);
    expect((await ring({ coupleId: "c1" })).status).toBe(400);
    seedCall({ calleeId: "carol" });
    expect((await ring()).status).toBe(403);
    expect((await ring(undefined, "carol")).status).toBe(403); // not a member at all
    expect(backend.pushes()).toHaveLength(0);
  });

  it("does not ring a call that is no longer ringing, and says why", async () => {
    seedCall({ status: "cancelled" });
    expect(await json(await ring())).toEqual({ rang: false, status: "cancelled" });
    expect(backend.pushes()).toHaveLength(0);
  });

  it("refuses to ring an old call again", async () => {
    seedCall({ createdAt: ago(61_000) });
    rows([]);
    expect((await ring()).status).toBe(403);
    expect(backend.pushes()).toHaveLength(0);
  });

  it("refuses for an ended couple", async () => {
    seedCall();
    backend.set("couples/c1", { members: ["alice", "bob"], status: "ended" });
    expect((await ring()).status).toBe(403);
  });

  it("when both call at once, the later call is closed as busy (if unchanged) and does not ring", async () => {
    seedCall({ createdAt: ago(1000) });
    const theirs: Row = { path: "couples/c1/calls/b1", fields: { callerId: "bob", calleeId: "alice", status: "ringing", createdAt: ago(3000) } };
    let parent = "";
    rows([{ path: K, fields: backend.docs.get(K)! }, theirs], (p) => (parent = p));
    expect(await json(await ring())).toEqual({ rang: false, status: "busy" });
    expect(parent).toBe("couples/c1");
    expect(backend.pushes()).toHaveLength(0);
    expect(backend.commits()).toEqual([[{
      update: { name: `${ROOT}/${K}`, fields: { status: { stringValue: "busy" } } },
      updateMask: { fieldPaths: ["status"] },
      updateTransforms: [{ fieldPath: "endedAt", setToServerValue: "REQUEST_TIME" }],
      currentDocument: { updateTime: "2026-12-01T00:00:00.000000Z" },
    }]]);
  });

  it("the earlier of two simultaneous calls still rings; a stale ringing call doesn't count", async () => {
    seedCall({ createdAt: ago(3000) });
    rows([
      { path: K, fields: backend.docs.get(K)! },
      { path: "couples/c1/calls/b1", fields: { status: "ringing", createdAt: ago(1000) } }, // later: it will be the busy one
      { path: "couples/c1/calls/old", fields: { status: "ringing", createdAt: ago(10 * 60_000) } }, // abandoned
    ]);
    expect(await json(await ring())).toEqual({ rang: true, status: "ringing" });
    expect(backend.pushes()).toHaveLength(1);
  });

  it("exactly one of two calls created at the same instant rings", async () => {
    const at = ago(1000);
    seedCall({ createdAt: at });
    rows([{ path: K, fields: backend.docs.get(K)! }, { path: "couples/c1/calls/a0", fields: { status: "ringing", createdAt: at } }]);
    expect(await json(await ring())).toEqual({ rang: false, status: "busy" }); // "a0" < "k1"
  });

  it("if the call changed before it could be closed as busy, reports its current status", async () => {
    seedCall();
    rows([{ path: "couples/c1/calls/b1", fields: { status: "ringing", createdAt: ago(5000) } }]);
    backend.commitError = 409;
    const res = await ring();
    expect(res.status).toBe(200);
    expect(await json(res)).toEqual({ rang: false, status: "ringing" });
    expect(backend.pushes()).toHaveLength(0);
  });
});

describe("POST /calls/cancel", () => {
  const cancel = async (uid = "alice", callId = "k1") => call(await post("/calls/cancel", { coupleId: "c1", callId }, { uid }));

  it("tells the partner they missed the call (which also stops the ringing), for a cancel or a timeout", async () => {
    for (const status of ["cancelled", "missed"]) {
      backend.calls = [];
      seedCall({ status, endedAt: ago(2000), type: "audio" });
      expect((await cancel()).status).toBe(200);
      const [push] = backend.pushes() as any[];
      expect(push.token).toBe("tokB");
      expect(push.data).toEqual({ type: "call_missed", callId: "k1", callType: "audio", title: "Alice", body: "Missed voice call" });
    }
  });

  it("refuses a call still ringing, answered or declined", async () => {
    for (const status of ["ringing", "accepted", "declined", "ended"]) {
      seedCall({ status, endedAt: ago(1000) });
      expect((await cancel()).status).toBe(409);
    }
    expect(backend.pushes()).toHaveLength(0);
  });

  it("refuses the callee, outsiders and replays of an old cancel", async () => {
    seedCall({ status: "cancelled", endedAt: ago(1000) });
    expect((await cancel("bob")).status).toBe(403);
    expect((await cancel("carol")).status).toBe(403);
    seedCall({ status: "cancelled", endedAt: ago(3 * 60_000) });
    expect((await cancel()).status).toBe(403);
    expect(backend.pushes()).toHaveLength(0);
  });
});

describe("cron: close abandoned calls", () => {
  async function runCron() {
    const pending: Promise<unknown>[] = [];
    await worker.scheduled!({} as ScheduledController, env, { waitUntil: (p: Promise<unknown>) => pending.push(p) } as unknown as ExecutionContext);
    await Promise.all(pending);
  }
  const abandoned = (over: Record<string, unknown> = {}): Row => ({
    path: K, fields: { callerId: "alice", calleeId: "bob", type: "video", status: "ringing", createdAt: ago(5 * 60_000), ...over },
  });

  it("asks for calls in every couple still ringing two minutes after they started, a few at a time", async () => {
    let q: any;
    rows([], (_p, query) => (q = query));
    await runCron();
    expect(q.from).toEqual([{ collectionId: "calls", allDescendants: true }]);
    expect(q.limit).toBe(8);
    const filters = q.where.compositeFilter.filters.map((f: any) => [f.fieldFilter.field.fieldPath, f.fieldFilter.op]);
    expect(filters).toEqual([["status", "EQUAL"], ["createdAt", "LESS_THAN"]]);
    const cutoff = Date.parse(q.where.compositeFilter.filters[1].fieldFilter.value.timestampValue);
    expect(Date.now() - cutoff).toBeGreaterThanOrEqual(2 * 60_000);
    expect(Date.now() - cutoff).toBeLessThan(2 * 60_000 + 5000);
  });

  it("marks the call missed only if it is unchanged, then tells the partner", async () => {
    rows([abandoned()]);
    await runCron();
    expect(backend.commits()).toContainEqual([{
      update: { name: `${ROOT}/${K}`, fields: { status: { stringValue: "missed" } } },
      updateMask: { fieldPaths: ["status"] },
      updateTransforms: [{ fieldPath: "endedAt", setToServerValue: "REQUEST_TIME" }],
      currentDocument: { updateTime: "2026-12-01T00:00:00.000000Z" },
    }]);
    expect((backend.pushes() as any[]).map((p) => [p.token, p.data.type, p.data.body])).toEqual([["tokB", "call_missed", "Missed video call"]]);
  });

  it("sends nothing when the call changed meanwhile", async () => {
    rows([abandoned()]);
    backend.commitError = 409;
    await runCron();
    expect(backend.pushes()).toHaveLength(0);
  });

  it("closes very old calls and calls of ended couples silently", async () => {
    rows([abandoned({ createdAt: ago(2 * 3600_000) })]);
    await runCron();
    expect(backend.commits()).toHaveLength(1);
    expect(backend.pushes()).toHaveLength(0);

    backend.calls = [];
    backend.set("couples/c1", { members: ["alice", "bob"], status: "ended" });
    rows([abandoned()]);
    await runCron();
    expect(backend.commits()).toHaveLength(1);
    expect(backend.pushes()).toHaveLength(0);
  });
});
