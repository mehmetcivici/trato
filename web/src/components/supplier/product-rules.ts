/**
 * Ürün formu kuralları — saf işlevler; hem istemci formu (canlı ipucu) hem sunucu eylemi (bağlayıcı
 * doğrulama) kullanır. Hata değerleri makine kodudur; metin sözlükte (`t.sellerForm.err`).
 */
import type { Lang } from "@/i18n/config";

export const UNITS = ["pcs", "kg", "m2", "m", "set", "box", "ton"] as const;
export const MAX_TIERS = 10;
export const MAX_SPECS = 30;
export const MAX_IMAGES = 12;
/** reference_data().constants.usable_cbm["40HC"] — ürün sayfasıyla aynı değer */
export const USABLE_CBM_40HC = 68;
/** 40HC'nin yaklaşık azami yükü (kg); hatta ve konteynere göre değişir — yalnız uyarı için. */
export const PAYLOAD_KG_40HC = 26_500;

/** Ortak kural `@/lib/decimal` içinde (talep, teklif, ödeme formlarıyla ve Flutter'la aynı). */
export { parseDecimal } from "@/lib/decimal";
import { parseDecimal } from "@/lib/decimal";

/** Formda gösterim: dilin ondalık ayırıcısı, binlik ayırıcı yok (yeniden okunabilir kalsın). */
export function formatInput(n: number | null | undefined, lang: Lang): string {
  if (n == null || Number.isNaN(n)) return "";
  const s = String(Number(n.toFixed(4)));
  return lang === "en" ? s : s.replace(".", ",");
}

/** GTİP: nokta/boşluk atılır; 4–12 hane. */
export function normalizeHs(raw: string | null | undefined): string {
  return String(raw ?? "").replace(/[\s.\-]/g, "");
}

export type FieldCode =
  | "required"
  | "too_long"
  | "invalid"
  | "positive"
  | "integer"
  | "hs_format"
  | "need_tier"
  | "too_many";

export type TierIssue = "qty" | "price" | "order_qty" | "order_price" | "first_moq";

export type ProductField =
  | "title_tr"
  | "title_es"
  | "title_en"
  | "desc"
  | "category"
  | "hs_code"
  | "unit"
  | "moq"
  | "fob_port"
  | "lead_time"
  | "upc"
  | "carton_cbm"
  | "carton_kg"
  | "tiers"
  | "specs"
  | "images";

export interface ProductDraft {
  title: { tr: string; es: string; en: string };
  description: { tr: string; es: string; en: string };
  category: string;
  hs_code: string;
  unit: string;
  moq: string;
  fob_port: string;
  lead_time: string;
  sample: boolean;
  upc: string;
  carton_cbm: string;
  carton_kg: string;
  tiers: { qty: string; price: string }[];
  specs: { k: { tr: string; es: string; en: string }; v: string }[];
  images: string[];
}

export interface ProductValidation {
  fields: Partial<Record<ProductField, FieldCode>>;
  tiers: Record<number, TierIssue[]>;
  specs: Record<number, true>;
  ok: boolean;
}

const posOrNull = (v: number | null) => v == null || (Number.isFinite(v) && v > 0);

/** Kademeleri sırayla denetler: miktar artan, fiyat azalan, ilk kademe = MOQ. Boş satırlar atlanır. */
export function checkTiers(tiers: ProductDraft["tiers"], moq: number | null, lang: Lang): Record<number, TierIssue[]> {
  const out: Record<number, TierIssue[]> = {};
  let prev: { q: number; p: number } | null = null;
  let first = true;
  tiers.forEach((row, i) => {
    if (!row.qty.trim() && !row.price.trim()) return;
    const q = parseDecimal(row.qty, lang);
    const p = parseDecimal(row.price, lang);
    const issues: TierIssue[] = [];
    if (q == null || !Number.isFinite(q) || q <= 0) issues.push("qty");
    if (p == null || !Number.isFinite(p) || p <= 0) issues.push("price");
    if (q != null && Number.isFinite(q) && q > 0) {
      if (first && moq != null && Number.isFinite(moq) && moq > 0 && q !== moq) issues.push("first_moq");
      if (prev && q <= prev.q) issues.push("order_qty");
    }
    if (prev && p != null && Number.isFinite(p) && p > 0 && p >= prev.p) issues.push("order_price");
    if (issues.length) out[i] = issues;
    if (q != null && p != null && Number.isFinite(q) && Number.isFinite(p)) prev = { q, p };
    first = false;
  });
  return out;
}

