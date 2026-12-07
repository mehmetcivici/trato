/**
 * Veri sözleşmesi — supabase/migrations/20261205000001_schema.sql tabloları ve
 * docs/BRIEF.md §2.2 RPC çıktılarıyla aynı şekil (snake_case, sayılar number, tarihler ISO dize).
 *
 * İkinci dalgada Supabase'den gelen satırlar bu tiplere doğrudan atanır; numeric sütunlar
 * PostgREST'te dize dönebileceği için uygulama `Number()` ile çevirmelidir (bkz. docs/status/web.md).
 */
import type { L10n } from "@/i18n/l10n";

export type Uuid = string;
/** ISO 8601 zaman damgası (timestamptz). */
export type Timestamp = string;
/** YYYY-MM-DD (date). */
export type DateOnly = string;
/** UN/LOCODE: TRMER, TRIST, VELAG, VEPBL, VEMAR … */
export type PortCode = string;

export type AccountRole = "buyer" | "supplier" | "admin";
export type CompanyKind = "buyer" | "supplier";
export type VerificationStatus = "none" | "pending" | "verified" | "rejected";
export type ProductStatus = "draft" | "active" | "paused";
export type RfqStatus = "open" | "awarded" | "closed" | "expired";
export type MessageKind = "text" | "image" | "file" | "product" | "rfq" | "quote" | "system";
export type QuoteStatus = "sent" | "accepted" | "declined" | "withdrawn" | "expired";
export type Incoterm = "EXW" | "FOB" | "CFR" | "CIF";
export type OrderStatus =
  | "confirmed"
  | "proforma_sent"
  | "payment_reported"
  | "payment_confirmed"
  | "in_production"
  | "ready_to_ship"
  | "shipped"
  | "in_customs"
  | "delivered"
  | "cancelled";
export type PaymentMethod = "zelle" | "usdt" | "wire" | "cash_usd" | "other";
export type ContainerType = "20DC" | "40HC";
/** products.unit / rfqs.unit / quote_items.unit */
export type Unit = "pcs" | "kg" | "m2" | "m" | "set" | "box" | "ton";

// ───────────── Referans ─────────────

export interface Port {
  code: PortCode;
  name: string;
  country: "TR" | "VE";
  role: "origin" | "destination";
  sort: number;
}

export interface Category {
  id: Uuid;
  parent_id: Uuid | null;
  slug: string;
  name: L10n;
  hs_chapter: string | null;
  image_path: string | null;
  sort: number;
  /** Türetilmiş: etkin ürün sayısı (şemada sütun değil; sorgu ile sayılır). */
  product_count?: number;
}

export interface FxRate {
  base: "USD";
  quote: "VES";
  rate: number;
  source: string;
  fetched_at: Timestamp;
}

// ───────────── Şirket / oturum ─────────────

/** `supplier_directory` görünümü (tedarikçi vitrini alanları). */
export interface SupplierDirectoryRow {
  id: Uuid;
  name: string;
  slug: string;
  region: string | null;
  city: string | null;
  about: L10n;
  logo_path: string | null;
  cover_path: string | null;
  founded_year: number | null;
  employees_range: string | null;
  export_since: number | null;
  certifications: string[];
  main_port: PortCode | null;
  website: string | null;
  verification: VerificationStatus;
  verified_at: Timestamp | null;
  avg_response_minutes: number | null;
  rating_avg: number | null;
  rating_count: number;
  created_at: Timestamp;
  product_count: number;
  category_slugs: string[];
  min_lead_time_days: number | null;
}

export interface CompanySummary {
  id: Uuid;
  kind: CompanyKind;
  name: string;
  slug: string;
  country: "TR" | "VE";
  region: string | null;
  city: string | null;
  verification: VerificationStatus;
  avg_response_minutes: number | null;
}

export interface Session {
  profile: {
    id: Uuid;
    role: AccountRole;
    full_name: string;
    locale: "es" | "tr" | "en";
    data_saver: boolean;
  };
  company: CompanySummary | null;
}

// ───────────── Katalog ─────────────

