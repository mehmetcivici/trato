import "server-only";
/**
 * Teklif oluşturma + sipariş akışı yöntemlerinin Supabase uygulaması (orders ajanı).
 * Kullanıcı istemcisi RLS altında çalışır; iş kuralı (geçişler, yetki, tutarlar) RPC'lerdedir.
 * Özel `docs` kovasındaki ekler için imzalı URL kullanıcı istemcisiyle üretilir (docs_read politikası).
 */
import { cache } from "react";
import { createClient } from "@/lib/supabase/server";
import type { DataSource } from "../source";
import type {
  CompanySummary,
  MyRfq,
  OrderDetail,
  OrderReview,
  Payment,
  QuoteProductOption,
  RfqBoardRow,
} from "../types";
import { refineError, toDataError, unwrap } from "./errors";
import { mapConversation, mapEvent, mapOrder, mapQuote, mapRfq, num, numOrNull } from "./map";

type R = Record<string, unknown>;
const db = () => createClient();

const COMPANY_COLS = "id,kind,name,slug,country,region,city,verification,avg_response_minutes";
const SIGNED_TTL = 60 * 60;

type OrderMethodName =
  | "getQuoteComposer"
  | "listQuoteProducts"
  | "sendQuote"
  | "withdrawQuote"
  | "startConversationFromRfq"
  | "getRfq"
  | "listMyRfqs"
  | "getOrder"
  | "getOrderFlags"
  | "advanceOrder"
  | "reportPayment"
  | "confirmPayment"
  | "submitReview";

/** Oturumdaki şirket (my_context), istek başına bir kez. */
const myCompany = cache(async (): Promise<{ id: string; kind: "buyer" | "supplier" } | null> => {
  const sb = await db();
  const res = await sb.rpc("my_context");
  if (res.error) throw toDataError(res.error);
  const c = (res.data as { company?: { id: string; kind: "buyer" | "supplier" } | null } | null)?.company;
  return c ? { id: c.id, kind: c.kind } : null;
});

async function companies(ids: string[]): Promise<Map<string, CompanySummary>> {
  const uniq = [...new Set(ids.filter(Boolean))];
  if (!uniq.length) return new Map();
  const sb = await db();
  const rows = unwrap(await sb.from("companies").select(COMPANY_COLS).in("id", uniq)) as R[];
  return new Map(
    rows.map((r) => [r.id as string, { ...(r as unknown as CompanySummary), avg_response_minutes: numOrNull(r.avg_response_minutes) }]),
  );
}

const unknownCompany = (id: string, kind: "buyer" | "supplier"): CompanySummary => ({
  id,
  kind,
  name: "—",
  slug: "",
  country: kind === "buyer" ? "VE" : "TR",
  region: null,
  city: null,
  verification: "none",
  avg_response_minutes: null,
});

const mapPayment = (r: R): Payment => ({ ...(r as unknown as Payment), amount_usd: num(r.amount_usd) });

/** Özel `docs` kovası yolları → imzalı URL (yol → URL). Hata olursa boş (ek bağlantısı gösterilmez). */
async function signDocs(paths: string[]): Promise<Record<string, string>> {
  const uniq = [...new Set(paths.filter(Boolean))];
  if (!uniq.length) return {};
  const sb = await db();
  const { data, error } = await sb.storage.from("docs").createSignedUrls(uniq, SIGNED_TTL);
  if (error || !data) return {};
  const out: Record<string, string> = {};
  for (const x of data) if (x.path && x.signedUrl && !x.error) out[x.path] = x.signedUrl;
  return out;
}

