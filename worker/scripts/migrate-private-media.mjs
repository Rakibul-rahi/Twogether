// One-off: moves every existing app asset from Cloudinary's public `upload` delivery type to the private
// `authenticated` type, so it can only be seen through URLs the Worker signs. Public ids stay the same, so
// Firestore documents need no change (the app reads only the public id from what they store).
//
//   CLOUDINARY_CLOUD_NAME=… CLOUDINARY_API_KEY=… CLOUDINARY_API_SECRET=… node scripts/migrate-private-media.mjs [--apply]
//
// Without --apply it only lists what it would move. Touches only `couples/` and `users/` (the app's folders).
// Needs the product owner's approval to run with --apply: it changes the shared dev/prod cloud, and app builds
// from before the switch can no longer show the moved media.
import { createHash } from "node:crypto";

const { CLOUDINARY_CLOUD_NAME: cloud, CLOUDINARY_API_KEY: key, CLOUDINARY_API_SECRET: secret } = process.env;
if (!cloud || !key || !secret) {
  console.error("Set CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY and CLOUDINARY_API_SECRET.");
  process.exit(1);
}
const apply = process.argv.includes("--apply");
const api = `https://api.cloudinary.com/v1_1/${cloud}`;
const auth = "Basic " + Buffer.from(`${key}:${secret}`).toString("base64");

function sign(params) {
  const toSign = Object.keys(params).sort().map((k) => `${k}=${params[k]}`).join("&");
  return createHash("sha1").update(toSign + secret).digest("hex");
}

/** Every public asset of one resource type under a prefix (Admin API, 500 per page). */
async function* publicAssets(resourceType, prefix) {
  let cursor;
  do {
    const q = new URLSearchParams({ prefix, max_results: "500", ...(cursor ? { next_cursor: cursor } : {}) });
    const res = await fetch(`${api}/resources/${resourceType}/upload?${q}`, { headers: { Authorization: auth } });
    if (!res.ok) throw new Error(`list ${resourceType} ${prefix}: ${res.status} ${await res.text()}`);
    const page = await res.json();
    for (const r of page.resources ?? []) yield r.public_id;
    cursor = page.next_cursor;
  } while (cursor);
}

async function makePrivate(resourceType, publicId) {
  const params = {
    from_public_id: publicId,
    to_public_id: publicId,
    type: "upload",
    to_type: "authenticated",
    invalidate: "true", // drop the public copies from the CDN cache too
    timestamp: String(Math.floor(Date.now() / 1000)),
  };
  const body = new URLSearchParams({ ...params, api_key: key, signature: sign(params) });
  const res = await fetch(`${api}/${resourceType}/rename`, { method: "POST", body });
  if (!res.ok) throw new Error(`rename ${publicId}: ${res.status} ${await res.text()}`);
}

let found = 0, moved = 0, failed = 0;
for (const resourceType of ["image", "video"]) {
  for (const prefix of ["couples/", "users/"]) {
    for await (const publicId of publicAssets(resourceType, prefix)) {
      found++;
      if (!apply) {
        console.log(`would move ${resourceType} ${publicId}`);
        continue;
      }
      try {
        await makePrivate(resourceType, publicId);
        moved++;
      } catch (e) {
        failed++;
        console.error(String(e));
      }
    }
  }
}
console.log(apply ? `Moved ${moved} of ${found} public assets (${failed} failed).` : `${found} public assets would be moved. Run again with --apply.`);
process.exit(failed ? 1 : 0);