/** `list_products` RPC satırı. */
export interface ProductListRow {
  id: Uuid;
  slug: string;
  title: L10n;
  /** İlk görsel ('catalog' kovası yolu) ya da null. */
  image_path: string | null;
  category_id: Uuid;
  category_slug: string;
  company_id: Uuid;
  company_name: string;
  company_slug: string;
  company_verification: VerificationStatus;
  company_region: string | null;
  moq: number;
  unit: Unit;
  fob_port: PortCode;
  lead_time_days: number;
  sample_available: boolean;
  /** MOQ adedindeki FOB birim fiyatı. */
  price_moq_usd: number;
  /** En yüksek kademedeki (en iyi) FOB birim fiyatı. */
  price_best_usd: number;
  /** MOQ için `dest_port`'a indirilmiş tahmini birim maliyet (USD). */
  landed_unit_usd: number | null;
  freight_included: boolean;
  dest_port: PortCode;
  transit_days: number | null;
  created_at: Timestamp;
  rank: number | null;
  /** Sayfalama için toplam satır (her satırda aynı). */
  total_count: number;
  duty_confidence: "low" | "medium" | "high" | "none" | null;
  /**
   * RPC'de YOK — sabit veri ve kart için isteğe bağlı. İkinci dalgada list_products'a eklenmesi
   * önerildi (kartta "responde en ~2 h"); eklenmezse kart bu bilgiyi göstermez.
   */
  company_avg_response_minutes?: number | null;
}

export type ProductSort = "relevance" | "newest" | "price_asc" | "landed_asc";

/** `list_products` parametreleri (p_ öneki olmadan). */
export interface ListProductsParams {
  dest_port?: PortCode;
  query?: string | null;
  category?: string | null;
  supplier?: Uuid | null;
  sort?: ProductSort;
  limit?: number;
  offset?: number;
  /** Yalnız bu ürünler (sohbet kartları); durum süzgeci kalkar, görünürlüğü RLS belirler. */
  ids?: Uuid[] | null;
}

export interface ProductSpec {
  k: L10n;
  v: string;
}

export interface Product {
  id: Uuid;
  company_id: Uuid;
  category_id: Uuid;
  slug: string;
  title: L10n;
  description: L10n;
  specs: ProductSpec[];
  hs_code: string | null;
  unit: Unit;
  moq: number;
  fob_port: PortCode;
  lead_time_days: number;
  units_per_carton: number | null;
  carton_cbm: number | null;
  carton_kg: number | null;
  sample_available: boolean;
  status: ProductStatus;
  created_at: Timestamp;
  updated_at: Timestamp;
}

/** Görsel lisansı (product_images.credit). CC BY / BY-SA'da yazar + lisans gösterilir. */
export interface ImageCredit {
  title: string | null;
  author: string | null;
  license: string | null;
  license_url: string | null;
  source_url: string | null;
}

export interface ProductImage {
  id: Uuid;
  product_id?: Uuid;
  path: string;
  sort: number;
  thumb_path?: string;
  credit?: ImageCredit | null;
}

export interface PriceTier {
  min_qty: number;
  unit_price_usd: number;
  /** product_detail: kademenin kendi min_qty'sinde indirilmiş birim maliyet */
  landed_unit_usd?: number | null;
  landed_unit_usd_low?: number | null;
  landed_unit_usd_high?: number | null;
  freight_included?: boolean;
}

/**
 * Ürün sayfası — `product_detail(p_slug, p_dest_port)` (tek çağrı): ürün, kategori, görseller
 * (lisanslı), kademeler (her kademenin indirilmiş maliyetiyle), tedarikçi, MOQ dökümü, vitrin.
 */
export interface ProductDetail {
  product: Product;
  images: ProductImage[];
  tiers: PriceTier[];
  supplier: SupplierDirectoryRow;
  category: Category;
  /** MOQ için tam döküm (kademe yoksa null) */
  landed: LandedCost | null;
  more_from_supplier: ProductListRow[];
}

