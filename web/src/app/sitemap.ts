import type { MetadataRoute } from "next";
import { langs } from "@/i18n/config";
import { GUIDE_SLUGS } from "@/lib/guide-slugs";
import { listSitemapData } from "@/lib/public-data";
import { languageAlternates, localUrl } from "@/lib/seo";

/**
 * sitemap.xml — halka açık sayfalar × 3 dil, her girişte hreflang alternatifleri.
 * Statik sayfalar + veritabanından aktif ürünler ve tedarikçi vitrinleri (önbellek: saatlik).
 */
export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
  const { products, suppliers } = await listSitemapData();
  const entries: MetadataRoute.Sitemap = [];
  const add = (path: string, opts: { lastModified?: string; changeFrequency?: MetadataRoute.Sitemap[number]["changeFrequency"]; priority?: number } = {}) => {
    const languages = languageAlternates(path);
    for (const l of langs) entries.push({ url: localUrl(l, path), alternates: { languages }, ...opts });
  };

  add("", { changeFrequency: "daily", priority: 1 });
  add("/solicitudes", { changeFrequency: "daily", priority: 0.8 });
  add("/proveedores", { changeFrequency: "weekly", priority: 0.6 });
  add("/ayuda", { changeFrequency: "monthly", priority: 0.6 });
  for (const s of GUIDE_SLUGS) add(`/ayuda/${s}`, { changeFrequency: "monthly", priority: 0.6 });
  add("/creditos", { changeFrequency: "monthly", priority: 0.2 });
  for (const p of products) add(`/producto/${p.slug}`, { lastModified: p.updated_at, changeFrequency: "weekly", priority: 0.7 });
  for (const s of suppliers) add(`/proveedores/${s.slug}`, { lastModified: s.created_at, changeFrequency: "weekly", priority: 0.5 });
  return entries;
}
