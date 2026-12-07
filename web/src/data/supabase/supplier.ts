import "server-only";
/**
 * Tedarikçi paneli (kendi ürünleri, ürün kaydı, şirket profili) ve halka açık vitrin — Supabase.
 * Ürün kaydı `save_product` RPC'si (ürün + kademeler + görseller tek işlemde). Durum/silme ve şirket
 * vitrin sütunları doğrudan tablo (RLS kendi şirketiyle sınırlar). Vergi önizlemesi `resolve_duty` RPC'si
 * (estimate_landed_cost ile aynı çözüm). Doğrulama isteği RPC. Kural/hesap kopyalanmaz.
 */
import { createClient } from "@/lib/supabase/server";
import type { DataSource } from "../source";
import {
  DataError,
  type CompanyProfile,
  type DutyLookup,
  type MyProductRow,
  type PriceTier,
  type ProductImage,
  type SupplierReview,
} from "../types";
import { getContext } from "../index";
import { toDataError, unwrap } from "./errors";
import { mapProduct, mapSupplier, num, numOrNull } from "./map";

type R = Record<string, unknown>;
type PgErr = { message?: string; details?: string | null; code?: string } | null;

const db = () => createClient();
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const PRODUCT_COLS =
  "id,company_id,category_id,slug,title,description,specs,hs_code,unit,moq,fob_port,lead_time_days,units_per_carton,carton_cbm,carton_kg,sample_available,status,created_at,updated_at";
const COMPANY_COLS =
  "id,kind,name,slug,region,city,about,logo_path,cover_path,founded_year,employees_range,export_since,certifications,main_port,website,verification,verified_at,verification_requested_at";

/**
 * Tablo yazma hatası → makine kodu. Kısıt ihlalleri (23xxx) toDataError'da `unavailable`a düşer;
 * burada alan düzeyinde gösterilebilsin diye ayrılır. `details` = kısıt adı/ileti (alan eşlemesi için).
 */
function writeError(err: PgErr, fk = "invalid_input"): DataError {
  if (err?.code === "23514" || err?.code === "23502") return new DataError("invalid_input", err.message ?? null);
  if (err?.code === "23503") return new DataError(fk, err.message ?? null);
  if (err?.code === "23505") return new DataError("duplicate", err.message ?? null);
  if (err?.code === "42501") return new DataError("not_participant", err.message ?? null);
  return toDataError(err);
}
function check<T>(res: { data: T | null; error: PgErr }, fk?: string): T {
  if (res.error) throw writeError(res.error, fk);
  return res.data as T;
}

/**
 * RPC hatası: makine kodu taşıyorsa (`invalid_input`, `not_supplier`, `product_not_found` …) olduğu gibi;
 * kısıt ihlali gibi Postgres iletileri writeError'daki eşlemeye düşer.
 */
function rpcError(err: PgErr): DataError {
  return /^[a-z][a-z0-9_]{2,60}$/.test((err?.message ?? "").trim()) ? toDataError(err) : writeError(err);
}

/** Oturumdaki tedarikçi şirketi; değilse not_authenticated / not_supplier. */
async function mySupplier() {
  const ctx = await getContext();
  if (!ctx.profile) throw new DataError("not_authenticated");
  if (!ctx.company || ctx.company.kind !== "supplier") throw new DataError("not_supplier");
  return ctx.company;
}

const thumbOf = (p: string) => p.replace(/(\.[a-z0-9]+)$/i, "-thumb$1");

const mapImage = (i: R): ProductImage => ({
  id: i.id as string,
  path: i.path as string,
  thumb_path: thumbOf(i.path as string),
  sort: num(i.sort),
  credit: (i.credit as ProductImage["credit"]) ?? null,
});
const mapTierRow = (t: R): PriceTier => ({ min_qty: num(t.min_qty), unit_price_usd: num(t.unit_price_usd) });