export const orderMethods: Pick<DataSource, OrderMethodName> = {
  async getQuoteComposer(conversationId) {
    const me = await myCompany();
    if (!me) return null;
    const sb = await db();
    const conv = unwrap(await sb.from("conversations").select("*").eq("id", conversationId).maybeSingle()) as R | null;
    if (!conv) return null;
    const c = mapConversation(conv);
    const cpId = me.kind === "buyer" ? c.supplier_company_id : c.buyer_company_id;
    const [cos, rfqMsgs] = await Promise.all([
      companies([cpId]),
      sb.from("messages").select("rfq_id, created_at").eq("conversation_id", conversationId).not("rfq_id", "is", null).order("created_at", { ascending: false }),
    ]);
    const rfqIds = [...new Set((unwrap(rfqMsgs) as R[]).map((m) => m.rfq_id as string))];
    const rfqRows = rfqIds.length ? ((unwrap(await sb.from("rfq_board").select("*").in("id", rfqIds)) as R[]).map(mapRfq)) : [];
    // sohbetteki sırayla (en yeni önce)
    const rfqs = rfqIds.map((id) => rfqRows.find((r) => r.id === id)).filter(Boolean) as RfqBoardRow[];
    return {
      conversation: c,
      counterpart: cos.get(cpId) ?? unknownCompany(cpId, me.kind === "buyer" ? "supplier" : "buyer"),
      viewer_role: me.kind,
      rfqs,
    };
  },

  async listQuoteProducts() {
    const me = await myCompany();
    if (!me || me.kind !== "supplier") return [];
    const sb = await db();
    const rows = unwrap(
      await sb
        .from("products")
        .select("id,slug,title,unit,moq,fob_port,lead_time_days,units_per_carton,carton_cbm,status,price_tiers(min_qty,unit_price_usd)")
        .eq("company_id", me.id)
        .neq("status", "paused")
        .order("status")
        .order("updated_at", { ascending: false }),
    ) as R[];
    return rows.map<QuoteProductOption>((r) => ({
      id: r.id as string,
      slug: r.slug as string,
      title: (r.title as QuoteProductOption["title"]) ?? {},
      unit: r.unit as QuoteProductOption["unit"],
      moq: num(r.moq),
      fob_port: r.fob_port as string,
      lead_time_days: num(r.lead_time_days),
      units_per_carton: numOrNull(r.units_per_carton),
      carton_cbm: numOrNull(r.carton_cbm),
      status: r.status as QuoteProductOption["status"],
      tiers: ((r.price_tiers as R[] | null) ?? [])
        .map((t) => ({ min_qty: num(t.min_qty), unit_price_usd: num(t.unit_price_usd) }))
        .sort((a, b) => a.min_qty - b.min_qty),
    }));
  },

  async sendQuote(conversationId, quote, items) {
    const sb = await db();
    try {
      return unwrap(
        await sb.rpc("send_quote", {
          p_conversation: conversationId,
          p_quote: { ...quote, rfq_id: quote.rfq_id ?? "" } as never,
          p_items: items.map((i) => ({ ...i, product_id: i.product_id ?? "", cbm: i.cbm ?? "" })) as never,
        }),
      ) as string;
    } catch (e) {
      throw refineError("send_quote", e);
    }
  },

  async withdrawQuote(quoteId) {
    const sb = await db();
    unwrap(await sb.rpc("withdraw_quote", { p_quote: quoteId }));
  },

  async startConversationFromRfq(rfqId, lang) {
    const sb = await db();
    const conv = unwrap(await sb.rpc("start_conversation_from_rfq", { p_rfq: rfqId })) as string;
    // Talep sohbette yoksa iliştir (kind='rfq'); varsa tekrar ekleme.
    const existing = unwrap(
      await sb.from("messages").select("id").eq("conversation_id", conv).eq("rfq_id", rfqId).limit(1),
    ) as R[];
    if (!existing.length) {
      unwrap(
        await sb.rpc("send_message", {
          p_conversation: conv,
          p_body: "",
          p_lang: lang,
          p_client_id: crypto.randomUUID(),
          p_kind: "rfq",
          p_rfq: rfqId,
        }),
      );
    }
    return conv;
  },

  async getRfq(id) {
    const sb = await db();
    const r = unwrap(await sb.from("rfq_board").select("*").eq("id", id).maybeSingle()) as R | null;
    return r ? mapRfq(r) : null;
  },

  async listMyRfqs(id) {
    const me = await myCompany();
    if (!me || me.kind !== "buyer") return [];
    const sb = await db();
    let q = sb.from("rfqs").select("*").eq("buyer_company_id", me.id).order("created_at", { ascending: false });
    if (id) q = q.eq("id", id);
    const rows = unwrap(await q) as R[];
    if (!rows.length) return [];
    const qRows = unwrap(
      await sb
        .from("quotes")
        .select("id,status,total_usd,total_cbm,incoterm,created_at,conversation_id,supplier_company_id,rfq_id")
        .in("rfq_id", rows.map((r) => r.id as string))
        .order("created_at", { ascending: false }),
    ) as R[];
    const cos = await companies(qRows.map((x) => x.supplier_company_id as string));
    return rows.map<MyRfq>((r) => ({
      id: r.id as string,
      title: r.title as string,
      details: (r.details as string) ?? "",
      lang: r.lang as MyRfq["lang"],
      translations: (r.translations as MyRfq["translations"]) ?? {},
      category_id: (r.category_id as string | null) ?? null,
      qty: num(r.qty),
      unit: r.unit as MyRfq["unit"],
      target_price_usd: numOrNull(r.target_price_usd),
      dest_port: r.dest_port as string,
      needed_by: (r.needed_by as string | null) ?? null,
      status: r.status as MyRfq["status"],
      quote_count: num(r.quote_count),
      created_at: r.created_at as string,
      expires_at: r.expires_at as string,
      quotes: qRows
        .filter((x) => x.rfq_id === r.id)
        .map((x) => ({
          id: x.id as string,
          status: x.status as MyRfq["quotes"][number]["status"],
          total_usd: num(x.total_usd),
          total_cbm: num(x.total_cbm),
          incoterm: x.incoterm as MyRfq["quotes"][number]["incoterm"],
          created_at: x.created_at as string,
          conversation_id: x.conversation_id as string,
          supplier: cos.get(x.supplier_company_id as string) ?? unknownCompany(x.supplier_company_id as string, "supplier"),
        })),
    }));
  },

  async getOrder(idOrNumber) {
    const me = await myCompany();
    if (!me) return null;
    const sb = await db();
    // RLS: yalnız iki taraf görür; yabancı → null (yokluk ile aynı)
    // id ya da sipariş numarası (TRT-26-000001; sohbetteki teklif kartı numarayla bağlanır)
    const byUuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(idOrNumber);
    if (!byUuid && !/^TRT-\d{2}-\d{6}$/.test(idOrNumber)) return null;
    const row = unwrap(await sb.from("orders").select("*").eq(byUuid ? "id" : "number", idOrNumber).maybeSingle()) as R | null;
    if (!row) return null;
    const order = mapOrder(row);
    const id = order.id;
    const buyer = me.kind === "buyer";
    const cpId = buyer ? order.supplier_company_id : order.buyer_company_id;
    const [evRes, payRes, qRes, revRes, cos] = await Promise.all([
      sb.from("order_events").select("*").eq("order_id", id).order("created_at"),
      sb.from("payments").select("*").eq("order_id", id).order("reported_at"),
      sb.from("quotes").select("*, quote_items(*)").eq("id", order.quote_id).maybeSingle(),
      sb.from("reviews").select("order_id,rating,comment,created_at").eq("order_id", id).maybeSingle(),
      companies([cpId]),
    ]);
    const events = (unwrap(evRes) as R[]).map(mapEvent);
    const payments = (unwrap(payRes) as R[]).map(mapPayment);
    const qRow = unwrap(qRes) as R | null;
    const quote = qRow ? mapQuote(qRow, order.number) : null;
    const rev = unwrap(revRes) as R | null;
    const review: OrderReview | null = rev ? { ...(rev as unknown as OrderReview), rating: num(rev.rating) } : null;

    const [frRes, urls] = await Promise.all([
      quote?.dest_port
        ? sb
            .from("freight_rates")
            .select("transit_days")
            .eq("origin_port", quote.origin_port)
            .eq("dest_port", quote.dest_port)
            .eq("container_type", "40HC")
            .order("valid_from", { ascending: false })
            .limit(1)
        : Promise.resolve({ data: [] as R[], error: null }),
      signDocs([...events.map((e) => e.attachment_path ?? ""), ...payments.map((p) => p.proof_path ?? "")]),
    ]);
    const fr = (unwrap(frRes) as R[] | null) ?? [];
    for (const p of payments) p.proof_url = p.proof_path ? (urls[p.proof_path] ?? null) : null;

    return {
      order,
      events,
      counterpart: cos.get(cpId) ?? unknownCompany(cpId, buyer ? "supplier" : "buyer"),
      quote,
      viewer_role: me.kind,
      payments,
      review,
      transit_days: fr.length ? num(fr[0].transit_days) : null,
      attachment_urls: urls,
    } satisfies OrderDetail;
  },

  async getOrderFlags() {
    const me = await myCompany();
    if (!me) return { pending_payment_orders: [], reviewed_orders: [] };
    const sb = await db();
    const [pay, rev] = await Promise.all([
      sb.from("payments").select("order_id").is("confirmed_at", null),
      sb.from("reviews").select("order_id"),
    ]);
    return {
      pending_payment_orders: [...new Set((unwrap(pay) as R[]).map((r) => r.order_id as string))],
      reviewed_orders: (unwrap(rev) as R[]).map((r) => r.order_id as string),
    };
  },

  async advanceOrder(i) {
    const sb = await db();
    unwrap(
      await sb.rpc("advance_order", {
        p_order: i.order_id,
        p_status: i.status,
        p_note: i.note ?? "",
        p_attachment_path: i.attachment_path ?? undefined,
        p_vessel: i.vessel ?? undefined,
        p_bl_number: i.bl_number ?? undefined,
      }),
    );
  },

  async reportPayment(i) {
    const sb = await db();
    try {
      return unwrap(
        await sb.rpc("report_payment", {
          p_order: i.order_id,
          p_method: i.method,
          p_amount_usd: i.amount_usd,
          p_reference: i.reference,
          p_proof_path: i.proof_path ?? undefined,
        }),
      ) as string;
    } catch (e) {
      // invalid_input + amount_usd → amount_exceeds_balance (kalan bakiyenin %10 fazlası aşıldı)
      throw refineError("report_payment", e);
    }
  },

  async confirmPayment(paymentId) {
    const sb = await db();
    unwrap(await sb.rpc("confirm_payment", { p_payment: paymentId }));
  },

  async submitReview(orderId, rating, comment) {
    const sb = await db();
    unwrap(await sb.rpc("submit_review", { p_order: orderId, p_rating: rating, p_comment: comment }));
  },
};
