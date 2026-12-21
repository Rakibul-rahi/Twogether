import { describe, expect, it } from "vitest";
import { imageTransformation, parseMediaUrl, signedDeliveryUrl } from "../src/cloudinary";
import { env } from "./helpers";

describe("signed delivery URLs", () => {
  // Reference values produced by Cloudinary's official Node SDK (cloudinary@2, `sign_url` + `long_url_signature`,
  // type "authenticated") for cloud "demo-cloud" and secret "super-secret". Changing the algorithm breaks these.
  it("match Cloudinary's own SDK, byte for byte", async () => {
    const ref = { cloud: "demo-cloud", resourceType: "image" as const, publicId: "couples/c1/moments/m1/media" };
    expect(await signedDeliveryUrl(env, ref, { width: 960 })).toBe(
      "https://res.cloudinary.com/demo-cloud/image/authenticated/s--fz_Gjcf1xUoo0pdf0tJFRTROPJCtcjhC--/c_limit,w_960,q_auto,f_auto/v1/couples/c1/moments/m1/media",
    );
    expect(await signedDeliveryUrl(env, { ...ref, resourceType: "video" })).toBe(
      "https://res.cloudinary.com/demo-cloud/video/authenticated/s--j462XLoDrJBho1Czdp5w94YsLJ1ILqBM--/v1/couples/c1/moments/m1/media",
    );
  });

  it("never hands out an image's stored original: there is always a transformation", () => {
    expect(imageTransformation({})).toBe("c_limit,w_1600,q_auto,f_auto");
    expect(imageTransformation({ width: Number.NaN })).toBe("c_limit,w_1600,q_auto,f_auto");
    expect(imageTransformation({ width: 99999 })).toBe("c_limit,w_1600,q_auto,f_auto");
  });

  it("rounds widths up to a few shared sizes, and crops squares (on a face if asked)", () => {
    expect(imageTransformation({ width: 200 })).toBe("c_limit,w_240,q_auto,f_auto");
    expect(imageTransformation({ width: 241, square: true })).toBe("c_fill,w_480,h_480,q_auto,f_auto");
    expect(imageTransformation({ width: 640, square: true, face: true })).toBe("c_fill,g_face,w_720,h_720,q_auto,f_auto");
  });
});

describe("parseMediaUrl", () => {
  it("reads the locators documents hold, old public ones and new private ones", () => {
    expect(parseMediaUrl("https://res.cloudinary.com/cl/image/upload/v1712/couples/c1/moments/m1/media.jpg")).toEqual({
      cloud: "cl", resourceType: "image", publicId: "couples/c1/moments/m1/media",
    });
    expect(parseMediaUrl("https://res.cloudinary.com/cl/video/authenticated/v1/couples/c1/moments/m1/media.mp4")).toEqual({
      cloud: "cl", resourceType: "video", publicId: "couples/c1/moments/m1/media",
    });
    expect(parseMediaUrl("https://res.cloudinary.com/cl/image/authenticated/s--abcdEFGH--/v9/users/u1/profile/p1.png")?.publicId).toBe("users/u1/profile/p1");
  });

  it("refuses anything else: other hosts, other folders, transformations, path tricks", () => {
    for (const bad of [
      null, 5, "", "http://res.cloudinary.com/cl/image/upload/couples/c1/x",
      "https://evil.com/cl/image/upload/couples/c1/x",
      "https://res.cloudinary.com/cl/image/private/couples/c1/x",
      "https://res.cloudinary.com/cl/image/upload/somewhere/else/x",
      "https://res.cloudinary.com/cl/image/upload/c_fill,w_10/couples/c1/x",
      "https://res.cloudinary.com/cl/image/upload/couples/../users/u1/profile/p",
      "https://res.cloudinary.com/cl/image/upload/couples/c1/x?y=1",
      "https://res.cloudinary.com/cl/image/upload/couples",
      "https://res.cloudinary.com/cl/image/upload/couples/c1/" + "x".repeat(500),
    ]) {
      expect(parseMediaUrl(bad), String(bad)).toBeNull();
    }
  });
});
