"use server";

import { redirect } from "next/navigation";
import { data, type Unit } from "@/data";
import { isLang } from "@/i18n/config";
import { parseDecimal } from "@/lib/decimal";
import { attempt } from "./result";

export type RfqFormState = {
  status: "idle" | "error";
  errors?: Partial<Record<"title" | "qty" | "target", true>>;
  /** Genel hata kodu (errorText ile) */
  code?: string;
  /** Hata dönüşünde girilen değerler (React 19 form sıfırlaması alanları boşaltmasın; defaultValue) */
  values?: Partial<Record<"title" | "details" | "category" | "qty" | "unit" | "target" | "dest" | "needed_by", string>>;
  /** Her dönüşte değişir: form yeniden kurulur, defaultValue'lar uygulanır */
  nonce?: number;
};

const FIELDS = ["title", "details", "category", "qty", "unit", "target", "dest", "needed_by"] as const;
const echo = (fd: FormData): RfqFormState["values"] =>
  Object.fromEntries(FIELDS.map((k) => [k, String(fd.get(k) ?? "").slice(0, 4000)]));

/** Talep oluşturma (rfqs insert; RLS: yalnız alıcı, kendi şirketi). Başarıda panoya döner ve çeviri tetiklenir. */
export async function createRfqAction(_prev: RfqFormState, formData: FormData): Promise<RfqFormState> {
  const lang = isLang(formData.get("lang")) ? (formData.get("lang") as "es" | "tr" | "en") : "es";
  const title = String(formData.get("title") ?? "").trim();
  // Ortak kural: belirsiz yazım ("1,000" en dışı, "0.4" es) sessizce başka sayıya dönmez → alan hatası
  const qty = parseDecimal(String(formData.get("qty") ?? ""), lang);
  const target = parseDecimal(String(formData.get("target") ?? ""), lang);
  const errors: RfqFormState["errors"] = {};
  if (title.length < 4 || title.length > 160) errors.title = true;
  if (qty == null || !(qty > 0) || !Number.isFinite(qty)) errors.qty = true;
  if (target != null && !(target > 0 && Number.isFinite(target))) errors.target = true;
  if (Object.keys(errors).length || qty == null) return { status: "error", errors, values: echo(formData), nonce: Date.now() };
  const res = await attempt(() =>
    data().createRfq({
      title,
      details: String(formData.get("details") ?? "").slice(0, 4000), // DB kısıtı: rfqs_details_len
      lang,
      category_id: (formData.get("category") as string) || null,
      qty,
      unit: String(formData.get("unit") || "pcs") as Unit,
      target_price_usd: target,
      dest_port: String(formData.get("dest") || "VELAG"),
      needed_by: (formData.get("needed_by") as string) || null,
    }),
  );
  if (!res.ok) return { status: "error", code: res.error, values: echo(formData), nonce: Date.now() };
  redirect(`/${lang}/solicitudes?nueva=${res.value}`);
}
