import type { MetadataRoute } from "next";
import { pages } from "../lib/content";
export default function sitemap(): MetadataRoute.Sitemap {
  return ["", ...Object.keys(pages).filter((page) => !["login", "register", "forgot-password", "reset-password"].includes(page))]
    .map((page) => ({ url: `https://benconnect.cyou/${page}` }));
}
