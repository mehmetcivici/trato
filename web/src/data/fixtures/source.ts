/**
 * DataSource'un sabit veri uygulaması. Süreç belleğinde tutulur; yazma işlemleri
 * (mesaj, teklif yanıtı, talep) sunucu yeniden başlayınca sıfırlanır.
 *
 * Her yöntem önce `connection()` çağırır: gerçek veritabanı gibi istek anında okunur, böylece
 * Cache Components altında Suspense sınırları şimdiden doğru kurulur (ikinci dalgada değişmez).
 */
import { connection } from "next/server";
import type { DataSource } from "../source";
import {
  DataError,
  MESSAGE_PAGE,
  type ConversationListItem,
  type ConversationThread,
  type Message,
  type ProductListRow,
  type QuoteWithItems,
  type RfqBoardRow,
} from "../types";
import { buildActivity, type Activity, type StoredRfq } from "./activity";
import {
  buildProducts,
  buyerCompany,
  buyerSession,
  categories,
  fx,
  id,
  ports,
  supplierSummary,
  suppliers,
  type FixtureProduct,
} from "./catalog";
import { estimate } from "./landed";
import { accountFixtures } from "./account";
import { supplierFixtures } from "./supplier";
import { orderFixtures } from "./orders";

interface Store {
  createdAt: Date;
  products: FixtureProduct[];
  activity: Activity;
  seq: number;
}

const g = globalThis as unknown as { __tratoFixtureStore?: Store };

function store(): Store {
  if (!g.__tratoFixtureStore) {
    const now = new Date();
    g.__tratoFixtureStore = { createdAt: now, products: buildProducts(now), activity: buildActivity(now), seq: 1000 };
  }
  return g.__tratoFixtureStore;
}

async function io() {
  await connection();
  return store();
}

const fold = (s: string) =>
  s
    .toLocaleLowerCase("es")
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "")
    .replace(/ı/g, "i");

function fxAt(s: Store) {
  const d = new Date(s.createdAt);
  d.setUTCHours(13, 0, 0, 0); // BCV yayın saati (09:00 VET)
  if (d > s.createdAt) d.setUTCDate(d.getUTCDate() - 1);
  return d.toISOString();
}

function toRow(s: Store, p: FixtureProduct, dest: string): ProductListRow {
  const sup = suppliers.find((x) => x.id === p.product.company_id)!;
  const sorted = [...p.tiers].sort((a, b) => a.min_qty - b.min_qty);
  const landed = estimate(p.product, p.tiers, p.product.moq, dest, fxAt(s));
  return {
    id: p.product.id,
    slug: p.product.slug,
    title: p.product.title,
    image_path: p.images[0]?.path ?? null,
    category_id: p.product.category_id,
    category_slug: categories.find((c) => c.id === p.product.category_id)?.slug ?? "",
    company_id: sup.id,
    company_name: sup.name,
    company_slug: sup.slug,
    company_verification: sup.verification,
    company_region: sup.region,
    company_avg_response_minutes: sup.avg_response_minutes,
    moq: p.product.moq,
    unit: p.product.unit,
    fob_port: p.product.fob_port,
    lead_time_days: p.product.lead_time_days,
    sample_available: p.product.sample_available,
    price_moq_usd: sorted[0].unit_price_usd,
    price_best_usd: sorted[sorted.length - 1].unit_price_usd,
    landed_unit_usd: landed.per_unit_usd,
    freight_included: true,
    dest_port: dest,
    transit_days: landed.transit_days,
    created_at: p.product.created_at,
    rank: null,
    total_count: 0,
    duty_confidence: "medium",
  };
}

function lastMessage(a: Activity, conversationId: string): Message | undefined {
  let last: Message | undefined;
  for (const m of a.messages) if (m.conversation_id === conversationId && (!last || m.created_at > last.created_at)) last = m;
  return last;
}

