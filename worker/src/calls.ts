import { and, Doc, encode, Firestore, where } from "./firestore";
import { Env, HttpError } from "./google";
import { firstName, notifyUser } from "./push";

/**
 * Voice and video calls (docs/VIDEO_CALLS_PLAN.md). Media goes phone to phone over WebRTC; the call
 * document in couples/{cid}/calls/{id} carries the signalling and is guarded by the Firestore rules.
 * The Worker only does what the clients can't:
 *   - hand out short-lived Cloudflare TURN credentials (the key is a secret),
 *   - ring the partner's phone while their app is closed (push text built here, from the stored call),
 *   - tell the partner about a call they missed,
 *   - close calls left ringing by a caller whose app died (cron).
 */

/** How long a phone rings. The caller's app gives up after this and marks the call missed. */
export const RING_SECONDS = 45;
/** A ring request has to follow the call's creation closely, so an old call can't be re-rung later. */
const RING_WINDOW_MS = 60_000;
/** The "missed call" notice is only sent right after the caller ended the call. */
const MISSED_WINDOW_MS = 2 * 60_000;
/** The cron closes calls still ringing this long after they started (well past the caller's own timeout). */
const ABANDONED_AFTER_MS = 2 * 60_000;
/** Past this, an abandoned call is closed without a push: nobody wants a "missed call" from hours ago. */
const STALE_PUSH_MS = 60 * 60_000;
/** TURN credentials outlive any realistic call; the app fetches new ones for every call. */
const TURN_TTL_SECONDS = 4 * 3600;
const STUN_ONLY = [{ urls: ["stun:stun.cloudflare.com:3478", "stun:stun.cloudflare.com:443"] }];
const CALL_ID = /^[A-Za-z0-9]{1,40}$/;

/**
 * The relay guard: TURN is free up to 1,000 GB a month, then billed. The Worker stops handing out relay
 * credentials well before that, so calls that need the relay stop connecting instead of costing money.
 */
const DEFAULT_LIMIT_GB = 800;
/** The window summed: the last 31 days, which covers any billing month however Cloudflare anchors it. */
const USAGE_WINDOW_DAYS = 31;
/** How long one usage reading is reused (per Worker instance). */
const USAGE_CACHE_MS = 5 * 60_000;
let usageReading: { at: number; bytes: number } | undefined;

type CallType = "audio" | "video";

function callIdOf(v: unknown): string {
  if (typeof v !== "string" || !CALL_ID.test(v)) throw new HttpError(400, "Bad callId");
  return v;
}

function ms(v: unknown): number {
  return v instanceof Date ? v.getTime() : 0;
}

function typeOf(call: Doc): CallType {
  return call.type === "video" ? "video" : "audio";
}

function requireActive(couple: Doc): void {
  if (couple.status !== "active") throw new HttpError(403, "Couple is not active");
}

/** Loads a call of this couple that the requester started, to the other member. */
async function ownCall(db: Firestore, couple: Doc, uid: string, rawCallId: unknown): Promise<Doc> {
  const callId = callIdOf(rawCallId);
  const call = await db.get(`couples/${couple._id}/calls/${callId}`);
  const members = (couple.members as string[] | undefined) ?? [];
  if (!call || call.callerId !== uid || call.calleeId === uid || !members.includes(call.calleeId as string)) {
    throw new HttpError(403, "Not your call");
  }
  return call;
}

/** ICE servers for one call: Cloudflare STUN + TURN with short-lived credentials, straight into RTCPeerConnection. */
export async function iceServers(env: Env, couple: Doc): Promise<{ iceServers: unknown[]; relay: boolean }> {
  requireActive(couple);
  const metered = await meteredRelay(env);
  if (metered) return { iceServers: metered, relay: true };
  const fixed = staticRelay(env);
  if (fixed) return { iceServers: [...STUN_ONLY, fixed], relay: true };
  if (!env.TURN_KEY_ID || !env.TURN_KEY_API_TOKEN) {
    // Calls still work on most networks; the ones that need a relay will fail to connect.
    console.warn("TURN is not configured: handing out STUN only");
    return { iceServers: STUN_ONLY, relay: false };
  }
  if (!(await relayAllowed(env))) return { iceServers: STUN_ONLY, relay: false };
  const res = await fetch(
    `https://rtc.live.cloudflare.com/v1/turn/keys/${encodeURIComponent(env.TURN_KEY_ID)}/credentials/generate-ice-servers`,
    {
      method: "POST",
      headers: { Authorization: `Bearer ${env.TURN_KEY_API_TOKEN}`, "Content-Type": "application/json" },
      body: JSON.stringify({ ttl: TURN_TTL_SECONDS }),
    },
  );
  if (!res.ok) {
    console.error(`Cloudflare TURN refused credentials: ${res.status} ${(await res.text()).slice(0, 200)}`);
    throw new HttpError(502, "Call servers unavailable");
  }
  const body = (await res.json().catch(() => ({}))) as { iceServers?: unknown };
  if (!Array.isArray(body.iceServers) || body.iceServers.length === 0) {
    console.error("Cloudflare TURN answered without iceServers");
    throw new HttpError(502, "Call servers unavailable");
  }
  return { iceServers: body.iceServers, relay: true };
}