/** `estimate_landed_cost` RPC çıktısı (jsonb). */
export interface LandedCost {
  qty: number;
  unit_price_usd: number;
  goods_usd: number;
  cartons: number;
  cbm: number;
  basis: "lcl" | "fcl";
  containers: number;
  /** Paketleme verisi ya da navlun oranı yoksa null (`freight_included: false`). */
  freight_usd: number | null;
  insurance_usd: number;
  cif_usd: number;
  duty_pct: number;
  duty_usd: number;
  customs_fee_usd: number;
  iva_pct: number;
  iva_usd: number;
  total_usd: number;
  per_unit_usd: number;
  /** BCV kuru yoksa null (Bs. gösterilmez). */
  fx_rate: number | null;
  fx_at: Timestamp | null;
  total_ves: number | null;
  per_unit_ves: number | null;
  transit_days: number;
  origin_port: PortCode;
  dest_port: PortCode;
  // 20261205000012_research_rates.sql ile gelen ek alanlar (arayüz şimdilik yalnız bir kısmını kullanır)
  product_id?: Uuid;
  unit?: Unit;
  moq?: number;
  freight_included?: boolean;
  /** cbm / kullanılabilir m³ */
  container_share?: number;
  // 20261206000004_logic_fixes.sql: tam konteynerler FCL + artan hacim min(LCL, bir konteyner daha).
  // `containers` = kapladığı 40HC yeri (tavan); karma durumun dökümü:
  /** Tam (FCL) konteyner sayısı */
  fcl_containers?: number;
  /** LCL gönderilen artan hacim (m³); yoksa 0 */
  lcl_cbm?: number | null;
  freight_fcl_usd?: number | null;
  freight_lcl_usd?: number | null;
  customs_fee_pct?: number;
  below_moq?: boolean;
  hs_chapter?: string;
  duty_estimated?: boolean;
  duty_basis?: string;
  duty_hs_prefix?: string | null;
  duty_range_low?: number | null;
  duty_range_high?: number | null;
  duty_confidence?: "low" | "medium" | "high" | "none";
  total_usd_low?: number | null;
  total_usd_high?: number | null;
  per_unit_usd_low?: number | null;
  per_unit_usd_high?: number | null;
  freight_confidence?: string | null;
  freight_as_of?: DateOnly | null;
  container_type?: ContainerType;
  estimate?: true;
}

// ───────────── Talepler ─────────────

/** `rfq_board` görünümü (alıcı kimliği yok; yalnız eyalet + doğrulanmış mı). */
export interface RfqBoardRow {
  id: Uuid;
  category_id: Uuid | null;
  category_slug: string | null;
  category_name: L10n | null;
  title: string;
  details: string;
  lang: "es" | "tr" | "en";
  translations: Partial<Record<"es" | "tr" | "en", { title: string; details: string }>>;
  qty: number;
  unit: Unit;
  target_price_usd: number | null;
  dest_port: PortCode;
  needed_by: DateOnly | null;
  quote_count: number;
  created_at: Timestamp;
  expires_at: Timestamp;
  buyer_region: string | null;
  buyer_verified: boolean;
  /** Talep oturumdaki alıcının mı. */
  is_mine: boolean;
  /** Oturumdaki tedarikçi teklif verdi mi. */
  quoted_by_me: boolean;
}

export interface CreateRfqInput {
  title: string;
  details: string;
  lang: "es" | "tr" | "en";
  category_id: Uuid | null;
  qty: number;
  unit: Unit;
  target_price_usd: number | null;
  dest_port: PortCode;
  needed_by: DateOnly | null;
}

// ───────────── Mesajlaşma ─────────────

export interface Conversation {
  id: Uuid;
  buyer_company_id: Uuid;
  supplier_company_id: Uuid;
  last_message_at: Timestamp | null;
  last_message_preview: string | null;
  last_message_kind: MessageKind | null;
  /** Son mesajın çevirileri (önizleme izleyicinin dilinde gösterilir). */
  last_message_translations: L10n;
  buyer_last_read_at: Timestamp | null;
  supplier_last_read_at: Timestamp | null;
  buyer_unread: number;
  supplier_unread: number;
  created_at: Timestamp;
}

/** Konuşma listesi satırı: konuşma + karşı taraf şirket + oturum tarafının okunmamış sayısı. */
export interface ConversationListItem {
  conversation: Conversation;
  counterpart: CompanySummary;
  unread: number;
}

