"use server";

import { redirect } from "next/navigation";
import { data, type Incoterm, type QuoteDraft, type QuoteDraftItem, type Unit } from "@/data";
import { isLang } from "@/i18n/config";
import { attempt, type Result } from "./result";

const INCOTERMS: Incoterm[] = ["EXW", "FOB", "CFR", "CIF"];
const UNITS: Unit[] = ["pcs", "kg", "m2", "m", "set", "box", "ton"];

export type QuoteFormState = {
  status: "idle" | "error";
  /** Arayüz alan hataları (istemci zaten denetler; JS'siz gönderimde sunucu da denetler) */
  fields?: Partial<Record<"items" | "freight" | "dest" | "valid" | "lead" | "payment", true>>;
  /** Hatalı kalem sırası (1'den) */
  item?: number;
  /** RPC makine kodu → errorText */
  code?: string;
};

const n = (v: unknown) => {
  const x = typeof v === "number" ? v : Number(String(v ?? "").trim());
  return Number.isFinite(x) ? x : NaN;
};

/**
 * send_quote. Form `payload` alanında `{quote, items}` JSON'u taşır (kalem tablosu istemcide
 * düzenlenir). Başarıda sohbete döner; teklif kartı orada görünür.
 */
export async function sendQuoteAction(_prev: QuoteFormState, formData: FormData): Promise<QuoteFormState> {
  const lang = isLang(formData.get("lang")) ? (formData.get("lang") as string) : "es";
  const conversationId = String(formData.get("conversation_id") ?? "");
  let raw: { quote?: Record<string, unknown>; items?: Record<string, unknown>[] };
  try {
    raw = JSON.parse(String(formData.get("payload") ?? "{}"));
  } catch {
    return { status: "error", code: "invalid_input" };
  }
  const q = raw.quote ?? {};
  const items: QuoteDraftItem[] = (raw.items ?? []).map((i) => ({
    product_id: typeof i.product_id === "string" && i.product_id ? i.product_id : null,
    description: String(i.description ?? "").trim().slice(0, 500),
    qty: n(i.qty),
    unit: UNITS.includes(i.unit as Unit) ? (i.unit as Unit) : "pcs",
    unit_price_usd: n(i.unit_price_usd),
    cbm: i.cbm === null || i.cbm === "" || i.cbm === undefined ? null : n(i.cbm),
  }));

  const incoterm = INCOTERMS.includes(q.incoterm as Incoterm) ? (q.incoterm as Incoterm) : "FOB";
  const draft: QuoteDraft = {
    incoterm,
    origin_port: String(q.origin_port ?? ""),
    dest_port: q.dest_port ? String(q.dest_port) : null,
    lead_time_days: Math.round(n(q.lead_time_days)),
    valid_until: String(q.valid_until ?? ""),
    payment_terms: String(q.payment_terms ?? "").trim().slice(0, 500),
    notes: String(q.notes ?? "").trim().slice(0, 2000),
    freight_usd: incoterm === "CFR" || incoterm === "CIF" ? n(q.freight_usd) : 0,
    rfq_id: typeof q.rfq_id === "string" && q.rfq_id ? q.rfq_id : null,
  };

  const fields: QuoteFormState["fields"] = {};
  if (!items.length) fields.items = true;
  const bad = items.findIndex((i) => !i.description || !(i.qty > 0) || !(i.unit_price_usd >= 0) || (i.cbm != null && !(i.cbm >= 0)));
  if (bad >= 0) fields.items = true;
  const cfr = incoterm === "CFR" || incoterm === "CIF";
  if (cfr && !(draft.freight_usd > 0)) fields.freight = true;
  if (cfr && !draft.dest_port) fields.dest = true;
  if (!/^\d{4}-\d{2}-\d{2}$/.test(draft.valid_until)) fields.valid = true;
  if (!(draft.lead_time_days >= 0)) fields.lead = true;
  if (!draft.payment_terms) fields.payment = true;
  if (Object.keys(fields).length) return { status: "error", fields, item: bad >= 0 ? bad + 1 : undefined };

  const res = await attempt(() => data().sendQuote(conversationId, draft, items));
  if (!res.ok) return { status: "error", code: res.error };
  redirect(`/${lang}/mensajes/${conversationId}`);
}

/** withdraw_quote — yalnız `sent` iken (RPC denetler). */
export async function withdrawQuoteAction(quoteId: string): Promise<Result<void>> {
  return attempt(() => data().withdrawQuote(quoteId));
}

/**
 * Tedarikçi panodan "Cotizar": start_conversation_from_rfq (+ talep sohbette yoksa kind='rfq' mesajı).
 * Konuşma id döner; istemci teklif formuna ya da sohbete gider.
 */
export async function startRfqConversationAction(rfqId: string, lang: string): Promise<Result<string>> {
  const l = isLang(lang) ? lang : "es";
  return attempt(() => data().startConversationFromRfq(rfqId, l));
}
