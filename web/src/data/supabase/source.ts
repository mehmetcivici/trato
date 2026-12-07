import "server-only";
/**
 * DataSource'un Supabase uygulaması. Yalnız sunucuda (sunucu bileşeni, eylem, route handler).
 * İş kuralı ve hesap veritabanındadır; burada yalnız çağrı + numeric eşleme (map.ts) + hata
 * çevirisi (errors.ts) yapılır. Kullanıcı istemcisi RLS altında çalışır.
 */
import { createClient } from "@/lib/supabase/server";
import type { DataSource } from "../source";
import {
  DataError,
  MESSAGE_PAGE,
  type CompanySummary,
  type ConversationListItem,
  type ConversationThread,
  type Message,
  type MyContext,
  type ProductImage,
  type ProductListRow,
  type QuoteWithItems,
  type RfqBoardRow,
} from "../types";
import { accountMethods } from "./account";
import { supplierSupabase } from "./supplier";
import { orderMethods } from "./orders";
import { toDataError, unwrap } from "./errors";
import {
  mapCategory,
  mapConversation,
  mapEvent,
  mapFx,
  mapLanded,
  mapMessage,
  mapOrder,
  mapProduct,
  mapProductRow,
  mapQuote,
  mapRfq,
  mapSupplier,
  mapTier,
} from "./map";

type R = Record<string, unknown>;
const db = () => createClient();

const COMPANY_COLS = "id,kind,name,slug,country,region,city,verification,avg_response_minutes";

async function context(): Promise<MyContext> {
  const sb = await db();
  const res = await sb.rpc("my_context");
  if (res.error) throw toDataError(res.error);
  const c = (res.data ?? {}) as unknown as MyContext;
  return {
    email: c.email ?? null,
    profile: c.profile ?? null,
    company: c.company
      ? { ...c.company, avg_response_minutes: c.company.avg_response_minutes == null ? null : Number(c.company.avg_response_minutes) }
      : null,
    unread_messages: Number(c.unread_messages ?? 0),
    unread_notifications: Number(c.unread_notifications ?? 0),
  };
}

async function companies(ids: string[]): Promise<Map<string, CompanySummary>> {
  if (!ids.length) return new Map();
  const sb = await db();
  const rows = unwrap(await sb.from("companies").select(COMPANY_COLS).in("id", [...new Set(ids)])) as R[];
  return new Map(rows.map((r) => [r.id as string, { ...(r as unknown as CompanySummary), avg_response_minutes: r.avg_response_minutes == null ? null : Number(r.avg_response_minutes) }]));
}

const unknownCompany = (id: string): CompanySummary => ({
  id,
  kind: "supplier",
  name: "—",
  slug: "",
  country: "TR",
  region: null,
  city: null,
  verification: "none",
  avg_response_minutes: null,
});