export interface Message {
  id: Uuid;
  conversation_id: Uuid;
  sender_id: Uuid | null;
  kind: MessageKind;
  body: string;
  lang: "es" | "tr" | "en" | null;
  /** {"tr": "…", "es": "…"} — karşı tarafın dilindeki çeviri. */
  translations: L10n;
  attachment_path: string | null;
  attachment_meta: { name?: string; size?: number; mime?: string; w?: number; h?: number } | null;
  product_id: Uuid | null;
  rfq_id: Uuid | null;
  quote_id: Uuid | null;
  system_event: string | null;
  client_id: Uuid;
  created_at: Timestamp;
}

export interface QuoteItem {
  id: Uuid;
  quote_id: Uuid;
  product_id: Uuid | null;
  description: string;
  qty: number;
  unit: Unit;
  unit_price_usd: number;
  cbm: number;
  sort: number;
}

export interface Quote {
  id: Uuid;
  conversation_id: Uuid;
  supplier_company_id: Uuid;
  buyer_company_id: Uuid;
  rfq_id: Uuid | null;
  status: QuoteStatus;
  incoterm: Incoterm;
  origin_port: PortCode;
  dest_port: PortCode | null;
  lead_time_days: number;
  valid_until: DateOnly;
  payment_terms: string;
  notes: string;
  freight_usd: number;
  total_usd: number;
  total_cbm: number;
  created_at: Timestamp;
  responded_at: Timestamp | null;
}

export interface QuoteWithItems extends Quote {
  items: QuoteItem[];
  /** Kabul edildiyse oluşan sipariş numarası (orders.number). */
  order_number: string | null;
}

/** Sohbet ekranı: konuşma + karşı taraf + mesajlar + mesajların başvurduğu teklif/ürün/talepler. */
export interface ConversationThread {
  conversation: Conversation;
  counterpart: CompanySummary;
  /** Oturumdaki kullanıcının tarafı. */
  viewer_role: CompanyKind;
  messages: Message[];
  quotes: Record<Uuid, QuoteWithItems>;
  products: Record<Uuid, ProductListRow>;
  rfqs: Record<Uuid, RfqBoardRow>;
  /** Bu pencereden daha eski mesaj var mı (son N mesaj çekilir; "Ver mensajes anteriores"). */
  has_older?: boolean;
}

/** Sohbet sayfası başına mesaj sayısı (PostgREST max_rows=1000'in altında). */
export const MESSAGE_PAGE = 200;

export interface SendMessageInput {
  conversation_id: Uuid;
  body: string;
  lang: "es" | "tr" | "en";
  client_id: Uuid;
  kind?: MessageKind;
  product_id?: Uuid | null;
  rfq_id?: Uuid | null;
  attachment_path?: string | null;
  attachment_meta?: Message["attachment_meta"];
}

// ───────────── Siparişler ─────────────

export interface Order {
  id: Uuid;
  number: string;
  quote_id: Uuid;
  conversation_id: Uuid;
  buyer_company_id: Uuid;
  supplier_company_id: Uuid;
  status: OrderStatus;
  total_usd: number;
  paid_usd: number;
  vessel: string | null;
  bl_number: string | null;
  created_at: Timestamp;
  updated_at: Timestamp;
}

export interface OrderEvent {
  id: Uuid;
  order_id: Uuid;
  status: OrderStatus;
  note: string;
  attachment_path: string | null;
  actor_id: Uuid | null;
  created_at: Timestamp;
}

export interface OrderWithEvents {
  order: Order;
  events: OrderEvent[];
  counterpart: CompanySummary;
  quote: QuoteWithItems | null;
}

// ───────────── Oturum bağlamı ─────────────

/** `my_context()` — her istekte bir kez (istek başına önbellekli). Oturum yoksa her alan null/0. */
export interface MyContext {
  email: string | null;
  profile: {
    id: Uuid;
    role: AccountRole;
    full_name: string;
    phone: string | null;
    whatsapp: string | null;
    locale: "es" | "tr" | "en";
    data_saver: boolean;
    created_at: Timestamp;
  } | null;
  company: (CompanySummary & { owner_id: Uuid; main_port: PortCode | null }) | null;
  unread_messages: number;
  unread_notifications: number;
}

/** `complete_onboarding` parametreleri (p_ öneki olmadan). */
export interface OnboardingInput {
  role: "buyer" | "supplier";
  full_name: string;
  company_name: string;
  region: string | null;
  city: string | null;
  phone: string | null;
  locale: "es" | "tr" | "en";
}

