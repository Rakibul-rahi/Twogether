import { Env } from "./google";

async function digest(algorithm: "SHA-1" | "SHA-256", text: string): Promise<Uint8Array> {
  return new Uint8Array(await crypto.subtle.digest(algorithm, new TextEncoder().encode(text)));
}

async function sha1Hex(text: string): Promise<string> {
  return [...(await digest("SHA-1", text))].map((b) => b.toString(16).padStart(2, "0")).join("");
}

/** Cloudinary request signature: sorted `key=value` pairs joined by `&`, plus the API secret. */
async function sign(params: Record<string, string>, secret: string): Promise<string> {
  const toSign = Object.keys(params).sort().map((k) => `${k}=${params[k]}`).join("&");
  return sha1Hex(toSign + secret);
}

export type ResourceType = "image" | "video";

/**
 * Every new upload is stored with Cloudinary's `authenticated` delivery type: its files can only be
 * delivered through a URL this Worker signed (see [signedDeliveryUrl]), never by guessing or editing a URL.
 * Assets from before the switch are still `upload` (public) until the migration script moves them.
 */
export const DELIVERY_TYPE = "authenticated";

/** What a stored photo may be. The phone's camera formats plus PNG (doodles). */
const IMAGE_FORMATS = "jpg,jpeg,png,webp,heic,heif,avif";
const VIDEO_FORMATS = "mp4,mov,m4v,webm,3gp";

/**
 * Applied by Cloudinary before it stores an image ("incoming transformation"), so the stored file is the
 * result: at most 2560 px on its longest side, and with every bit of metadata (EXIF, IPTC, XMP: the GPS
 * position, camera serial number, time taken) removed, even when no resize is needed.
 */
const IMAGE_INCOMING = "c_limit,w_2560,h_2560,fl_force_strip";

/**
 * Everything the app needs for one signed, direct upload to a fixed public_id.
 * If `MEDIA_TAG` is set (the dev Worker), every upload is tagged with it as part of the signed request, so
 * test media sharing a cloud with production is easy to find and delete in the Media Library.
 */
export async function signUpload(env: Env, publicId: string, resourceType: ResourceType) {
  const timestamp = String(Math.floor(Date.now() / 1000));
  const params: Record<string, string> = {
    public_id: publicId,
    timestamp,
    overwrite: "false",
    type: DELIVERY_TYPE,
    allowed_formats: resourceType === "image" ? IMAGE_FORMATS : VIDEO_FORMATS,
  };
  if (resourceType === "image") params.transformation = IMAGE_INCOMING;
  if (env.MEDIA_TAG) params.tags = env.MEDIA_TAG;
  return {
    uploadUrl: `https://api.cloudinary.com/v1_1/${env.CLOUDINARY_CLOUD_NAME}/${resourceType}/upload`,
    fields: { ...params, api_key: env.CLOUDINARY_API_KEY, signature: await sign(params, env.CLOUDINARY_API_SECRET) },
  };
}

/** Deletes one asset, whichever delivery type it has (new ones are authenticated, older ones public). */
export async function destroy(env: Env, publicId: string, resourceType: ResourceType): Promise<void> {
  for (const type of [DELIVERY_TYPE, "upload"]) {
    const timestamp = String(Math.floor(Date.now() / 1000));
    const params = { public_id: publicId, timestamp, invalidate: "true", type };
    const body = new URLSearchParams({
      ...params,
      api_key: env.CLOUDINARY_API_KEY,
      signature: await sign(params, env.CLOUDINARY_API_SECRET),
    });
    const res = await fetch(
      `https://api.cloudinary.com/v1_1/${env.CLOUDINARY_CLOUD_NAME}/${resourceType}/destroy`,
      { method: "POST", body },
    );
    if (!res.ok) throw new Error(`Cloudinary destroy: ${res.status} ${await res.text()}`);
    const out = (await res.json().catch(() => ({}))) as { result?: string };
    if (out.result !== "not found") return; // deleted (or an answer we can't improve on by trying the other type)
  }
}