type SupplierMethods = Pick<
  DataSource,
  | "listMyProducts"
  | "getMyProduct"
  | "saveProduct"
  | "setProductStatus"
  | "deleteProduct"
  | "lookupDuty"
  | "getMyCompany"
  | "updateMyCompany"
  | "requestVerification"
  | "getSupplierBySlug"
  | "listSuppliers"
  | "listSupplierReviews"
>;

export const supplierSupabase: SupplierMethods = {
  async listMyProducts() {
    const me = await mySupplier();
    const sb = await db();
    const rows = unwrap(
      await sb
        .from("products")
        .select(
          "id,slug,title,status,category_id,hs_code,unit,moq,fob_port,lead_time_days,units_per_carton,carton_cbm,created_at,updated_at,product_images(path,sort),price_tiers(min_qty,unit_price_usd)",
        )
        .eq("company_id", me.id)
        .order("updated_at", { ascending: false }),
    ) as unknown as R[];
    return rows.map<MyProductRow>((r) => {
      const imgs = ((r.product_images as R[] | null) ?? []).slice().sort((a, b) => num(a.sort) - num(b.sort));
      const tiers = ((r.price_tiers as R[] | null) ?? []).map(mapTierRow).sort((a, b) => a.min_qty - b.min_qty);
      return {
        id: r.id as string,
        slug: r.slug as string,
        title: (r.title as MyProductRow["title"]) ?? {},
        status: r.status as MyProductRow["status"],
        category_id: r.category_id as string,
        hs_code: (r.hs_code as string | null) ?? null,
        unit: r.unit as MyProductRow["unit"],
        moq: num(r.moq),
        fob_port: r.fob_port as string,
        lead_time_days: num(r.lead_time_days),
        image_path: (imgs[0]?.path as string | undefined) ?? null,
        image_count: imgs.length,
        tier_count: tiers.length,
        price_moq_usd: tiers[0]?.unit_price_usd ?? null,
        price_best_usd: tiers.at(-1)?.unit_price_usd ?? null,
        has_packing: numOrNull(r.units_per_carton) != null && numOrNull(r.carton_cbm) != null,
        created_at: r.created_at as string,
        updated_at: r.updated_at as string,
      };
    });
  },

  async getMyProduct(id) {
    if (!UUID.test(id)) return null;
    const me = await mySupplier();
    const sb = await db();
    const r = unwrap(
      await sb
        .from("products")
        .select(`${PRODUCT_COLS},product_images(id,path,sort,credit),price_tiers(min_qty,unit_price_usd)`)
        .eq("id", id)
        .eq("company_id", me.id)
        .maybeSingle(),
    ) as unknown as R | null;
    if (!r) return null;
    const { product_images, price_tiers, ...rest } = r;
    return {
      product: mapProduct(rest),
      images: ((product_images as R[] | null) ?? []).map(mapImage).sort((a, b) => a.sort - b.sort),
      tiers: ((price_tiers as R[] | null) ?? []).map(mapTierRow).sort((a, b) => a.min_qty - b.min_qty),
    };
  },

  /**
   * rpc('save_product', {p_id, p_product, p_tiers, p_images}) — ürün + kademeler + görseller tek işlemde;
   * kademe ve görsel listeleri tam küme olarak eşitlenir (ilk görsel kapak). Hata → hiçbiri yazılmaz.
   * Üründen çıkarılan görsellerin dosyaları depodan en iyi çabayla silinir; kalırsa bakım (run_maintenance)
   * 24 saat sonra yetim olarak temizler.
   */
  async saveProduct(input) {
    const me = await mySupplier();
    if (input.id && !UUID.test(input.id)) throw new DataError("product_not_found");
    const sb = await db();
    const res = await sb.rpc("save_product", {
      p_id: input.id as string,
      p_product: {
        category_id: input.category_id,
        title: input.title,
        description: input.description,
        specs: input.specs,
        hs_code: input.hs_code,
        unit: input.unit,
        moq: input.moq,
        fob_port: input.fob_port,
        lead_time_days: input.lead_time_days,
        units_per_carton: input.units_per_carton,
        carton_cbm: input.carton_cbm,
        carton_kg: input.carton_kg,
        sample_available: input.sample_available,
        status: input.status,
      } as never,
      p_tiers: input.tiers.map((t) => ({ min_qty: t.min_qty, unit_price_usd: t.unit_price_usd })),
      p_images: input.images,
    });
    if (res.error) throw rpcError(res.error);
    const out = res.data as R;
    const removed = ((out.removed_paths as string[] | null) ?? []).filter((p) => p.startsWith(`${me.id}/`) && !p.includes(".."));
    // Depo temizliği en iyi çaba: satırlar zaten silindi; başarısızsa dosya yetim kalır (bakım temizler).
    if (removed.length) await sb.storage.from("catalog").remove(removed.flatMap((p) => [p, thumbOf(p)]));
    return { id: out.id as string, slug: out.slug as string };
  },

  async setProductStatus(id, status) {
    if (!UUID.test(id)) throw new DataError("product_not_found");
    const me = await mySupplier();
    const sb = await db();
    if (status === "active") {
      const tiers = check(await sb.from("price_tiers").select("min_qty").eq("product_id", id)) as R[];
      if (!tiers.length) throw new DataError("no_price");
    }
    const row = check(
      await sb.from("products").update({ status }).eq("id", id).eq("company_id", me.id).select("id").maybeSingle(),
    );
    if (!row) throw new DataError("product_not_found");
  },

  async deleteProduct(id) {
    if (!UUID.test(id)) throw new DataError("product_not_found");
    const me = await mySupplier();
    const sb = await db();
    const imgs = (check(await sb.from("product_images").select("path").eq("product_id", id)) as R[]) ?? [];
    const row = check(
      await sb.from("products").delete().eq("id", id).eq("company_id", me.id).select("id").maybeSingle(),
      "product_in_use",
    );
    if (!row) throw new DataError("product_not_found");
    const paths = imgs.map((i) => i.path as string).filter((p) => p.startsWith(`${me.id}/`));
    if (paths.length) await sb.storage.from("catalog").remove(paths.flatMap((p) => [p, thumbOf(p)]));
  },

  /**
   * rpc('resolve_duty', {p_hs_code, p_category}) — private.duty_resolve (estimate_landed_cost ile aynı
   * kaynak): duty_rates_hs en uzun önek → fasıl (GTİP ilk 2 hane, yoksa kategori faslı) → varsayılan.
   * Yalnız formdaki önizleme içindir; maliyet hesabı her zaman estimate_landed_cost'tan gelir.
   */
  async lookupDuty(hsCode, categoryId) {
    const sb = await db();
    const code = hsCode && /^[0-9]{4,12}$/.test(hsCode) ? hsCode : null;
    const r = unwrap(
      await sb.rpc("resolve_duty", {
        p_hs_code: code as string,
        ...(categoryId && UUID.test(categoryId) ? { p_category: categoryId } : {}),
      }),
    ) as R;
    return {
      basis: r.basis as DutyLookup["basis"],
      hs_prefix: (r.hs_prefix as string | null) ?? null,
      chapter: (r.chapter as string | null) ?? null,
      duty_pct: num(r.duty_pct),
      range_low: num(r.range_low),
      range_high: num(r.range_high),
      confidence: ((r.confidence as DutyLookup["confidence"] | null) ?? "none") as DutyLookup["confidence"],
    };
  },

  async getMyCompany() {
    const ctx = await getContext();
    if (!ctx.company) return null;
    const sb = await db();
    const [c, p] = await Promise.all([
      sb.from("companies").select(COMPANY_COLS).eq("id", ctx.company.id).maybeSingle(),
      sb.from("company_private").select("*").eq("company_id", ctx.company.id).maybeSingle(),
    ]);
    const row = unwrap(c) as unknown as R | null;
    if (!row) return null;
    const priv = unwrap(p) as unknown as R | null;
    return {
      company: {
        ...(row as unknown as CompanyProfile["company"]),
        about: (row.about as CompanyProfile["company"]["about"]) ?? {},
        certifications: (row.certifications as string[] | null) ?? [],
        founded_year: numOrNull(row.founded_year),
        export_since: numOrNull(row.export_since),
        verification_requested_at: (row.verification_requested_at as string | null) ?? null,
      },
      private: priv
        ? {
            tax_id: (priv.tax_id as string | null) ?? null,
            legal_name: (priv.legal_name as string | null) ?? null,
            address: (priv.address as string | null) ?? null,
            verification_note: (priv.verification_note as string | null) ?? null,
            verification_request_note: (priv.verification_request_note as string | null) ?? null,
          }
        : null,
    };
  },

  async updateMyCompany(input) {
    const ctx = await getContext();
    if (!ctx.profile) throw new DataError("not_authenticated");
    if (!ctx.company) throw new DataError("not_onboarded");
    const cid = ctx.company.id;
    const sb = await db();
    const prev = unwrap(await sb.from("companies").select("logo_path,cover_path").eq("id", cid).single()) as R;
    for (const p of [input.logo_path, input.cover_path]) {
      if (p && (!p.startsWith(`${cid}/`) || p.includes(".."))) throw new DataError("invalid_input", "media");
    }
    const patch: Record<string, unknown> = {
      name: input.name,
      region: input.region,
      city: input.city,
      about: input.about,
      founded_year: input.founded_year,
      employees_range: input.employees_range,
      export_since: input.export_since,
      certifications: input.certifications,
      main_port: input.main_port,
      website: input.website,
    };
    if (input.logo_path !== undefined) patch.logo_path = input.logo_path;
    if (input.cover_path !== undefined) patch.cover_path = input.cover_path;
    const row = check(await sb.from("companies").update(patch as never).eq("id", cid).select("id").maybeSingle());
    if (!row) throw new DataError("not_participant");
    check(
      await sb
        .from("company_private")
        .update({ tax_id: input.tax_id, legal_name: input.legal_name, address: input.address })
        .eq("company_id", cid),
    );
    // Değişen logo/kapak: eski dosya depodan silinir (en iyi çaba).
    const stale = (["logo_path", "cover_path"] as const)
      .filter((k) => input[k] !== undefined && prev[k] && prev[k] !== input[k])
      .map((k) => prev[k] as string)
      .filter((p) => p.startsWith(`${cid}/`));
    if (stale.length) await sb.storage.from("company").remove(stale);
  },

  async requestVerification(note) {
    const sb = await db();
    unwrap(await sb.rpc("request_verification" as never, { p_note: note ?? undefined } as never));
  },

  async getSupplierBySlug(slug) {
    const sb = await db();
    const r = unwrap(await sb.from("supplier_directory").select("*").eq("slug", slug).maybeSingle()) as R | null;
    return r ? mapSupplier(r) : null;
  },

  async listSuppliers(filter) {
    const sb = await db();
    let q = sb.from("supplier_directory").select("*");
    if (filter?.category) q = q.contains("category_slugs", [filter.category]);
    const rows = (unwrap(await q) as R[]).map(mapSupplier);
    const rank = (v: string) => (v === "verified" ? 0 : v === "pending" ? 1 : 2);
    return rows.sort(
      (a, b) =>
        rank(a.verification) - rank(b.verification) ||
        b.product_count - a.product_count ||
        (b.rating_avg ?? 0) - (a.rating_avg ?? 0) ||
        a.name.localeCompare(b.name),
    );
  },

  async listSupplierReviews(companyId, limit = 10) {
    const sb = await db();
    const rows = unwrap(
      await sb
        .from("supplier_reviews")
        .select("*")
        .eq("supplier_company_id", companyId)
        .order("created_at", { ascending: false })
        .limit(limit),
    ) as R[];
    return rows.map<SupplierReview>((r) => ({
      id: r.id as string,
      supplier_company_id: r.supplier_company_id as string,
      rating: num(r.rating),
      comment: (r.comment as string | null) ?? "",
      created_at: r.created_at as string,
      buyer_region: (r.buyer_region as string | null) ?? null,
    }));
  },
};