export const fixtureSource: DataSource = {
  ...accountFixtures,
  ...supplierFixtures,
  ...orderFixtures,
  async getContext() {
    const s = await io();
    return {
      email: "comprador@trato.test",
      profile: { ...buyerSession.profile, phone: null, whatsapp: null, created_at: s.createdAt.toISOString() },
      company: { ...buyerCompany, owner_id: buyerSession.profile.id, main_port: "VELAG" },
      unread_messages: s.activity.conversations.reduce((a, c) => a + c.buyer_unread, 0),
      unread_notifications: 0,
    };
  },

  async getSession() {
    await io();
    return buyerSession;
  },

  async completeOnboarding() {
    throw new DataError("unavailable");
  },

  async listPorts() {
    await io();
    return ports;
  },

  async listCategories() {
    const s = await io();
    return categories.map((c) => ({
      ...c,
      product_count: s.products.filter((p) => p.product.category_id === c.id).length,
    }));
  },

  async getFxRate() {
    const s = await io();
    return { base: "USD", quote: "VES", rate: fx.rate, source: fx.source, fetched_at: fxAt(s) };
  },

  async listProducts(params) {
    const s = await io();
    const dest = params.dest_port ?? "VELAG";
    let list = s.products.filter((p) => p.product.status === "active");
    if (params.category) {
      const c = categories.find((x) => x.slug === params.category || x.id === params.category);
      list = c ? list.filter((p) => p.product.category_id === c.id) : [];
    }
    if (params.supplier) list = list.filter((p) => p.product.company_id === params.supplier);
    let rows = list.map((p) => toRow(s, p, dest));
    const q = params.query?.trim();
    if (q) {
      const terms = fold(q).split(/\s+/);
      rows = rows.filter((r) => {
        const hay = fold([r.title.es, r.title.tr, r.title.en, r.company_name].join(" "));
        return terms.every((t) => hay.includes(t));
      });
    }
    switch (params.sort ?? "relevance") {
      case "newest":
        rows.sort((a, b) => b.created_at.localeCompare(a.created_at));
        break;
      case "price_asc":
        rows.sort((a, b) => a.price_moq_usd - b.price_moq_usd);
        break;
      case "landed_asc":
        rows.sort((a, b) => (a.landed_unit_usd ?? Infinity) - (b.landed_unit_usd ?? Infinity));
        break;
      default:
        // relevance: doğrulanmış tedarikçi önce, sonra yeni
        rows.sort(
          (a, b) =>
            Number(b.company_verification === "verified") - Number(a.company_verification === "verified") ||
            b.created_at.localeCompare(a.created_at),
        );
    }
    const offset = params.offset ?? 0;
    return rows.slice(offset, offset + (params.limit ?? 48)).map((r) => ({ ...r, total_count: rows.length }));
  },

  async getProduct(slug, destPort = "VELAG") {
    const s = await io();
    const p = s.products.find((x) => x.product.slug === slug && x.product.status === "active");
    if (!p) return null;
    const at = fxAt(s);
    const tiers = [...p.tiers]
      .sort((a, b) => a.min_qty - b.min_qty)
      .map((t) => {
        const lc = estimate(p.product, p.tiers, t.min_qty, destPort, at);
        return { ...t, landed_unit_usd: lc.per_unit_usd, landed_unit_usd_low: null, landed_unit_usd_high: null, freight_included: true };
      });
    return {
      product: p.product,
      images: p.images,
      tiers,
      supplier: suppliers.find((x) => x.id === p.product.company_id)!,
      category: categories.find((c) => c.id === p.product.category_id)!,
      landed: estimate(p.product, p.tiers, p.product.moq, destPort, at),
      more_from_supplier: s.products
        .filter((x) => x.product.company_id === p.product.company_id && x.product.id !== p.product.id)
        .slice(0, 6)
        .map((x) => toRow(s, x, destPort)),
    };
  },

  async estimateLandedCost(productId, qty, destPort) {
    const s = await io();
    const p = s.products.find((x) => x.product.id === productId);
    if (!p) throw new DataError("product_not_found");
    if (!Number.isFinite(qty) || qty <= 0) throw new DataError("invalid_qty");
    if (!ports.some((x) => x.code === destPort && x.role === "destination")) throw new DataError("invalid_port");
    return estimate(p.product, p.tiers, qty, destPort, fxAt(s));
  },

  async getSupplier(supplierId) {
    await io();
    return suppliers.find((x) => x.id === supplierId) ?? null;
  },

  async listRfqs(filter) {
    const s = await io();
    let list = s.activity.rfqs.filter((r) => r.status === "open");
    if (filter?.category) {
      const c = categories.find((x) => x.slug === filter.category || x.id === filter.category);
      list = c ? list.filter((r) => r.category_id === c.id) : [];
    }
    list = [...list].sort((a, b) => b.created_at.localeCompare(a.created_at));
    // depodaki `status` görünümde yok; dışarıya görünüm şekliyle verilir
    return (filter?.limit ? list.slice(0, filter.limit) : list).map((r) => {
      const row: Partial<StoredRfq> = { ...r };
      delete row.status;
      return row as RfqBoardRow;
    });
  },

  async createRfq(input) {
    const s = await io();
    if (input.title.trim().length < 4 || input.title.length > 160) throw new DataError("invalid_input", "title");
    if (!(input.qty > 0)) throw new DataError("invalid_qty");
    const now = new Date();
    const cat = categories.find((c) => c.id === input.category_id);
    const row: StoredRfq = {
      id: id("12f90000", ++s.seq),
      category_id: input.category_id,
      category_slug: cat?.slug ?? null,
      category_name: cat?.name ?? null,
      is_mine: true,
      quoted_by_me: false,
      title: input.title.trim(),
      details: input.details.trim(),
      lang: input.lang,
      translations: {},
      qty: input.qty,
      unit: input.unit,
      target_price_usd: input.target_price_usd,
      dest_port: input.dest_port,
      needed_by: input.needed_by,
      status: "open",
      quote_count: 0,
      created_at: now.toISOString(),
      expires_at: new Date(now.getTime() + 30 * 86_400_000).toISOString(),
      buyer_region: buyerCompany.region,
      buyer_verified: buyerCompany.verification === "verified",
    };
    s.activity.rfqs.unshift(row);
    return row.id;
  },

  async listConversations() {
    const s = await io();
    const items: ConversationListItem[] = s.activity.conversations.map((c) => {
      const last = lastMessage(s.activity, c.id);
      const sup = suppliers.find((x) => x.id === c.supplier_company_id)!;
      return {
        conversation: {
          ...c,
          last_message_at: last?.created_at ?? null,
          last_message_preview: last?.body || null,
          last_message_kind: last?.kind ?? null,
        },
        counterpart: supplierSummary(sup),
        unread: c.buyer_unread,
      };
    });
    return items.sort((a, b) => (b.conversation.last_message_at ?? "").localeCompare(a.conversation.last_message_at ?? ""));
  },

  async getConversation(conversationId, destPort = "VELAG", opts) {
    const s = await io();
    const c = s.activity.conversations.find((x) => x.id === conversationId);
    if (!c) return null;
    const sup = suppliers.find((x) => x.id === c.supplier_company_id)!;
    const window = s.activity.messages
      .filter((m) => m.conversation_id === c.id && (!opts?.before || m.created_at < opts.before))
      .sort((a, b) => a.created_at.localeCompare(b.created_at));
    const messages = window.slice(-MESSAGE_PAGE);
    const quotes: Record<string, QuoteWithItems> = {};
    const products: Record<string, ProductListRow> = {};
    const rfqs: ConversationThread["rfqs"] = {};
    for (const m of messages) {
      if (m.quote_id) {
        const q = s.activity.quotes.find((x) => x.id === m.quote_id);
        if (q) quotes[q.id] = q;
      }
      if (m.product_id) {
        const p = s.products.find((x) => x.product.id === m.product_id);
        if (p) products[p.product.id] = toRow(s, p, destPort);
      }
      if (m.rfq_id) {
        const r = s.activity.rfqs.find((x) => x.id === m.rfq_id);
        if (r) rfqs[r.id] = r;
      }
    }
    const last = messages[messages.length - 1];
    return {
      conversation: {
        ...c,
        last_message_at: last?.created_at ?? null,
        last_message_preview: last?.body || null,
        last_message_kind: last?.kind ?? null,
      },
      counterpart: supplierSummary(sup),
      viewer_role: "buyer",
      messages,
      quotes,
      products,
      rfqs,
      has_older: window.length > messages.length,
    };
  },

  async sendMessage(input) {
    const s = await io();
    const c = s.activity.conversations.find((x) => x.id === input.conversation_id);
    if (!c) throw new DataError("not_participant");
    const existing = s.activity.messages.find((m) => m.conversation_id === c.id && m.client_id === input.client_id);
    if (existing) return existing;
    const body = input.body.trim();
    if (!body && (input.kind ?? "text") === "text") throw new DataError("empty_message");
    const m: Message = {
      id: id("3e55a000", ++s.seq),
      conversation_id: c.id,
      sender_id: buyerSession.profile.id,
      kind: input.kind ?? "text",
      body,
      lang: input.lang,
      translations: {},
      attachment_path: null,
      attachment_meta: null,
      product_id: input.product_id ?? null,
      rfq_id: input.rfq_id ?? null,
      quote_id: null,
      system_event: null,
      client_id: input.client_id,
      created_at: new Date().toISOString(),
    };
    s.activity.messages.push(m);
    c.supplier_unread += 1;
    return m;
  },

  async markConversationRead(conversationId) {
    const s = await io();
    const c = s.activity.conversations.find((x) => x.id === conversationId);
    if (c) c.buyer_unread = 0;
  },

  async startConversation(supplierCompanyId) {
    const s = await io();
    const found = s.activity.conversations.find((x) => x.supplier_company_id === supplierCompanyId);
    if (found) return found.id;
    if (!suppliers.some((x) => x.id === supplierCompanyId)) throw new DataError("supplier_not_found");
    const c = {
      id: id("c0417000", ++s.seq),
      buyer_company_id: buyerCompany.id,
      supplier_company_id: supplierCompanyId,
      last_message_at: null,
      last_message_preview: null,
      last_message_kind: null,
      buyer_last_read_at: null,
      supplier_last_read_at: null,
      buyer_unread: 0,
      supplier_unread: 0,
      last_message_translations: {},
      created_at: new Date().toISOString(),
    };
    s.activity.conversations.push(c);
    return c.id;
  },

  async respondQuote(quoteId, accept) {
    const s = await io();
    const q = s.activity.quotes.find((x) => x.id === quoteId);
    if (!q) throw new DataError("not_participant");
    if (q.status !== "sent") throw new DataError("invalid_transition");
    const now = new Date().toISOString();
    q.status = accept ? "accepted" : "declined";
    q.responded_at = now;
    const sysMsg = (event: string): Message => ({
      id: id("3e55a000", ++s.seq),
      conversation_id: q.conversation_id,
      sender_id: null,
      kind: "system",
      body: "",
      lang: null,
      translations: {},
      attachment_path: null,
      attachment_meta: null,
      product_id: null,
      rfq_id: null,
      quote_id: q.id,
      system_event: event,
      client_id: id("c11e0000", ++s.seq),
      created_at: now,
    });
    if (!accept) {
      s.activity.messages.push(sysMsg("quote_declined"));
      return null;
    }
    const orderId = id("0d0e7000", ++s.seq);
    const number = `TRT-26-${String(s.seq).padStart(6, "0")}`;
    q.order_number = number;
    s.activity.orders.unshift({
      id: orderId,
      number,
      quote_id: q.id,
      conversation_id: q.conversation_id,
      buyer_company_id: q.buyer_company_id,
      supplier_company_id: q.supplier_company_id,
      status: "confirmed",
      total_usd: q.total_usd,
      paid_usd: 0,
      vessel: null,
      bl_number: null,
      created_at: now,
      updated_at: now,
    });
    s.activity.events.push({
      id: id("e7e70000", ++s.seq),
      order_id: orderId,
      status: "confirmed",
      note: "",
      attachment_path: null,
      actor_id: buyerSession.profile.id,
      created_at: now,
    });
    s.activity.messages.push(sysMsg("quote_accepted"));
    return orderId;
  },

  async listOrders() {
    const s = await io();
    return s.activity.orders.map((order) => {
      const sup = suppliers.find((x) => x.id === order.supplier_company_id)!;
      return {
        order,
        events: s.activity.events
          .filter((e) => e.order_id === order.id)
          .sort((a, b) => a.created_at.localeCompare(b.created_at)),
        counterpart: supplierSummary(sup),
        quote: s.activity.quotes.find((q) => q.id === order.quote_id) ?? null,
      };
    });
  },
};