/** Deletes every image and video under a folder prefix, both delivery types (Admin API). */
export async function deletePrefix(env: Env, prefix: string): Promise<void> {
  const auth = "Basic " + btoa(`${env.CLOUDINARY_API_KEY}:${env.CLOUDINARY_API_SECRET}`);
  for (const type of ["image", "video"] as const) {
    for (const delivery of ["upload", DELIVERY_TYPE]) {
      const url = `https://api.cloudinary.com/v1_1/${env.CLOUDINARY_CLOUD_NAME}/resources/${type}/${delivery}` +
        `?prefix=${encodeURIComponent(prefix)}`;
      const res = await fetch(url, { method: "DELETE", headers: { Authorization: auth } });
      if (!res.ok) throw new Error(`Cloudinary delete prefix: ${res.status} ${await res.text()}`);
    }
  }
}

// ---- Delivery ---------------------------------------------------------------------------------

/** What the app stored for an asset: its cloud, resource type and public_id. */
export interface MediaRef {
  cloud: string;
  resourceType: ResourceType;
  publicId: string;
}

/**
 * Reads a stored media URL. Documents keep an unsigned locator such as
 * `https://res.cloudinary.com/<cloud>/image/authenticated/v123/couples/c1/moments/m1/media.jpg`
 * (older ones say `/upload/`); only the public_id matters, the delivery type is always the current one.
 * Anything else (another host, transformations, odd characters) is refused with null.
 */
export function parseMediaUrl(url: unknown): MediaRef | null {
  if (typeof url !== "string" || url.length > 500) return null;
  const m = /^https:\/\/res\.cloudinary\.com\/([A-Za-z0-9_-]+)\/(image|video)\/(?:upload|authenticated)\/(?:s--[A-Za-z0-9_-]{8,32}--\/)?(?:v\d+\/)?((?:couples|users)\/[A-Za-z0-9_-]+(?:\/[A-Za-z0-9_-]+)+?)(?:\.[A-Za-z0-9]{1,5})?$/.exec(url);
  if (!m) return null;
  return { cloud: m[1], resourceType: m[2] as ResourceType, publicId: m[3] };
}

/** How the app wants to see an image. Widths are rounded up to a few sizes so copies are shared and cached. */
export interface Variant {
  width?: number;
  square?: boolean;
  face?: boolean;
}

const WIDTHS = [240, 480, 720, 960, 1280, 1600];

/**
 * The transformation for an image variant. Every image is delivered through one: the stored original is never
 * handed out (older uploads still carry their camera metadata; a transformed copy never does).
 */
export function imageTransformation(v: Variant): string {
  const want = typeof v.width === "number" && Number.isFinite(v.width) ? v.width : 1600;
  const w = WIDTHS.find((x) => x >= want) ?? WIDTHS[WIDTHS.length - 1];
  return v.square ? `c_fill,${v.face ? "g_face," : ""}w_${w},h_${w},q_auto,f_auto` : `c_limit,w_${w},q_auto,f_auto`;
}

/**
 * Cloudinary's delivery URL signature, exactly as its documentation describes it: the part of the URL that follows
 * the signature (transformation and public_id), with the API secret appended, SHA-1, URL-safe base64, first 8
 * characters. (URLs in the Node SDK's 32-character SHA-256 style, with a `v1/` segment, were refused with 401 on our cloud.)
 */
export async function urlSignature(toSign: string, secret: string): Promise<string> {
  const hash = await digest("SHA-1", toSign + secret);
  return btoa(String.fromCharCode(...hash)).replace(/\//g, "_").replace(/\+/g, "-").slice(0, 8);
}

/**
 * A delivery URL for an authenticated asset, signed with the API secret. It covers the transformation and the
 * public_id, so changing either breaks it. Videos are delivered as stored (no transformation).
 */
export async function signedDeliveryUrl(env: Env, ref: MediaRef, variant: Variant = {}): Promise<string> {
  const transformation = ref.resourceType === "image" ? imageTransformation(variant) : "";
  const path = transformation ? `${transformation}/${ref.publicId}` : ref.publicId;
  const signature = await urlSignature(path, env.CLOUDINARY_API_SECRET);
  return `https://res.cloudinary.com/${env.CLOUDINARY_CLOUD_NAME}/${ref.resourceType}/${DELIVERY_TYPE}/s--${signature}--/${path}`;
}
