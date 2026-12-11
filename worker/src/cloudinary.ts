import { Env } from "./google";

async function sha1Hex(text: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-1", new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

/** Cloudinary request signature: sorted `key=value` pairs joined by `&`, plus the API secret. */
async function sign(params: Record<string, string>, secret: string): Promise<string> {
  const toSign = Object.keys(params).sort().map((k) => `${k}=${params[k]}`).join("&");
  return sha1Hex(toSign + secret);
}

export type ResourceType = "image" | "video";

/**
 * Everything the app needs for one signed, direct upload to a fixed public_id.
 * If `MEDIA_TAG` is set (the dev Worker), every upload is tagged with it as part of the signed request, so
 * test media sharing a cloud with production is easy to find and delete in the Media Library.
 */
export async function signUpload(env: Env, publicId: string, resourceType: ResourceType) {
  const timestamp = String(Math.floor(Date.now() / 1000));
  const params: Record<string, string> = { public_id: publicId, timestamp, overwrite: "false" };
  if (env.MEDIA_TAG) params.tags = env.MEDIA_TAG;
  return {
    uploadUrl: `https://api.cloudinary.com/v1_1/${env.CLOUDINARY_CLOUD_NAME}/${resourceType}/upload`,
    fields: { ...params, api_key: env.CLOUDINARY_API_KEY, signature: await sign(params, env.CLOUDINARY_API_SECRET) },
  };
}

export async function destroy(env: Env, publicId: string, resourceType: ResourceType): Promise<void> {
  const timestamp = String(Math.floor(Date.now() / 1000));
  const params = { public_id: publicId, timestamp, invalidate: "true" };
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
}

/** Deletes every image and video under a folder prefix (Admin API). */
export async function deletePrefix(env: Env, prefix: string): Promise<void> {
  const auth = "Basic " + btoa(`${env.CLOUDINARY_API_KEY}:${env.CLOUDINARY_API_SECRET}`);
  for (const type of ["image", "video"] as const) {
    const url = `https://api.cloudinary.com/v1_1/${env.CLOUDINARY_CLOUD_NAME}/resources/${type}/upload` +
      `?prefix=${encodeURIComponent(prefix)}`;
    const res = await fetch(url, { method: "DELETE", headers: { Authorization: auth } });
    if (!res.ok) throw new Error(`Cloudinary delete prefix: ${res.status} ${await res.text()}`);
  }
}
