import { createRemoteJWKSet, importPKCS8, jwtVerify, SignJWT } from "jose";

export interface Env {
  FIREBASE_PROJECT_ID: string;
  FIREBASE_CLIENT_EMAIL: string;
  FIREBASE_PRIVATE_KEY: string;
  CLOUDINARY_CLOUD_NAME: string;
  CLOUDINARY_API_KEY: string;
  CLOUDINARY_API_SECRET: string;
  /** Optional. Added as a signed Cloudinary tag on every upload, so one cloud can be shared by dev and prod. */
  MEDIA_TAG?: string;
  /**
   * Metered (Open Relay, free, no card): the app name (the `<name>` of `<name>.metered.live`) and the credential's
   * API key (dashboard: Get credential → Show API Key). Metered says this key is safe to give to clients. Used
   * first, ahead of the fixed-login and Cloudflare relays. METERED_REGION (optional) picks a region, e.g. `asia`.
   */
  METERED_APP_NAME?: string;
  METERED_API_KEY?: string;
  METERED_REGION?: string;
  /**
   * A TURN server with a fixed username and password (e.g. a free ExpressTURN account). All three secrets, or
   * none. Takes precedence over Cloudflare. TURN_STATIC_URL is like `turn:host:3478`.
   */
  TURN_STATIC_URL?: string;
  TURN_STATIC_USERNAME?: string;
  TURN_STATIC_PASSWORD?: string;
  /** Cloudflare Realtime TURN key (both secrets). Without them calls get STUN only: no relay when a direct path fails. */
  TURN_KEY_ID?: string;
  TURN_KEY_API_TOKEN?: string;
  /** Needed for TURN to be used at all: the relay is only handed out while this month's usage can be checked. */
  CF_ACCOUNT_ID?: string;
  /** A Cloudflare API token that can only read analytics (Account Analytics: Read). Secret. */
  CF_ANALYTICS_API_TOKEN?: string;
  /** Optional: stop handing out the relay above this many GB. Default 800 (Cloudflare's free allowance is 1,000). */
  TURN_MONTHLY_LIMIT_GB?: string;
}

const SCOPES = [
  "https://www.googleapis.com/auth/datastore",
  "https://www.googleapis.com/auth/firebase.messaging",
  // Deleting a person's sign-in account (POST /account/delete).
  "https://www.googleapis.com/auth/identitytoolkit",
].join(" ");

// Kept between requests while the Worker instance stays warm.
let cachedToken: { value: string; expiresAt: number } | null = null;
// The exchange in progress, if any. Callers that arrive while it runs share it instead of each signing
// their own request (a cold start reads Firestore twice in parallel, and signing is the costly part).
let inFlight: Promise<string> | null = null;

/** OAuth access token for the service account (Firestore + FCM), via a signed JWT grant. */
export function googleAccessToken(env: Env): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && cachedToken.expiresAt - 60 > now) return Promise.resolve(cachedToken.value);
  // Cleared on success and on failure, so a failed exchange is retried by the next caller.
  inFlight ??= exchangeToken(env).finally(() => {
    inFlight = null;
  });
  return inFlight;
}

async function exchangeToken(env: Env): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  // Secrets pasted from the JSON file often keep literal "\n" sequences.
  const pem = env.FIREBASE_PRIVATE_KEY.replace(/\\n/g, "\n");
  const key = await importPKCS8(pem, "RS256");
  const assertion = await new SignJWT({ scope: SCOPES })
    .setProtectedHeader({ alg: "RS256", typ: "JWT" })
    .setIssuer(env.FIREBASE_CLIENT_EMAIL)
    .setSubject(env.FIREBASE_CLIENT_EMAIL)
    .setAudience("https://oauth2.googleapis.com/token")
    .setIssuedAt(now)
    .setExpirationTime(now + 3600)
    .sign(key);

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion }),
  });
  if (!res.ok) throw new Error(`Token exchange failed: ${res.status} ${await res.text()}`);
  const json = (await res.json()) as { access_token: string; expires_in: number };
  cachedToken = { value: json.access_token, expiresAt: now + json.expires_in };
  return json.access_token;
}

const firebaseKeys = createRemoteJWKSet(
  new URL("https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com"),
);

/**
 * Verifies the Firebase ID token from the app's Authorization header. Returns the uid, whether the email is
 * confirmed, and when the person last typed their password (`auth_time`, Unix seconds; 0 if absent).
 */
export async function verifyIdToken(request: Request, env: Env): Promise<{ uid: string; emailVerified: boolean; authTime: number }> {
  const header = request.headers.get("Authorization") ?? "";
  const token = header.startsWith("Bearer ") ? header.slice(7) : "";
  if (!token) throw new HttpError(401, "Missing token");
  try {
    const { payload } = await jwtVerify(token, firebaseKeys, {
      issuer: `https://securetoken.google.com/${env.FIREBASE_PROJECT_ID}`,
      audience: env.FIREBASE_PROJECT_ID,
      algorithms: ["RS256"],
    });
    if (typeof payload.sub !== "string" || !payload.sub) throw new Error("no sub");
    const authTime = typeof payload.auth_time === "number" ? payload.auth_time : 0;
    return { uid: payload.sub, emailVerified: payload.email_verified === true, authTime };
  } catch {
    throw new HttpError(401, "Invalid token");
  }
}

export class HttpError extends Error {
  constructor(readonly status: number, message: string) {
    super(message);
  }
}