export const supabaseSource: DataSource = {
  ...accountMethods,
  ...supplierSupabase,
  ...orderMethods,
  getContext: context,

  async getSession() {
    const c = await context();
    if (!c.profile) return null;
    return {
      profile: {
        id: c.profile.id,
        role: c.profile.role,
        full_name: c.profile.full_name,
        locale: c.profile.locale,
        data_saver: c.profile.data_saver,
      },
      company: c.company,
    };
  },

  async completeOnboarding(i) {
    const sb = await db();
    return unwrap(
      await sb.rpc("complete_onboarding", {
        p_role: i.role,
        p_full_name: i.full_name,
        p_company_name: i.company_name,
        p_region: i.region ?? undefined,
        p_city: i.city ?? undefined,
        p_phone: i.phone ?? undefined,
        p_locale: i.locale,
      }),
    ) as string;
  },

  async listPorts() {
    const sb = await db();
    const rows = unwrap(await sb.from("ports").select("code,name,country,role,sort").order("sort")) as R[];
    return rows.map((r) => ({ ...(r as never as { code: string; name: string; country: "TR" | "VE"; role: "origin" | "destination" }), sort: Number(r.sort) }));
  },

  async listCategories() {
    const sb = await db();
    // ürün sayısı: etkin ürünlerin kategori kimlikleri. max_rows=1000 yüzünden tek sorgu 1000'de kesiliyordu →
    // `count: "exact"` ile toplamı al, kalan 1000'lik aralıkları paralel çek (sayım RPC'si gelene kadar).
    const PAGE = 1000;
    const active = (from: number) =>
      sb.from("products").select("category_id", { count: "exact" }).eq("status", "active").order("id").range(from, from + PAGE - 1);
    const [cats, first] = await Promise.all([sb.from("categories").select("*").order("sort"), active(0)]);
    const totalActive = first.count ?? 0;
    const rest = await Promise.all(
      Array.from({ length: Math.max(0, Math.ceil(totalActive / PAGE) - 1) }, (_, i) => active((i + 1) * PAGE)),
    );
    const list = (unwrap(cats) as R[]).map(mapCategory);
    const counts = new Map<string, number>();
    for (const res of [first, ...rest])
      for (const p of unwrap(res) as R[]) counts.set(p.category_id as string, (counts.get(p.category_id as string) ?? 0) + 1);
    // alt kategorilerin sayısı üst kategoriye eklenir (list_products alt kategorileri kapsar)
    const byId = new Map(list.map((c) => [c.id, c]));
    const total = (id: string): number =>
      (counts.get(id) ?? 0) + list.filter((c) => c.parent_id === id).reduce((a, c) => a + total(c.id), 0);
    return list.map((c) => ({ ...c, product_count: byId.has(c.id) ? total(c.id) : 0 }));
  },

  async getFxRate() {
    const sb = await db();
    // yalnız USD/VES (RPC'ler ve /api/fx/refresh ile aynı süzgeç; başka çift "Bs." olarak gösterilmesin)
    const rows = unwrap(
      await sb.from("fx_rates").select("*").eq("base", "USD").eq("quote", "VES").order("fetched_at", { ascending: false }).limit(1),
    ) as R[];
    if (!rows.length) throw new DataError("unavailable", "fx");
    return mapFx(rows[0]);
  },

  async listProducts(p) {
    const sb = await db();
    const rows = unwrap(
      await sb.rpc("list_products", {
        p_dest_port: p.dest_port ?? "VELAG",
        p_query: p.query ?? undefined,
        p_category: p.category ?? undefined,
        p_supplier: p.supplier ?? undefined,
        p_sort: p.sort ?? "relevance",
        p_limit: p.limit ?? 24,
        p_offset: p.offset ?? 0,
        p_ids: p.ids ?? undefined,
      }),
    ) as unknown as R[];
    return rows.map(mapProductRow);
  },

  /** product_detail(p_slug, p_dest_port) — tek çağrı (dalga 3). */
  async getProduct(slug, destPort = "VELAG") {
    const sb = await db();
    const r = unwrap(await sb.rpc("product_detail", { p_slug: slug, p_dest_port: destPort })) as R | null;
    if (!r) return null;
    const images = ((r.images as R[] | null) ?? []).map((i) => ({
      id: i.id as string,
      path: i.path as string,
      thumb_path: (i.thumb_path as string | undefined) ?? undefined,
      sort: Number(i.sort),
      credit: (i.credit as ProductImage["credit"]) ?? null,
    }));
    return {
      product: mapProduct(r.product as R),
      images,
      tiers: ((r.tiers as R[] | null) ?? []).map(mapTier),
      supplier: mapSupplier(r.company as R),
      category: mapCategory(r.category as R),
      landed: r.landed ? mapLanded(r.landed as R) : null,
      more_from_supplier: ((r.more_from_supplier as R[] | null) ?? []).map(mapProductRow),
    };
  },

  async estimateLandedCost(productId, qty, destPort) {
    const sb = await db();
    const res = await sb.rpc("estimate_landed_cost", { p_product: productId, p_qty: qty, p_dest_port: destPort });
    return mapLanded(unwrap(res) as unknown as R);
  },

  async getSupplier(id) {
    const sb = await db();
    const r = unwrap(await sb.from("supplier_directory").select("*").eq("id", id).maybeSingle()) as R | null;
    return r ? mapSupplier(r) : null;
  },

  async listRfqs(filter) {
    const sb = await db();
    let q = sb.from("rfq_board").select("*").order("created_at", { ascending: false });
    if (filter?.category) q = q.eq("category_slug", filter.category);
    if (filter?.limit) q = q.limit(filter.limit);
    return (unwrap(await q) as R[]).map(mapRfq);
  },

  async createRfq(input) {
    const ctx = await context();
    if (!ctx.company) throw new DataError(ctx.profile ? "not_buyer" : "not_authenticated");
    if (ctx.company.kind !== "buyer") throw new DataError("not_buyer");
    const sb = await db();
    const row = unwrap(
      await sb
        .from("rfqs")
        .insert({
          buyer_company_id: ctx.company.id,
          title: input.title,
          details: input.details,
          lang: input.lang,
          category_id: input.category_id,
          qty: input.qty,
          unit: input.unit,
          target_price_usd: input.target_price_usd,
          dest_port: input.dest_port,
          needed_by: input.needed_by,
        })
        .select("id")
        .single(),
    ) as R;
    return row.id as string;
  },

  async listConversations() {
    const ctx = await context();
    if (!ctx.company) return [];
    const sb = await db();
    const rows = (unwrap(
      await sb.from("conversations").select("*").order("last_message_at", { ascending: false, nullsFirst: false }),
    ) as R[]).map(mapConversation);
    const buyer = ctx.company.kind === "buyer";
    const cos = await companies(rows.map((c) => (buyer ? c.supplier_company_id : c.buyer_company_id)));
    return rows.map<ConversationListItem>((c) => {
      const cp = buyer ? c.supplier_company_id : c.buyer_company_id;
      return { conversation: c, counterpart: cos.get(cp) ?? unknownCompany(cp), unread: buyer ? c.buyer_unread : c.supplier_unread };
    });
  },

  async getConversation(id, destPort = "VELAG", opts) {
    const ctx = await context();
    if (!ctx.company) return null;
    const sb = await db();
    const conv = unwrap(await sb.from("conversations").select("*").eq("id", id).maybeSingle()) as R | null;
    if (!conv) return null;
    const c = mapConversation(conv);
    const buyer = ctx.company.kind === "buyer";
    const cpId = buyer ? c.supplier_company_id : c.buyer_company_id;
    // max_rows=1000: artan sırayla sınırsız çekim en yenileri düşürüyordu → son N'yi yeniden eskiye çek, ters çevir.
    // N+1 satır: fazlası "daha eski var" işareti. `before`: o andan önceki pencere ("Ver mensajes anteriores").
    let mq = sb.from("messages").select("*").eq("conversation_id", id);
    if (opts?.before) mq = mq.lt("created_at", opts.before);
    const [cos, msgRows] = await Promise.all([
      companies([cpId]),
      mq.order("created_at", { ascending: false }).order("id", { ascending: false }).limit(MESSAGE_PAGE + 1),
    ]);
    const newestFirst = (unwrap(msgRows) as R[]).map(mapMessage);
    const has_older = newestFirst.length > MESSAGE_PAGE;
    const messages = newestFirst.slice(0, MESSAGE_PAGE).reverse();
    const quoteIds = [...new Set(messages.map((m) => m.quote_id).filter(Boolean) as string[])];
    const productIds = [...new Set(messages.map((m) => m.product_id).filter(Boolean) as string[])];
    const rfqIds = [...new Set(messages.map((m) => m.rfq_id).filter(Boolean) as string[])];

    const [qRes, oRes, pRows, rRes] = await Promise.all([
      quoteIds.length ? sb.from("quotes").select("*, quote_items(*)").in("id", quoteIds) : Promise.resolve({ data: [], error: null }),
      quoteIds.length ? sb.from("orders").select("quote_id, number").in("quote_id", quoteIds) : Promise.resolve({ data: [], error: null }),
      // ürün kartı mesajları: tedarikçinin list_products satırları ("puesto" değeri için)
      productIds.length
        ? supabaseSource.listProducts({ dest_port: destPort, ids: productIds, limit: 100 })
        : Promise.resolve([] as ProductListRow[]),
      rfqIds.length ? sb.from("rfq_board").select("*").in("id", rfqIds) : Promise.resolve({ data: [], error: null }),
    ]);
    const orderNo = new Map((unwrap(oRes) as R[]).map((o) => [o.quote_id as string, o.number as string]));
    const quotes: Record<string, QuoteWithItems> = {};
    for (const q of unwrap(qRes) as R[]) quotes[q.id as string] = mapQuote(q, orderNo.get(q.id as string) ?? null);
    const products: Record<string, ProductListRow> = {};
    for (const p of pRows) if (productIds.includes(p.id)) products[p.id] = p;
    const rfqs: Record<string, RfqBoardRow> = {};
    for (const r of unwrap(rRes) as R[]) rfqs[r.id as string] = mapRfq(r);

    return {
      conversation: c,
      counterpart: cos.get(cpId) ?? unknownCompany(cpId),
      viewer_role: ctx.company.kind,
      messages,
      quotes,
      products,
      rfqs,
      has_older,
    } satisfies ConversationThread;
  },

  async sendMessage(input) {
    const sb = await db();
    const row = unwrap(
      await sb.rpc("send_message", {
        p_conversation: input.conversation_id,
        p_body: input.body,
        p_lang: input.lang,
        p_client_id: input.client_id,
        p_kind: input.kind ?? "text",
        p_product: input.product_id ?? undefined,
        p_rfq: input.rfq_id ?? undefined,
        p_attachment_path: input.attachment_path ?? undefined,
        p_attachment_meta: (input.attachment_meta ?? undefined) as never,
      }),
    ) as unknown as R;
    return mapMessage(row) as Message;
  },

  async markConversationRead(id) {
    const sb = await db();
    unwrap(await sb.rpc("mark_conversation_read", { p_conversation: id }));
  },

  async startConversation(supplierCompanyId) {
    const sb = await db();
    return unwrap(await sb.rpc("start_conversation", { p_supplier_company: supplierCompanyId })) as string;
  },

  async respondQuote(quoteId, accept) {
    const sb = await db();
    return (unwrap(await sb.rpc("respond_quote", { p_quote: quoteId, p_accept: accept })) as string | null) ?? null;
  },

  async listOrders() {
    const ctx = await context();
    if (!ctx.company) return [];
    const sb = await db();
    const orders = (unwrap(await sb.from("orders").select("*").order("created_at", { ascending: false })) as R[]).map(mapOrder);
    if (!orders.length) return [];
    // max_rows=1000 ve URL uzunluğu: olaylar/teklifler 50 siparişlik parçalarla çekilir (parça başına ≈8 olay ≪ 1000);
    // olaylar yeniden eskiye çekilip artan sıraya çevrilir → sınıra takılsa bile düşen en eskiler olur, en yeniler değil.
    const CHUNK = 50;
    const chunks: (typeof orders)[] = [];
    for (let i = 0; i < orders.length; i += CHUNK) chunks.push(orders.slice(i, i + CHUNK));
    const parts = await Promise.all(
      chunks.map((part) =>
        Promise.all([
          sb.from("order_events").select("*").in("order_id", part.map((o) => o.id)).order("created_at", { ascending: false }),
          sb.from("quotes").select("*, quote_items(*)").in("id", part.map((o) => o.quote_id)),
        ]),
      ),
    );
    const events = parts
      .flatMap(([evRes]) => (unwrap(evRes) as R[]).map(mapEvent))
      .sort((x, y) => x.created_at.localeCompare(y.created_at));
    const quotes = new Map(parts.flatMap(([, qRes]) => (unwrap(qRes) as R[]).map((q) => [q.id as string, q] as const)));
    const buyer = ctx.company.kind === "buyer";
    const cos = await companies(orders.map((o) => (buyer ? o.supplier_company_id : o.buyer_company_id)));
    return orders.map((order) => {
      const cp = buyer ? order.supplier_company_id : order.buyer_company_id;
      const q = quotes.get(order.quote_id);
      return {
        order,
        events: events.filter((e) => e.order_id === order.id),
        counterpart: cos.get(cp) ?? unknownCompany(cp),
        quote: q ? mapQuote(q, order.number) : null,
      };
    });
  },
};
