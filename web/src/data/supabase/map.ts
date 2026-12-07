/**
 * numeric → number eşlemesi tek yer. PostgREST numeric sütunları sürüme/ayara göre dize
 * döndürebilir; arayüz her zaman number görür. Satır şekli types.ts'tedir.
 */
import type {
  Category,
  Conversation,
  FxRate,
  LandedCost,
  Message,
  Order,
  OrderEvent,
  PriceTier,
  Product,
  ProductListRow,
  QuoteItem,
  QuoteWithItems,
  RfqBoardRow,
  SupplierDirectoryRow,
} from "../types";

type R = Record<string, unknown>;

export const num = (v: unknown): number => (typeof v === "number" ? v : v == null || v === "" ? 0 : Number(v));
export const numOrNull = (v: unknown): number | null => (v == null || v === "" ? null : Number(v));

export const mapProductRow = (r: R): ProductListRow =>
  ({
    ...r,
    moq: num(r.moq),
    price_moq_usd: num(r.price_moq_usd),
    price_best_usd: num(r.price_best_usd),
    landed_unit_usd: numOrNull(r.landed_unit_usd),
    lead_time_days: num(r.lead_time_days),
    transit_days: numOrNull(r.transit_days),
    rank: numOrNull(r.rank),
    total_count: num(r.total_count),
    company_avg_response_minutes: numOrNull(r.company_avg_response_minutes),
  }) as ProductListRow;

export const mapLanded = (r: R): LandedCost => {
  const n = (k: string) => numOrNull(r[k]);
  return {
    ...(r as unknown as LandedCost),
    qty: num(r.qty),
    unit_price_usd: num(r.unit_price_usd),
    goods_usd: num(r.goods_usd),
    cartons: num(r.cartons),
    cbm: num(r.cbm),
    containers: num(r.containers),
    freight_usd: n("freight_usd") as number,
    insurance_usd: num(r.insurance_usd),
    cif_usd: num(r.cif_usd),
    duty_pct: num(r.duty_pct),
    duty_usd: num(r.duty_usd),
    customs_fee_usd: num(r.customs_fee_usd),
    iva_pct: num(r.iva_pct),
    iva_usd: num(r.iva_usd),
    total_usd: num(r.total_usd),
    per_unit_usd: num(r.per_unit_usd),
    fx_rate: n("fx_rate"),
    total_ves: n("total_ves"),
    per_unit_ves: n("per_unit_ves"),
    transit_days: num(r.transit_days),
    moq: n("moq") ?? undefined,
    duty_range_low: n("duty_range_low"),
    duty_range_high: n("duty_range_high"),
    total_usd_low: n("total_usd_low"),
    total_usd_high: n("total_usd_high"),
    per_unit_usd_low: n("per_unit_usd_low"),
    per_unit_usd_high: n("per_unit_usd_high"),
    customs_fee_pct: n("customs_fee_pct") ?? undefined,
    container_share: n("container_share") ?? undefined,
    fcl_containers: n("fcl_containers") ?? undefined,
    lcl_cbm: "lcl_cbm" in r ? n("lcl_cbm") : undefined,
    freight_fcl_usd: "freight_fcl_usd" in r ? n("freight_fcl_usd") : undefined,
    freight_lcl_usd: "freight_lcl_usd" in r ? n("freight_lcl_usd") : undefined,
  } as LandedCost;
};

export const mapProduct = (r: R): Product =>
  ({
    ...r,
    moq: num(r.moq),
    lead_time_days: num(r.lead_time_days),
    units_per_carton: numOrNull(r.units_per_carton),
    carton_cbm: numOrNull(r.carton_cbm),
    carton_kg: numOrNull(r.carton_kg),
    specs: Array.isArray(r.specs) ? r.specs : [],
  }) as Product;

export const mapTier = (r: R): PriceTier => ({
  min_qty: num(r.min_qty),
  unit_price_usd: num(r.unit_price_usd),
  landed_unit_usd: numOrNull(r.landed_unit_usd),
  landed_unit_usd_low: numOrNull(r.landed_unit_usd_low),
  landed_unit_usd_high: numOrNull(r.landed_unit_usd_high),
  freight_included: r.freight_included == null ? undefined : Boolean(r.freight_included),
});

export const mapSupplier = (r: R): SupplierDirectoryRow =>
  ({
    ...r,
    avg_response_minutes: numOrNull(r.avg_response_minutes),
    rating_avg: numOrNull(r.rating_avg),
    rating_count: num(r.rating_count),
    product_count: num(r.product_count),
    min_lead_time_days: numOrNull(r.min_lead_time_days),
    certifications: (r.certifications as string[] | null) ?? [],
    category_slugs: (r.category_slugs as string[] | null) ?? [],
  }) as SupplierDirectoryRow;

export const mapCategory = (r: R): Category => ({ ...(r as unknown as Category), sort: num(r.sort) });

export const mapRfq = (r: R): RfqBoardRow =>
  ({
    ...r,
    qty: num(r.qty),
    target_price_usd: numOrNull(r.target_price_usd),
    quote_count: num(r.quote_count),
    translations: (r.translations as RfqBoardRow["translations"]) ?? {},
    is_mine: Boolean(r.is_mine),
    quoted_by_me: Boolean(r.quoted_by_me),
  }) as RfqBoardRow;

export const mapConversation = (r: R): Conversation =>
  ({
    ...r,
    buyer_unread: num(r.buyer_unread),
    supplier_unread: num(r.supplier_unread),
    last_message_translations: (r.last_message_translations as Conversation["last_message_translations"]) ?? {},
  }) as Conversation;

export const mapMessage = (r: R): Message =>
  ({ ...r, translations: (r.translations as Message["translations"]) ?? {} }) as Message;

export const mapQuoteItem = (r: R): QuoteItem =>
  ({ ...r, qty: num(r.qty), unit_price_usd: num(r.unit_price_usd), cbm: num(r.cbm), sort: num(r.sort) }) as QuoteItem;

export const mapQuote = (r: R, orderNumber: string | null): QuoteWithItems => {
  const items = ((r.quote_items as R[] | undefined) ?? []).map(mapQuoteItem).sort((a, b) => a.sort - b.sort);
  const { quote_items: _omit, ...rest } = r;
  void _omit;
  return {
    ...(rest as unknown as QuoteWithItems),
    lead_time_days: num(r.lead_time_days),
    freight_usd: num(r.freight_usd),
    total_usd: num(r.total_usd),
    total_cbm: num(r.total_cbm),
    items,
    order_number: orderNumber,
  };
};

export const mapOrder = (r: R): Order => ({ ...(r as unknown as Order), total_usd: num(r.total_usd), paid_usd: num(r.paid_usd) });
export const mapEvent = (r: R): OrderEvent => r as unknown as OrderEvent;

export const mapFx = (r: R): FxRate => ({ ...(r as unknown as FxRate), rate: num(r.rate) });
