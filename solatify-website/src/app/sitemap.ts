import type { MetadataRoute } from "next";
import { languages, paths, type Locale } from "@/lib/languages";

const address = (locale: Locale) => new URL(paths[locale], "https://solatify.my.id").href;

export default function sitemap(): MetadataRoute.Sitemap {
  const locales = Object.keys(languages) as Locale[];
  return locales.map((locale) => ({
    url: address(locale),
    lastModified: new Date(),
    changeFrequency: "weekly",
    priority: 1,
    alternates: { languages: Object.fromEntries(locales.map((other) => [other, address(other)])) }
  }));
}
