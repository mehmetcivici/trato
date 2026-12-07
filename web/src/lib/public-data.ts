import "server-only";
import { cacheLife } from "next/cache";
import { createClient } from "@supabase/supabase-js";
import type { Database } from "@/lib/database.types";
import { SUPABASE_KEY, SUPABASE_URL } from "@/lib/supabase/env";
import type { ImageCredit, Port } from "@/data/types";
import type { L10n } from "@/i18n/l10n";

/**
 * Oturumsuz (anon) okumalar: sitemap ve fotoğraf lisansları sayfası. Çerez okumaz, bu yüzden
 * `use cache` ile önbelleğe alınabilir. Yalnız halka açık veriyi (RLS: anon) okur.
 */
function anon() {
  return createClient<Database>(SUPABASE_URL, SUPABASE_KEY, { auth: { persistSession: false, autoRefreshToken: false } });
}

export type CreditRow = {
  kind: "product" | "category";
  /** catalog kovası yolu (küçük sürüm `thumbPath` ile). */
  path: string;
  slug: string;
  name: L10n;
  credit: ImageCredit;
};

const isCredit = (c: unknown): c is ImageCredit => typeof c === "object" && c !== null && !Array.isArray(c);

/** product_images.credit + categories.image_credit — lisans bilgisi kayıtlı tüm fotoğraflar. */
export async function listCredits(): Promise<CreditRow[]> {
  "use cache";
  cacheLife("hours");
  const sb = anon();
  const [pi, cat] = await Promise.all([
    sb.from("product_images").select("path, sort, credit, products!inner(slug, title, status)").not("credit", "is", null).order("path"),
    sb.from("categories").select("slug, name, image_path, image_credit, sort").not("image_credit", "is", null).order("sort"),
  ]);
  if (pi.error) throw new Error(pi.error.message);
  if (cat.error) throw new Error(cat.error.message);
  const rows: CreditRow[] = [];
  for (const r of pi.data ?? []) {
    const p = Array.isArray(r.products) ? r.products[0] : r.products;
    if (!p || p.status !== "active" || !isCredit(r.credit)) continue;
    rows.push({ kind: "product", path: r.path, slug: p.slug, name: p.title as L10n, credit: r.credit as ImageCredit });
  }
  for (const c of cat.data ?? []) {
    if (!c.image_path || !isCredit(c.image_credit)) continue;
    rows.push({ kind: "category", path: c.image_path, slug: c.slug, name: c.name as L10n, credit: c.image_credit as ImageCredit });
  }
  return rows;
}

export type SitemapData = {
  products: { slug: string; updated_at: string }[];
  suppliers: { slug: string; created_at: string }[];
};

/** Aktif ürünler ve vitrini olan tedarikçiler (sitemap). Sayfalı: PostgREST satır sınırı 1000. */
export async function listSitemapData(): Promise<SitemapData> {
  "use cache";
  cacheLife("hours");
  const sb = anon();
  const products: SitemapData["products"] = [];
  for (let from = 0; ; from += 1000) {
    const { data, error } = await sb.from("products").select("slug, updated_at").eq("status", "active").order("slug").range(from, from + 999);
    if (error) throw new Error(error.message);
    products.push(...(data ?? []));
    if ((data?.length ?? 0) < 1000) break;
  }
  const suppliers: SitemapData["suppliers"] = [];
  for (let from = 0; ; from += 1000) {
    const { data, error } = await sb.from("supplier_directory").select("slug, created_at, product_count").gt("product_count", 0).order("slug").range(from, from + 999);
    if (error) throw new Error(error.message);
    for (const s of data ?? []) if (s.slug) suppliers.push({ slug: s.slug, created_at: s.created_at ?? new Date(0).toISOString() });
    if ((data?.length ?? 0) < 1000) break;
  }
  return { products, suppliers };
}

/**
 * Limanlar (halka açık, nadiren değişir): istekler arası önbellekli. `getDestPort()` her sayfada (kabuk +
 * sayfa) çağrılıyor ve ana sorgulardan önce sırayla bekleniyordu; önbellekten gelince bu tur kalkar.
 */
export async function listPortsCached(): Promise<Port[]> {
  "use cache";
  cacheLife("hours");
  const { data, error } = await anon().from("ports").select("code,name,country,role,sort").order("sort");
  if (error) throw new Error(error.message);
  return (data ?? []).map((r) => ({ ...(r as Port), sort: Number(r.sort) }));
}