// ───────────── Hatalar ─────────────

/**
 * Veri katmanı hatası. `code`, RPC'nin makine kodudur (`error.message`, docs/status/backend.md
 * "RPC hata kodları"): `rate_limited`, `not_participant` … Ağ/beklenmeyen
 * durumlar için `unavailable`. Kullanıcı metni `errorText(t.errors, code)` ile sözlükten gelir.
 */
export class DataError extends Error {
  constructor(
    public code: string,
    public details?: string | null,
  ) {
    super(code);
    this.name = "DataError";
  }
}

// ───────────── Tedarikçi paneli (proveedor/*) ve vitrin (proveedores/*) ─────────────

/** Tedarikçinin kendi ürün listesi satırı: products + ilk görsel + kademe özeti (RLS: kendi şirketi, her durum). */
export interface MyProductRow {
  id: Uuid;
  slug: string;
  title: L10n;
  status: ProductStatus;
  category_id: Uuid;
  hs_code: string | null;
  unit: Unit;
  moq: number;
  fob_port: PortCode;
  lead_time_days: number;
  /** sort'a göre ilk görselin yolu ('catalog') */
  image_path: string | null;
  image_count: number;
  tier_count: number;
  /** En küçük min_qty kademesinin fiyatı (kademe yoksa null) */
  price_moq_usd: number | null;
  /** En büyük min_qty kademesinin fiyatı */
  price_best_usd: number | null;
  /** units_per_carton + carton_cbm dolu mu (navlun hesaplanabilir mi) */
  has_packing: boolean;
  created_at: Timestamp;
  updated_at: Timestamp;
}

/** Düzenleme formu: ürün + görseller (sort sırasıyla) + kademeler (min_qty artan). */
export interface ProductEditable {
  product: Product;
  images: ProductImage[];
  tiers: PriceTier[];
}

/** Ürün kaydetme girdisi (`save_product` RPC'si: products + price_tiers + product_images tek işlemde). */
export interface ProductInput {
  /** null → yeni ürün */
  id: Uuid | null;
  title: L10n;
  description: L10n;
  category_id: Uuid;
  hs_code: string | null;
  unit: Unit;
  moq: number;
  fob_port: PortCode;
  lead_time_days: number;
  sample_available: boolean;
  specs: ProductSpec[];
  units_per_carton: number | null;
  carton_cbm: number | null;
  carton_kg: number | null;
  status: ProductStatus;
  tiers: { min_qty: number; unit_price_usd: number }[];
  /** catalog kovası yolları (tam boy); sıra = dizideki sıra, ilk = kapak. Listede olmayan eski görseller silinir. */
  images: string[];
}

/**
 * GTİP koduna göre uygulanacak gümrük vergisi (estimate_landed_cost'un kullandığı çözümle aynı sıra:
 * duty_rates_hs en uzun önek → duty_rates fasıl → varsayılan %15).
 */
export interface DutyLookup {
  basis: "hs" | "chapter" | "default";
  hs_prefix: string | null;
  chapter: string | null;
  duty_pct: number;
  range_low: number;
  range_high: number;
  confidence: "low" | "medium" | "high" | "none";
}

/** Şirket profili düzenleme: companies (vitrin alanları) + company_private (yalnız sahibi). */
export interface CompanyProfile {
  company: {
    id: Uuid;
    kind: CompanyKind;
    name: string;
    slug: string;
    region: string | null;
    city: string | null;
    about: L10n;
    logo_path: string | null;
    cover_path: string | null;
    founded_year: number | null;
    employees_range: string | null;
    export_since: number | null;
    certifications: string[];
    main_port: PortCode | null;
    website: string | null;
    verification: VerificationStatus;
    verified_at: Timestamp | null;
    verification_requested_at: Timestamp | null;
  };
  private: {
    tax_id: string | null;
    legal_name: string | null;
    address: string | null;
    /** admin notu (red gerekçesi vb.) */
    verification_note: string | null;
    verification_request_note: string | null;
  } | null;
}

