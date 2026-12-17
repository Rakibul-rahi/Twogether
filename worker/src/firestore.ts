import { Env, googleAccessToken } from "./google";

/** Minimal Firestore REST client (admin access through the service account, so rules don't apply). */

type Value =
  | { nullValue: null }
  | { stringValue: string }
  | { booleanValue: boolean }
  | { integerValue: string }
  | { doubleValue: number }
  | { timestampValue: string }
  | { arrayValue: { values?: Value[] } }
  | { mapValue: { fields?: Record<string, Value> } }
  | Record<string, unknown>;

export type Doc = Record<string, unknown> & { _name: string; _id: string; _updateTime?: string };

function decode(v: Value): unknown {
  if ("stringValue" in v) return v.stringValue;
  if ("booleanValue" in v) return v.booleanValue;
  if ("integerValue" in v) return Number(v.integerValue);
  if ("doubleValue" in v) return v.doubleValue;
  if ("timestampValue" in v) return new Date(v.timestampValue as string);
  if ("arrayValue" in v) return ((v.arrayValue as { values?: Value[] }).values ?? []).map(decode);
  if ("mapValue" in v) return decodeFields((v.mapValue as { fields?: Record<string, Value> }).fields);
  return null;
}

function decodeFields(fields: Record<string, Value> | undefined): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(fields ?? {})) out[k] = decode(v);
  return out;
}

function toDoc(raw: { name: string; updateTime?: string; fields?: Record<string, Value> }): Doc {
  return { ...decodeFields(raw.fields), _name: raw.name, _id: raw.name.split("/").pop()!, _updateTime: raw.updateTime };
}

export function encode(v: unknown): Value {
  if (v === null || v === undefined) return { nullValue: null };
  if (typeof v === "string") return { stringValue: v };
  if (typeof v === "boolean") return { booleanValue: v };
  if (typeof v === "number") return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(encode) } };
  if (typeof v === "object") {
    return { mapValue: { fields: Object.fromEntries(Object.entries(v as Record<string, unknown>).map(([k, x]) => [k, encode(x)])) } };
  }
  throw new Error(`Cannot encode ${typeof v}`);
}

export class Firestore {
  readonly root: string;

  constructor(private readonly env: Env) {
    this.root = `projects/${env.FIREBASE_PROJECT_ID}/databases/(default)/documents`;
  }

  private async call(url: string, init: RequestInit = {}): Promise<Response> {
    const token = await googleAccessToken(this.env);
    return fetch(url, {
      ...init,
      headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json", ...init.headers },
    });
  }

  async get(path: string): Promise<Doc | null> {
    const res = await this.call(`https://firestore.googleapis.com/v1/${this.root}/${path}`);
    if (res.status === 404) return null;
    if (!res.ok) throw new Error(`Firestore get ${path}: ${res.status} ${await res.text()}`);
    return toDoc(await res.json());
  }

  /** Runs a structured query under `parent` (a document path, or "" for the database root). */
  async query(parent: string, structuredQuery: unknown): Promise<Doc[]> {
    const base = parent ? `${this.root}/${parent}` : this.root;
    const res = await this.call(`https://firestore.googleapis.com/v1/${base}:runQuery`, {
      method: "POST",
      body: JSON.stringify({ structuredQuery }),
    });
    if (!res.ok) throw new Error(`Firestore query: ${res.status} ${await res.text()}`);
    const rows = (await res.json()) as { document?: { name: string; updateTime?: string; fields?: Record<string, Value> } }[];
    return rows.filter((r) => r.document).map((r) => toDoc(r.document!));
  }

  /** Applies up to 500 writes (not atomic). `writes` use the REST Write shape. */
  async batchWrite(writes: unknown[]): Promise<void> {
    if (writes.length === 0) return;
    const res = await this.call(
      `https://firestore.googleapis.com/v1/projects/${this.env.FIREBASE_PROJECT_ID}/databases/(default)/documents:batchWrite`,
      { method: "POST", body: JSON.stringify({ writes }) },
    );
    if (!res.ok) throw new Error(`Firestore batchWrite: ${res.status} ${await res.text()}`);
  }

  /** Applies all writes atomically (all or none). A write can carry a `currentDocument` precondition. */
  async commit(writes: unknown[]): Promise<void> {
    if (writes.length === 0) return;
    const res = await this.call(
      `https://firestore.googleapis.com/v1/projects/${this.env.FIREBASE_PROJECT_ID}/databases/(default)/documents:commit`,
      { method: "POST", body: JSON.stringify({ writes }) },
    );
    if (!res.ok) throw new Error(`Firestore commit: ${res.status} ${await res.text()}`);
  }

  /** Full resource name for a relative path, as REST writes need. */
  name(path: string): string {
    return `${this.root}/${path}`;
  }
}

/** Equality / comparison filter for structured queries. */
export function where(field: string, op: string, value: unknown) {
  return { fieldFilter: { field: { fieldPath: field }, op, value: encode(value) } };
}

export function and(...filters: unknown[]) {
  return { compositeFilter: { op: "AND", filters } };
}
