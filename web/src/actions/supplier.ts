"use server";

import { redirect } from "next/navigation";
import { data, type DutyLookup, type ProductStatus, type Unit } from "@/data";
import { isLang, type Lang } from "@/i18n/config";
import type { L10n } from "@/i18n/l10n";
import {
  normalizeHs,
  parseDecimal,
  validateProduct,
  type FieldCode,
  type ProductDraft,
  type ProductField,
  type TierIssue,
} from "@/components/supplier/product-rules";
import { attempt, type Result } from "./result";

const langOf = (fd: FormData): Lang => (isLang(fd.get("lang")) ? (fd.get("lang") as Lang) : "es");
const str = (fd: FormData, k: string) => String(fd.get(k) ?? "").trim();
const all = (fd: FormData, k: string) => fd.getAll(k).map((v) => String(v));
/** Dönüş adresi yalnız kendi panelimiz (açık yönlendirme yok). */
const safeBack = (v: string, lang: Lang) => (v.startsWith(`/${lang}/proveedor/`) && !v.startsWith("//") ? v : `/${lang}/proveedor/productos`);
const withParam = (url: string, k: string, v: string) => `${url}${url.includes("?") ? "&" : "?"}${k}=${encodeURIComponent(v)}`;

const l10nOf = (o: { tr: string; es: string; en: string }): L10n => {
  const out: L10n = {};
  for (const k of ["tr", "es", "en"] as const) if (o[k].trim()) out[k] = o[k].trim();
  return out;
};

// ───────────── Ürün formu ─────────────

export type ProductFormState = {
  status: "idle" | "error";
  fields?: Partial<Record<ProductField, FieldCode>>;
  tiers?: Record<number, TierIssue[]>;
  specs?: Record<number, true>;
  /** Genel hata kodu (errorText ile) */
  code?: string;
};

/** FormData → taslak model (istemci formuyla aynı alan adları). */
function draftOf(fd: FormData): ProductDraft {
  const qty = all(fd, "tier_qty");
  const price = all(fd, "tier_price");
  const ktr = all(fd, "spec_k_tr");
  const kes = all(fd, "spec_k_es");
  const ken = all(fd, "spec_k_en");
  const sv = all(fd, "spec_v");
  return {
    title: { tr: str(fd, "title_tr"), es: str(fd, "title_es"), en: str(fd, "title_en") },
    description: { tr: str(fd, "desc_tr"), es: str(fd, "desc_es"), en: str(fd, "desc_en") },
    category: str(fd, "category"),
    hs_code: str(fd, "hs_code"),
    unit: str(fd, "unit") || "pcs",
    moq: str(fd, "moq"),
    fob_port: str(fd, "fob_port"),
    lead_time: str(fd, "lead_time"),
    sample: fd.get("sample") === "on" || fd.get("sample") === "1",
    upc: str(fd, "upc"),
    carton_cbm: str(fd, "carton_cbm"),
    carton_kg: str(fd, "carton_kg"),
    tiers: qty.map((q, i) => ({ qty: q, price: price[i] ?? "" })),
    specs: sv.map((v, i) => ({ k: { tr: ktr[i] ?? "", es: kes[i] ?? "", en: ken[i] ?? "" }, v })),
    images: all(fd, "image").filter(Boolean),
  };
}

/**
 * Ürün kaydet (yeni/düzenle). `intent`: draft → taslak, publish → yayında, save → mevcut durum korunur.
 * Doğrulama burada bağlayıcıdır (istemcideki aynı kurallar yalnız ipucu). Başarıda düzenleme sayfasına döner.
 */
export async function saveProductAction(_prev: ProductFormState, fd: FormData): Promise<ProductFormState> {
  const lang = langOf(fd);
  const intent = str(fd, "intent");
  const id = str(fd, "id") || null;
  const current = str(fd, "current_status") as ProductStatus;
  const status: ProductStatus =
    intent === "publish" ? "active" : intent === "draft" ? "draft" : (["draft", "active", "paused"] as const).includes(current as never) ? current : "draft";
  const d = draftOf(fd);
  const v = validateProduct(d, lang, status === "active");
  if (!v.ok) return { status: "error", fields: v.fields, tiers: v.tiers, specs: v.specs, code: "invalid_input" };

  const num = (s: string) => parseDecimal(s, lang);
  const tiers = d.tiers
    .filter((r) => r.qty.trim() || r.price.trim())
    .map((r) => ({ min_qty: num(r.qty)!, unit_price_usd: Math.round(num(r.price)! * 10_000) / 10_000 }));
  const res = await attempt(() =>
    data().saveProduct({
      id,
      title: l10nOf(d.title),
      description: l10nOf(d.description),
      category_id: d.category,
      hs_code: normalizeHs(d.hs_code) || null,
      unit: d.unit as Unit,
      moq: num(d.moq)!,
      fob_port: d.fob_port,
      lead_time_days: num(d.lead_time)!,
      sample_available: d.sample,
      specs: d.specs
        .filter((s) => s.k.tr.trim() && s.v.trim())
        .map((s) => ({ k: l10nOf(s.k), v: s.v.trim() })),
      units_per_carton: num(d.upc),
      carton_cbm: num(d.carton_cbm),
      carton_kg: num(d.carton_kg),
      status,
      tiers,
      images: d.images,
    }),
  );
  if (!res.ok) {
    // save_product hatası → ilgili alan (details: RPC'nin alan adı ya da kısıt iletisi)
    const det = res.details ?? "";
    const fields: ProductFormState["fields"] = {};
    if (/hs_code/.test(det)) fields.hs_code = "hs_format";
    if (/moq/.test(det)) fields.moq = "positive";
    if (/lead_time/.test(det)) fields.lead_time = "integer";
    if (/category/.test(det)) fields.category = "invalid";
    if (/fob_port/.test(det)) fields.fob_port = "invalid";
    if (/unit_price|min_qty|price_tiers/.test(det)) fields.tiers = "invalid";
    // save_product RPC'sinin alan adları (detail)
    if (/units_per_carton/.test(det)) fields.upc = "positive";
    if (/carton_cbm/.test(det)) fields.carton_cbm = "positive";
    if (/carton_kg/.test(det)) fields.carton_kg = "positive";
    if (/^specs$/.test(det)) fields.specs = "invalid";
    if (/^images$/.test(det)) fields.images = "invalid";
    return { status: "error", code: res.error, fields };
  }
  redirect(`/${lang}/proveedor/productos/${res.value.id}?guardado=${status}`);
}

