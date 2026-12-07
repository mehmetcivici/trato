import "server-only";
import { readFile } from "node:fs/promises";
import path from "node:path";
import { cacheLife } from "next/cache";
import { brand } from "@/config/brand";
import type { Lang } from "@/i18n/config";
import { GUIDE_SLUGS, type GuideSlug } from "./guide-slugs";
import { parseMarkdown, type Doc } from "./markdown";

/**
 * Rehber içeriği: depo kökündeki content/<slug>/<lang>.md (derleme anında okunur, {{brand}} doldurulur).
 * Sıra rehber dizinindeki sıradır.
 */
export { GUIDE_SLUGS, isGuideSlug, type GuideSlug } from "./guide-slugs";

const CONTENT_DIR = process.env.CONTENT_DIR || path.join(process.cwd(), "..", "content");

export async function loadGuide(slug: GuideSlug, lang: Lang): Promise<Doc> {
  "use cache";
  cacheLife("max");
  const raw = await readFile(path.join(CONTENT_DIR, slug, `${lang}.md`), "utf8");
  return parseMarkdown(raw, { brand: brand.name });
}

export async function loadAllGuides(lang: Lang): Promise<{ slug: GuideSlug; doc: Doc }[]> {
  return Promise.all(GUIDE_SLUGS.map(async (slug) => ({ slug, doc: await loadGuide(slug, lang) })));
}
