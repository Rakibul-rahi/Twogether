import { exportJWK, exportPKCS8, generateKeyPair, SignJWT, type JWK } from "jose";
import { vi } from "vitest";
import { encode } from "../src/firestore";
import type { Env } from "../src/google";

export const PROJECT = "test-proj";
export const ROOT = `projects/${PROJECT}/databases/(default)/documents`;
const FS = `https://firestore.googleapis.com/v1/${ROOT}`;
const JWKS_URL = "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";

// Real RSA keys, generated once: one pair plays "Google's token signer", one the service account.
const idKeys = await generateKeyPair("RS256", { extractable: true });
const saKeys = await generateKeyPair("RS256", { extractable: true });
const idJwk: JWK = { ...(await exportJWK(idKeys.publicKey)), kid: "k1", alg: "RS256", use: "sig" };
const otherKeys = await generateKeyPair("RS256");

export const env: Env = {
  FIREBASE_PROJECT_ID: PROJECT,
  FIREBASE_CLIENT_EMAIL: "sa@test-proj.iam.gserviceaccount.com",
  FIREBASE_PRIVATE_KEY: await exportPKCS8(saKeys.privateKey),
  CLOUDINARY_CLOUD_NAME: "demo-cloud",
  CLOUDINARY_API_KEY: "key123",
  CLOUDINARY_API_SECRET: "super-secret",
};

interface TokenOptions {
  audience?: string;
  issuer?: string;
  expiresAt?: number;
  signWith?: "google" | "other";
  emailVerified?: boolean;
  /** `auth_time` claim (Unix seconds): when the person last typed their password. Default: 10 s ago; null = absent. */
  authTime?: number | null;
}

/** A Firebase-style ID token for `uid`, valid unless overridden. */
export async function idToken(uid: string, o: TokenOptions = {}): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const authTime = o.authTime === null ? {} : { auth_time: o.authTime ?? now - 10 };
  return new SignJWT({ email_verified: o.emailVerified ?? true, ...authTime })
    .setProtectedHeader({ alg: "RS256", kid: "k1" })
    .setSubject(uid)
    .setIssuer(o.issuer ?? `https://securetoken.google.com/${PROJECT}`)
    .setAudience(o.audience ?? PROJECT)
    .setIssuedAt(now - 10)
    .setExpirationTime(o.expiresAt ?? now + 3600)
    .sign(o.signWith === "other" ? otherKeys.privateKey : idKeys.privateKey);
}