/** Liste/düzenleme sayfasından durum değiştirme (JS olmadan da çalışır). */
export async function setProductStatusAction(fd: FormData) {
  const lang = langOf(fd);
  const back = safeBack(str(fd, "back"), lang);
  const status = str(fd, "status") as ProductStatus;
  if (!["draft", "active", "paused"].includes(status)) redirect(withParam(back, "error", "invalid_input"));
  const res = await attempt(() => data().setProductStatus(str(fd, "id"), status));
  redirect(res.ok ? withParam(back, "estado", status) : withParam(back, "error", res.error));
}

export async function deleteProductAction(fd: FormData) {
  const lang = langOf(fd);
  const res = await attempt(() => data().deleteProduct(str(fd, "id")));
  if (!res.ok) redirect(withParam(safeBack(str(fd, "back"), lang), "error", res.error));
  redirect(`/${lang}/proveedor/productos?eliminado=1`);
}

/** GTİP önizlemesi: hangi vergi oranı uygulanır (form içinde canlı). */
export async function dutyLookupAction(hsCode: string, categoryId: string): Promise<Result<DutyLookup>> {
  const hs = normalizeHs(hsCode);
  return attempt(() => data().lookupDuty(/^[0-9]{4,12}$/.test(hs) ? hs : null, categoryId || null));
}

// ───────────── Şirket profili ─────────────

export type CompanyField =
  | "name"
  | "founded_year"
  | "export_since"
  | "website"
  | "about"
  | "certifications"
  | "tax_id"
  | "legal_name"
  | "address";

export type CompanyFormState = {
  status: "idle" | "error" | "saved";
  fields?: Partial<Record<CompanyField, FieldCode>>;
  code?: string;
};

export async function saveCompanyAction(_prev: CompanyFormState, fd: FormData): Promise<CompanyFormState> {
  const lang = langOf(fd);
  const fields: CompanyFormState["fields"] = {};
  const yearNow = new Date().getFullYear();
  const name = str(fd, "name");
  if (name.length < 2) fields.name = "required";
  else if (name.length > 120) fields.name = "too_long";
  const year = (k: "founded_year" | "export_since") => {
    const s = str(fd, k);
    if (!s) return null;
    const n = Number(s);
    if (!Number.isInteger(n) || n < 1850 || n > yearNow) fields[k] = "invalid";
    return n;
  };
  const founded = year("founded_year");
  const exportSince = year("export_since");
  let website = str(fd, "website");
  if (website) {
    if (!/^https?:\/\//i.test(website)) website = `https://${website}`;
    try {
      const u = new URL(website);
      if (!u.hostname.includes(".") || website.length > 200) fields.website = "invalid";
    } catch {
      fields.website = "invalid";
    }
  }
  const about = { tr: str(fd, "about_tr"), es: str(fd, "about_es"), en: str(fd, "about_en") };
  if (Object.values(about).some((x) => x.length > 2000)) fields.about = "too_long";
  const certs = str(fd, "certifications")
    .split(/[,;\n]/)
    .map((c) => c.trim())
    .filter(Boolean);
  if (certs.length > 20 || certs.some((c) => c.length > 60)) fields.certifications = "too_long";
  const tax = str(fd, "tax_id");
  if (tax.length > 40) fields.tax_id = "too_long";
  if (str(fd, "legal_name").length > 200) fields.legal_name = "too_long";
  if (str(fd, "address").length > 400) fields.address = "too_long";
  if (Object.keys(fields).length) return { status: "error", fields, code: "invalid_input" };

  const media = (k: string) => {
    if (!fd.has(k)) return undefined;
    const v = str(fd, k);
    return v ? v : null;
  };
  const res = await attempt(() =>
    data().updateMyCompany({
      name,
      region: str(fd, "region") || null,
      city: str(fd, "city") || null,
      about: l10nOf(about),
      founded_year: founded,
      employees_range: str(fd, "employees_range") || null,
      export_since: exportSince,
      certifications: [...new Set(certs)],
      main_port: str(fd, "main_port") || null,
      website: website || null,
      logo_path: media("logo_path"),
      cover_path: media("cover_path"),
      tax_id: tax || null,
      legal_name: str(fd, "legal_name") || null,
      address: str(fd, "address") || null,
    }),
  );
  if (!res.ok) return { status: "error", code: res.error, fields: /name/.test(res.details ?? "") ? { name: "invalid" } : {} };
  redirect(`/${lang}/proveedor/empresa?guardado=1`);
}

/** rpc('request_verification') — arka uç dalga 4. */
export async function requestVerificationAction(fd: FormData) {
  const lang = langOf(fd);
  const note = str(fd, "note").slice(0, 2000);
  const res = await attempt(() => data().requestVerification(note || null));
  redirect(res.ok ? `/${lang}/proveedor/empresa?verificacion=1` : `/${lang}/proveedor/empresa?error=${res.error}`);
}