/** Metered's answer is reused for this long (per Worker instance): its credentials don't change from call to call. */
const METERED_CACHE_MS = 10 * 60_000;
let meteredReading: { at: number; key: string; servers: unknown[] } | undefined;

/**
 * Relay servers from Metered (Open Relay): one GET with the credential's API key returns STUN plus TURN on ports 80
 * and 443 over UDP and TCP. Anything wrong (not configured, refused, not an answer we understand) means undefined:
 * the next relay option, or STUN only. The free plan has no card, so the provider's own free limit is the limit.
 */
async function meteredRelay(env: Env): Promise<unknown[] | undefined> {
  const { METERED_APP_NAME: app, METERED_API_KEY: key, METERED_REGION: region } = env;
  if (!app && !key && !region) return undefined;
  const name = app?.trim() ?? "";
  const apiKey = key?.trim() ?? "";
  const where = region?.trim() ?? "";
  const problems = [
    !/^[A-Za-z0-9-]{1,63}$/.test(name) && "METERED_APP_NAME is missing or not a plain name like myapp",
    !/^[A-Za-z0-9_-]{8,128}$/.test(apiKey) && "METERED_API_KEY is missing or malformed",
    where && !/^[a-z_]{2,30}$/.test(where) && "METERED_REGION is not a region name like asia",
  ].filter(Boolean);
  if (problems.length > 0) {
    console.error(`The Metered relay is ignored: ${problems.join("; ")}`);
    return undefined;
  }
  const cacheKey = `${name}|${apiKey}|${where}`;
  if (meteredReading && meteredReading.key === cacheKey && Date.now() - meteredReading.at < METERED_CACHE_MS) {
    return meteredReading.servers;
  }
  try {
    const url = new URL(`https://${name}.metered.live/api/v1/turn/credentials`);
    url.searchParams.set("apiKey", apiKey);
    if (where) url.searchParams.set("region", where);
    const res = await fetch(url, { signal: AbortSignal.timeout(5000) });
    if (!res.ok) throw new Error(`Metered answered ${res.status}`);
    const body = (await res.json()) as unknown;
    if (!Array.isArray(body)) throw new Error("Metered answered with something that is not a server list");
    const servers = body.filter((s): s is Record<string, unknown> => {
      if (typeof s !== "object" || s === null) return false;
      const urls = (s as { urls?: unknown }).urls;
      return typeof urls === "string" || (Array.isArray(urls) && urls.every((u) => typeof u === "string"));
    });
    const hasRelay = servers.some((s) => [s.urls].flat().some((u) => /^turns?:/i.test(String(u))) && s.username && s.credential);
    if (!hasRelay) throw new Error("Metered answered without a relay server");
    meteredReading = { at: Date.now(), key: cacheKey, servers };
    return servers;
  } catch (e) {
    console.error(`Metered relay unavailable: ${e instanceof Error ? e.message : e}`);
    return undefined;
  }
}

/**
 * A relay with a fixed login, if one is fully and sensibly configured. The login doesn't expire, so it is only
 * meant for a free account with no card: the most anyone who copies it out of a phone can do is use up the free
 * allowance. No usage guard here: the provider's own free limit is the limit.
 */
function staticRelay(env: Env): { urls: string[]; username: string; credential: string } | undefined {
  const { TURN_STATIC_URL: url, TURN_STATIC_USERNAME: username, TURN_STATIC_PASSWORD: credential } = env;
  if (!url && !username && !credential) return undefined;
  const address = parseRelayAddress(url);
  // Say which setting is wrong, never what it holds.
  const problems = [
    !address && "TURN_STATIC_URL is missing or not like turn:host:3478",
    !username?.trim() && "TURN_STATIC_USERNAME is missing",
    !credential?.trim() && "TURN_STATIC_PASSWORD is missing",
  ].filter(Boolean);
  if (!address || problems.length > 0) {
    console.error(`The fixed-login relay is ignored: ${problems.join("; ")}`);
    return undefined;
  }
  // Both transports: some networks block UDP.
  return {
    urls: [`${address}?transport=udp`, `${address}?transport=tcp`],
    username: username!.trim(),
    credential: credential!.trim(),
  };
}