export interface CompanyProfileInput {
  name: string;
  region: string | null;
  city: string | null;
  about: L10n;
  founded_year: number | null;
  employees_range: string | null;
  export_since: number | null;
  certifications: string[];
  main_port: PortCode | null;
  website: string | null;
  /** undefined → değiştirme; null → kaldır */
  logo_path?: string | null;
  cover_path?: string | null;
  tax_id: string | null;
  legal_name: string | null;
  address: string | null;
}

/** `supplier_reviews` görünümü (alıcı kimliği yok). */
export interface SupplierReview {
  id: Uuid;
  supplier_company_id: Uuid;
  rating: number;
  comment: string;
  created_at: Timestamp;
  buyer_region: string | null;
}

// ───────────── Teklif oluşturma + sipariş akışı (orders ajanı) ─────────────

/** `send_quote` p_quote alanları. */
export interface QuoteDraft {
  incoterm: Incoterm;
  origin_port: PortCode;
  dest_port: PortCode | null;
  lead_time_days: number;
  valid_until: DateOnly;
  payment_terms: string;
  notes: string;
  freight_usd: number;
  rfq_id: Uuid | null;
}

/** `send_quote` p_items satırı. `cbm` null → RPC ürün ambalajından hesaplar. */
export interface QuoteDraftItem {
  product_id: Uuid | null;
  description: string;
  qty: number;
  unit: Unit;
  unit_price_usd: number;
  cbm: number | null;
}

/** Teklif formunda seçilebilen kendi ürünü: products (kendi şirketi) + price_tiers. */
export interface QuoteProductOption {
  id: Uuid;
  slug: string;
  title: L10n;
  unit: Unit;
  moq: number;
  fob_port: PortCode;
  lead_time_days: number;
  units_per_carton: number | null;
  carton_cbm: number | null;
  status: ProductStatus;
  tiers: { min_qty: number; unit_price_usd: number }[];
}

/** Teklif formu bağlamı: konuşma + karşı taraf + sohbette geçen (hâlâ açık) talepler. */
export interface QuoteComposerContext {
  conversation: Conversation;
  counterpart: CompanySummary;
  viewer_role: CompanyKind;
  rfqs: RfqBoardRow[];
}

/** `payments` satırı (yalnız iki taraf). `proof_url`: özel kova için imzalı URL (sunucuda üretilir). */
export interface Payment {
  id: Uuid;
  order_id: Uuid;
  method: PaymentMethod;
  amount_usd: number;
  reference: string;
  proof_path: string | null;
  reported_by: Uuid;
  reported_at: Timestamp;
  confirmed_by: Uuid | null;
  confirmed_at: Timestamp | null;
  proof_url?: string | null;
}

/** `reviews` satırı (taraflar). */
export interface OrderReview {
  order_id: Uuid;
  rating: number;
  comment: string;
  created_at: Timestamp;
}

/** Sipariş ayrıntısı: liste satırı + ödemeler + değerlendirme + imzalı ek URL'leri. */
export interface OrderDetail extends OrderWithEvents {
  viewer_role: CompanyKind;
  payments: Payment[];
  review: OrderReview | null;
  /** freight_rates (40HC) origin→dest transit günü; bilinmiyorsa null */
  transit_days: number | null;
  /** order_events.attachment_path → imzalı URL (docs kovası, 1 saat) */
  attachment_urls: Record<string, string>;
}

/** Sipariş listesinde "sizden eylem bekleyen" için: onay bekleyen ödemeli ve değerlendirilmiş siparişler. */
export interface OrderFlags {
  pending_payment_orders: Uuid[];
  reviewed_orders: Uuid[];
}

/** Alıcının kendi talebi (rfqs, her durum) + gelen teklifler. */
export interface MyRfq {
  id: Uuid;
  title: string;
  details: string;
  lang: "es" | "tr" | "en";
  translations: RfqBoardRow["translations"];
  category_id: Uuid | null;
  qty: number;
  unit: Unit;
  target_price_usd: number | null;
  dest_port: PortCode;
  needed_by: DateOnly | null;
  status: RfqStatus;
  quote_count: number;
  created_at: Timestamp;
  expires_at: Timestamp;
  quotes: {
    id: Uuid;
    status: QuoteStatus;
    total_usd: number;
    total_cbm: number;
    incoterm: Incoterm;
    created_at: Timestamp;
    conversation_id: Uuid;
    supplier: CompanySummary;
  }[];
}