/** Tam doğrulama. `publish` → en az bir kademe zorunlu. */
export function validateProduct(d: ProductDraft, lang: Lang, publish: boolean): ProductValidation {
  const fields: ProductValidation["fields"] = {};
  const title = d.title.tr.trim();
  if (!title) fields.title_tr = "required";
  else if (title.length > 160) fields.title_tr = "too_long";
  if (d.title.es.trim().length > 160) fields.title_es = "too_long";
  if (d.title.en.trim().length > 160) fields.title_en = "too_long";
  if ([d.description.tr, d.description.es, d.description.en].some((x) => x.length > 4000)) fields.desc = "too_long";
  if (!d.category) fields.category = "required";
  const hs = normalizeHs(d.hs_code);
  if (hs && !/^[0-9]{4,12}$/.test(hs)) fields.hs_code = "hs_format";
  if (!(UNITS as readonly string[]).includes(d.unit)) fields.unit = "invalid";
  const moq = parseDecimal(d.moq, lang);
  if (moq == null) fields.moq = "required";
  else if (!Number.isFinite(moq) || moq <= 0 || moq >= 1e10) fields.moq = "positive";
  if (!d.fob_port) fields.fob_port = "required";
  const lead = parseDecimal(d.lead_time, lang);
  if (lead == null) fields.lead_time = "required";
  else if (!Number.isInteger(lead) || lead < 0 || lead > 365) fields.lead_time = "integer";
  const upc = parseDecimal(d.upc, lang);
  if (!posOrNull(upc) || (upc ?? 0) >= 1e8) fields.upc = "positive";
  const cbm = parseDecimal(d.carton_cbm, lang);
  if (!posOrNull(cbm) || (cbm ?? 0) >= 1e4) fields.carton_cbm = "positive";
  const kg = parseDecimal(d.carton_kg, lang);
  if (!posOrNull(kg) || (kg ?? 0) >= 1e6) fields.carton_kg = "positive";

  const tiers = checkTiers(d.tiers, moq, lang);
  const filled = d.tiers.filter((r) => r.qty.trim() || r.price.trim());
  if (filled.length > MAX_TIERS) fields.tiers = "too_many";
  else if (publish && filled.length === 0) fields.tiers = "need_tier";

  const specs: Record<number, true> = {};
  d.specs.forEach((s, i) => {
    const anyKey = s.k.tr.trim() || s.k.es.trim() || s.k.en.trim();
    if (!anyKey && !s.v.trim()) return;
    if (!s.k.tr.trim() || !s.v.trim() || s.v.length > 200 || s.k.tr.length > 80) specs[i] = true;
  });
  if (d.specs.length > MAX_SPECS) fields.specs = "too_many";
  if (d.images.length > MAX_IMAGES) fields.images = "too_many";

  const ok = !Object.keys(fields).length && !Object.keys(tiers).length && !Object.keys(specs).length;
  return { fields, tiers, specs, ok };
}

/** 40HC sığma hesabı (hacim ve yaklaşık azami yük). Yalnız önizleme; maliyet hesabı veritabanında. */
export function containerFit(upc: number | null, cbm: number | null, kg: number | null) {
  if (!cbm || !(cbm > 0)) return null;
  const byVolume = Math.floor(USABLE_CBM_40HC / cbm);
  const byWeight = kg && kg > 0 ? Math.floor(PAYLOAD_KG_40HC / kg) : null;
  const cartons = byWeight != null ? Math.min(byVolume, byWeight) : byVolume;
  return {
    cartons,
    byVolume,
    weightLimited: byWeight != null && byWeight < byVolume,
    units: upc && upc > 0 ? cartons * upc : null,
    kg: kg && kg > 0 ? cartons * kg : null,
  };
}