/**
 * `turn:host:3478`, as people actually paste it: with or without `turn:` / `turns:` (and `//`), with a
 * `?transport=…` tail or a trailing slash, with or without the port (3478, or 5349 for turns). The host must
 * contain a dot. Returns the plain `scheme:host:port`, or undefined.
 */
function parseRelayAddress(raw: string | undefined): string | undefined {
  const m = /^(?:(turns?):(?:\/\/)?)?([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)(?::(\d{2,5}))?\/?(?:\?\S*)?$/i.exec(raw?.trim() ?? "");
  if (!m) return undefined;
  const scheme = (m[1] ?? "turn").toLowerCase();
  const port = m[3] ?? (scheme === "turns" ? "5349" : "3478");
  return `${scheme}:${m[2]}:${port}`;
}

/**
 * Whether relay credentials may still be handed out. Anything that stops us from knowing the usage (no
 * analytics token, Cloudflare not answering, an answer we don't understand) means no: a failed check must
 * never turn into a bill.
 */
async function relayAllowed(env: Env): Promise<boolean> {
  const limitGb = Number(env.TURN_MONTHLY_LIMIT_GB ?? DEFAULT_LIMIT_GB);
  if (!Number.isFinite(limitGb) || limitGb <= 0) return false;
  try {
    const bytes = await relayBytesUsed(env);
    if (bytes < limitGb * 1e9) return true;
    console.warn(`TURN limit reached (${Math.round(bytes / 1e9)} of ${limitGb} GB): handing out STUN only`);
  } catch (e) {
    console.error(`TURN usage could not be checked, handing out STUN only: ${e instanceof Error ? e.message : e}`);
  }
  return false;
}

/** Bytes relayed to phones by every TURN key of the account (the free allowance is shared between them). */
async function relayBytesUsed(env: Env): Promise<number> {
  const now = Date.now();
  if (usageReading && now - usageReading.at < USAGE_CACHE_MS) return usageReading.bytes;
  const account = env.CF_ACCOUNT_ID ?? "";
  if (!/^[0-9a-f]{32}$/i.test(account) || !env.CF_ANALYTICS_API_TOKEN) {
    throw new Error("CF_ACCOUNT_ID / CF_ANALYTICS_API_TOKEN are not set");
  }
  const day = (t: number) => new Date(t).toISOString().slice(0, 10);
  // The values are inlined: the account id is checked above and the dates are ours.
  const query = `{ viewer { accounts(filter: { accountTag: "${account}" }) {
    callsTurnUsageAdaptiveGroups(filter: { date_geq: "${day(now - (USAGE_WINDOW_DAYS - 1) * 86_400_000)}", date_leq: "${day(now)}" }, limit: 1) {
      sum { egressBytes } } } } }`;
  const res = await fetch("https://api.cloudflare.com/client/v4/graphql", {
    method: "POST",
    headers: { Authorization: `Bearer ${env.CF_ANALYTICS_API_TOKEN}`, "Content-Type": "application/json" },
    body: JSON.stringify({ query }),
    signal: AbortSignal.timeout(5000),
  });
  if (!res.ok) throw new Error(`analytics answered ${res.status}`);
  const body = (await res.json()) as {
    data?: { viewer?: { accounts?: { callsTurnUsageAdaptiveGroups?: { sum?: { egressBytes?: unknown } }[] }[] } };
    errors?: { message?: string }[] | null;
  };
  if (body.errors?.length) throw new Error(`analytics error: ${String(body.errors[0].message).slice(0, 200)}`);
  const groups = body.data?.viewer?.accounts?.[0]?.callsTurnUsageAdaptiveGroups;
  if (!Array.isArray(groups)) throw new Error("analytics answered without usage");
  let bytes = 0;
  for (const g of groups) {
    const n = g.sum?.egressBytes;
    if (typeof n !== "number" || !Number.isFinite(n)) throw new Error("analytics answered without usage");
    bytes += n;
  }
  usageReading = { at: now, bytes };
  return bytes;
}

/**
 * Rings the partner's phone for a call the requester just created. If both partners called each other
 * at the same moment, only the earlier call rings and the later one is closed as busy (the apps then
 * show the earlier one as an incoming call on one side and an outgoing call on the other).
 */
export async function ringCall(
  env: Env, db: Firestore, couple: Doc, uid: string, rawCallId: unknown,
): Promise<{ rang: boolean; status: string }> {
  requireActive(couple);
  const call = await ownCall(db, couple, uid, rawCallId);
  // Already answered, declined or cancelled: nothing to ring, and the app learns the status.
  if (call.status !== "ringing") return { rang: false, status: String(call.status) };
  const createdAt = ms(call.createdAt);
  if (Date.now() - createdAt > RING_WINDOW_MS) throw new HttpError(403, "Too late to ring this call");

  const ringing = await db.query(`couples/${couple._id}`, {
    from: [{ collectionId: "calls" }],
    where: where("status", "EQUAL", "ringing"),
    limit: 5,
  });
  const earlier = ringing.find((c) =>
    c._id !== call._id &&
    Date.now() - ms(c.createdAt) <= RING_WINDOW_MS &&
    (ms(c.createdAt) < createdAt || (ms(c.createdAt) === createdAt && c._id < call._id)));
  if (earlier) {
    try {
      await db.commit([{
        update: { name: call._name, fields: { status: encode("busy") } },
        updateMask: { fieldPaths: ["status"] },
        updateTransforms: [{ fieldPath: "endedAt", setToServerValue: "REQUEST_TIME" }],
        currentDocument: { updateTime: call._updateTime }, // unless the call changed meanwhile
      }]);
    } catch {
      // The call changed between our read and write (e.g. the caller already cancelled it).
      const now = await db.get(`couples/${couple._id}/calls/${call._id}`);
      return { rang: false, status: String(now?.status ?? "unknown") };
    }
    return { rang: false, status: "busy" };
  }

  const name = await firstName(db, uid);
  const type = typeOf(call);
  await notifyUser(env, db, call.calleeId as string, {
    title: name,
    body: type === "video" ? "Incoming video call" : "Incoming voice call",
  }, {
    type: "call",
    callId: call._id,
    // The phone may decline from its lock screen before the app is running: it needs the document's path.
    coupleId: couple._id,
    callType: type,
    callerName: name,
    // Lets the app ignore a ring that reached it after the call stopped ringing.
    createdAt: String(createdAt),
  }, { dataOnlyOnAndroid: true, ttlSeconds: RING_SECONDS });
  return { rang: true, status: "ringing" };
}

/**
 * The caller hung up before anyone answered (cancelled) or gave up after the ring timeout (missed). Either
 * way the partner's phone has to stop ringing and they should see a missed call; one push does both.
 */
export async function callCancelled(env: Env, db: Firestore, couple: Doc, uid: string, rawCallId: unknown): Promise<void> {
  requireActive(couple);
  const call = await ownCall(db, couple, uid, rawCallId);
  if (call.status !== "cancelled" && call.status !== "missed") throw new HttpError(409, "Call was not cancelled");
  if (Date.now() - ms(call.endedAt) > MISSED_WINDOW_MS) throw new HttpError(403, "Too late to announce this call");
  await sendMissed(env, db, call, await firstName(db, uid));
}

function sendMissed(env: Env, db: Firestore, call: Doc, callerName: string): Promise<void> {
  const type = typeOf(call);
  return notifyUser(env, db, call.calleeId as string, {
    title: callerName,
    body: type === "video" ? "Missed video call" : "Missed voice call",
  }, { type: "call_missed", callId: call._id, callType: type }, { dataOnlyOnAndroid: true });
}

/**
 * Cron: closes calls still ringing long after they started (the caller's app died or lost its network
 * before its own timeout), and tells the partner they missed it if that was recent.
 */
export async function sweepAbandonedCalls(env: Env, db: Firestore): Promise<void> {
  const abandoned = await db.query("", {
    from: [{ collectionId: "calls", allDescendants: true }],
    where: and(
      where("status", "EQUAL", "ringing"),
      where("createdAt", "LESS_THAN", new Date(Date.now() - ABANDONED_AFTER_MS)),
    ),
    limit: 8, // keeps each run inside the free plan's subrequest limit; the rest go next run
  });

  for (const call of abandoned) {
    try {
      await db.commit([{
        update: { name: call._name, fields: { status: encode("missed") } },
        updateMask: { fieldPaths: ["status"] },
        updateTransforms: [{ fieldPath: "endedAt", setToServerValue: "REQUEST_TIME" }],
        currentDocument: { updateTime: call._updateTime }, // answered or ended meanwhile: leave it alone
      }]);
    } catch {
      continue;
    }
    if (Date.now() - ms(call.createdAt) > STALE_PUSH_MS) continue;
    // .../documents/couples/{cid}/calls/{id}
    const parts = call._name.split("/");
    const coupleId = parts[parts.length - 3];
    const couple = await db.get(`couples/${coupleId}`);
    if (couple?.status !== "active") continue;
    await sendMissed(env, db, call, await firstName(db, call.callerId as string));
  }
}