export async function sha1Hex(text: string): Promise<string> {
  const d = await crypto.subtle.digest("SHA-1", new TextEncoder().encode(text));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

export interface Call {
  url: string;
  method: string;
  body: unknown;
}
export interface Row {
  path: string;
  fields: Record<string, unknown>;
}
type Fields = Record<string, unknown>;

/** In-memory stand-in for Firestore REST, FCM, Cloudinary and Google's OAuth/JWKS endpoints. */
export class FakeBackend {
  docs = new Map<string, Fields>(); // relative path -> plain field values
  calls: Call[] = [];
  /** FCM responses per device token; anything else succeeds. */
  fcm = new Map<string, { status: number; body: string }>();
  /** Rows a runQuery returns. Default: the `devices` subcollection of `parent`, newest first, honouring `limit`. */
  queryRows: ((parent: string, query: any) => Row[]) | null = null;
  /** Make every Firestore document read fail with this status. */
  firestoreError: number | null = null;
  /** Make atomic commits fail with this status (e.g. 409 when a precondition no longer holds). */
  commitError: number | null = null;
  /** The next N token exchanges fail with a 500. */
  oauthFailures = 0;
  /** Answers for the next Cloudinary API calls, in order; after that every call answers `{ result: "ok" }`. */
  cloudinaryAnswers: unknown[] = [];
  /** What Identity Toolkit's accounts:delete answers. */
  authDelete: { status: number; body: string } = { status: 200, body: "{}" };
  /** What Metered's credentials API answers. */
  metered: { status: number; body: unknown } = {
    status: 200,
    body: [
      { urls: "stun:relay.example.metered.ca:80" },
      { urls: "turn:relay.example.metered.ca:80", username: "mu", credential: "mc" },
      { urls: "turn:relay.example.metered.ca:443?transport=tcp", username: "mu", credential: "mc" },
    ],
  };
  /** What Cloudflare's analytics API answers about relayed bytes (by default: nothing used). */
  analytics: { status: number; body: unknown } = {
    status: 200,
    body: { data: { viewer: { accounts: [{ callsTurnUsageAdaptiveGroups: [] }] } }, errors: null },
  };
  /** What Cloudflare's TURN credential endpoint answers. */
  turn: { status: number; body: unknown } = {
    status: 201,
    body: {
      iceServers: [
        { urls: ["stun:stun.cloudflare.com:3478"] },
        { urls: ["turn:turn.cloudflare.com:3478?transport=udp"], username: "u1", credential: "c1" },
      ],
    },
  };

  set(path: string, fields: Fields): this {
    this.docs.set(path, fields);
    return this;
  }

  install(): void {
    vi.stubGlobal("fetch", (input: RequestInfo | URL, init?: RequestInit) => this.handle(String(input), init ?? {}));
  }

  // ---- inspection helpers -------------------------------------------------------------------
  find(pred: (c: Call) => boolean): Call[] {
    return this.calls.filter(pred);
  }
  /** FCM messages sent, in order. */
  pushes(): { token: string; notification: { title: string; body: string }; data: Record<string, string> }[] {
    return this.find((c) => c.url.includes("fcm.googleapis.com")).map((c) => (c.body as any).message);
  }
  /** Every write sent through batchWrite or commit. */
  writes(): any[] {
    return this.find((c) => c.url.endsWith(":batchWrite") || c.url.endsWith(":commit")).flatMap((c) => (c.body as any).writes);
  }
  /** The atomic commits (each is one all-or-nothing group of writes). */
  commits(): any[][] {
    return this.find((c) => c.url.endsWith(":commit")).map((c) => (c.body as any).writes);
  }
  cloudinary(): Call[] {
    return this.find((c) => c.url.includes("api.cloudinary.com"));
  }

  // ---- the fake network ---------------------------------------------------------------------
  private json(data: unknown, status = 200): Response {
    return new Response(JSON.stringify(data), { status, headers: { "Content-Type": "application/json" } });
  }

  private async handle(url: string, init: RequestInit): Promise<Response> {
    const method = (init.method ?? "GET").toUpperCase();
    let body: unknown = init.body;
    if (typeof body === "string") {
      try {
        body = JSON.parse(body);
      } catch {
        /* keep the raw string */
      }
    } else if (body instanceof URLSearchParams) {
      body = Object.fromEntries(body);
    }
    this.calls.push({ url, method, body });

    if (url === JWKS_URL) return this.json({ keys: [idJwk] });
    if (url === "https://oauth2.googleapis.com/token") {
      if (this.oauthFailures > 0) {
        this.oauthFailures--;
        return new Response("token endpoint down", { status: 500 });
      }
      return this.json({ access_token: "access-token", expires_in: 3600 });
    }

    if (url.startsWith("https://fcm.googleapis.com/")) {
      const token = (body as any).message.token as string;
      // Like real FCM: a reserved data key makes it refuse the whole message.
      const reserved = Object.keys((body as any).message.data ?? {}).find(isReservedFcmDataKey);
      if (reserved) {
        return new Response(`{"error":{"code":400,"message":"Invalid data payload key: ${reserved}","status":"INVALID_ARGUMENT"}}`, { status: 400 });
      }
      const r = this.fcm.get(token) ?? { status: 200, body: "{}" };
      return new Response(r.body, { status: r.status });
    }

    if (url.startsWith("https://api.cloudinary.com/")) return this.json(this.cloudinaryAnswers.shift() ?? { result: "ok" });
    if (url === `https://identitytoolkit.googleapis.com/v1/projects/${PROJECT}/accounts:delete`) {
      return new Response(this.authDelete.body, { status: this.authDelete.status });
    }
    if (/^https:\/\/[a-z0-9-]+\.metered\.live\/api\/v1\/turn\/credentials\?/.test(url)) return this.json(this.metered.body, this.metered.status);
    if (url === "https://api.cloudflare.com/client/v4/graphql") return this.json(this.analytics.body, this.analytics.status);
    if (url.startsWith("https://rtc.live.cloudflare.com/")) return this.json(this.turn.body, this.turn.status);

    if (url.startsWith(FS) || url.startsWith(`https://firestore.googleapis.com/v1/projects/${PROJECT}/databases/(default)/documents:batchWrite`)) {
      if (this.firestoreError) return new Response("boom", { status: this.firestoreError });
      if (url.endsWith(":commit") && this.commitError) return new Response("precondition failed", { status: this.commitError });
      if (url.endsWith(":batchWrite") || url.endsWith(":commit")) return this.json({});
      if (url.endsWith(":runQuery")) {
        // Root queries post to `.../documents:runQuery`, nested ones to `.../documents/<parent>:runQuery`.
        const parent = url === `${FS}:runQuery` ? "" : url.slice(FS.length + 1, -":runQuery".length);
        const q = (body as any).structuredQuery;
        const rows = this.queryRows ? this.queryRows(parent, q) : this.devices(parent, q.limit);
        return this.json(
          rows.length === 0
            ? [{ readTime: "2026-01-01T00:00:00Z" }]
            : rows.map((r) => ({ document: this.toRest(r.path, r.fields) })),
        );
      }
      const path = decodeURIComponent(url.slice(FS.length + 1));
      const fields = this.docs.get(path);
      return fields ? this.json(this.toRest(path, fields)) : new Response("not found", { status: 404 });
    }
    throw new Error(`Unexpected request: ${method} ${url}`);
  }

  private toRest(path: string, fields: Fields) {
    return {
      name: `${ROOT}/${path}`,
      updateTime: "2026-12-01T00:00:00.000000Z",
      fields: Object.fromEntries(Object.entries(fields).map(([k, v]) => [k, encode(v)])),
    };
  }

  private devices(parent: string, limit?: number): Row[] {
    const prefix = `${parent}/devices/`;
    const rows = [...this.docs.entries()]
      .filter(([p]) => p.startsWith(prefix) && !p.slice(prefix.length).includes("/"))
      .map(([path, fields]) => ({ path, fields }))
      .sort((a, b) => +(b.fields.updatedAt as Date) - +(a.fields.updatedAt as Date));
    return rows.slice(0, limit ?? rows.length);
  }
}

/** A POST to the Worker with a valid ID token for `uid` (pass `token: null` for none). */
export async function post(path: string, body: unknown, opts: { uid?: string; token?: string | null } = {}): Promise<Request> {
  const headers: Record<string, string> = { "Content-Type": "application/json" };
  const token = opts.token === undefined ? await idToken(opts.uid ?? "alice") : opts.token;
  if (token) headers.Authorization = `Bearer ${token}`;
  return new Request(`https://worker.test${path}`, { method: "POST", headers, body: JSON.stringify(body) });
}

/** A paired, active couple c1 = alice + bob, each named, with one registered device. */
export function pairedCouple(backend: FakeBackend, status = "active"): FakeBackend {
  return backend
    .set("couples/c1", { members: ["alice", "bob"], status })
    .set("users/alice", { displayName: "Alice Smith" })
    .set("users/bob", { displayName: "Bob" })
    .set("users/alice/devices/tokA", { token: "tokA", updatedAt: new Date("2026-12-01T00:00:00Z") })
    .set("users/bob/devices/tokB", { token: "tokB", updatedAt: new Date("2026-12-01T00:00:00Z") });
}

/** Data keys FCM refuses (https://firebase.google.com/docs/cloud-messaging/concept-options#data_messages). */
export function isReservedFcmDataKey(key: string): boolean {
  return ["from", "notification", "message_type"].includes(key) || key.startsWith("google") || key.startsWith("gcm");
}
