/**
 * Veri katmanı arayüzü. Arayüz kodu yalnız bunu bilir; arkasında şimdilik sabit veri
 * (fixtures/), ikinci dalgada Supabase (RPC + görünümler) durur.
 *
 * Her yöntemin karşılığı yorumda yazılıdır. Kural: iş kuralı ve hesap (ör. indirilmiş
 * maliyet) veritabanındadır; Supabase uygulaması yalnız çağırır, hesap kopyalamaz.
 */
import type {
  Category,
  ConversationListItem,
  ConversationThread,
  CreateRfqInput,
  FxRate,
  LandedCost,
  ListProductsParams,
  Message,
  MyContext,
  OnboardingInput,
  OrderWithEvents,
  Port,
  PortCode,
  ProductDetail,
  ProductListRow,
  RfqBoardRow,
  SendMessageInput,
  Session,
  SupplierDirectoryRow,
  Timestamp,
  Uuid,
} from "./types";

import type { AccountMethods } from "./account-types";

export interface DataSource extends AccountMethods {
  /** rpc('my_context') — oturum yoksa alanlar null. Çağıranlar `getContext()` (istek başına önbellekli) kullanır. */
  getContext(): Promise<MyContext>;
  /** getContext'ten türetilir: profil yoksa null. */
  getSession(): Promise<Session | null>;
  /** rpc('complete_onboarding', …) → şirket id */
  completeOnboarding(input: OnboardingInput): Promise<Uuid>;

  // Referans
  /** select * from ports order by sort */
  listPorts(): Promise<Port[]>;
  /** categories (+ etkin ürün sayısı) */
  listCategories(): Promise<Category[]>;
  /** fx_rates son satır (USD→VES, BCV) */
  getFxRate(): Promise<FxRate>;

  // Katalog
  /** rpc('list_products', {p_dest_port, p_query, p_category, p_supplier, p_sort, p_limit, p_offset}) */
  listProducts(params: ListProductsParams): Promise<ProductListRow[]>;
  /** products (slug, status='active') + product_images + price_tiers + supplier_directory + categories */
  getProduct(slug: string, destPort?: PortCode): Promise<ProductDetail | null>;
  /** rpc('estimate_landed_cost', {p_product, p_qty, p_dest_port}) */
  estimateLandedCost(productId: Uuid, qty: number, destPort: PortCode): Promise<LandedCost>;
  /** supplier_directory where id = … */
  getSupplier(id: Uuid): Promise<SupplierDirectoryRow | null>;

  // Talepler
  /** rfq_board (açık talepler, created_at azalan) */
  listRfqs(filter?: { category?: string | null; limit?: number }): Promise<RfqBoardRow[]>;
  /** insert into rfqs (RLS: yalnız alıcı, kendi şirketi) → id */
  createRfq(input: CreateRfqInput): Promise<Uuid>;

  // Mesajlaşma
  /** conversations (oturum tarafına göre) + karşı şirket, last_message_at azalan */
  listConversations(): Promise<ConversationListItem[]>;
  /**
   * conversations + messages + başvurulan quotes/quote_items/products/rfqs.
   * Ürün kartı mesajlarının "puesto en" değeri `destPort` için hesaplanır (list_products satırı).
   * Mesajlar: en yeni `MESSAGE_PAGE` (ya da `opts.before` anından önceki `MESSAGE_PAGE`), eskiden yeniye.
   */
  getConversation(id: Uuid, destPort?: PortCode, opts?: { before?: Timestamp }): Promise<ConversationThread | null>;
  /** rpc('send_message', …) — client_id aynıysa mevcut satır döner */
  sendMessage(input: SendMessageInput): Promise<Message>;
  /** rpc('mark_conversation_read', {p_conversation}) */
  markConversationRead(id: Uuid): Promise<void>;
  /** rpc('start_conversation', {p_supplier_company}) → conversation id */
  startConversation(supplierCompanyId: Uuid): Promise<Uuid>;
  /** rpc('respond_quote', {p_quote, p_accept}) → sipariş id ya da null */
  respondQuote(quoteId: Uuid, accept: boolean): Promise<Uuid | null>;

  // Siparişler
  /** orders + order_events + karşı şirket + teklif */
  listOrders(): Promise<OrderWithEvents[]>;
}

/**
 * Tedarikçi paneli + halka açık tedarikçi vitrini (supplier ajanı). Arayüz birleştirme (declaration
 * merging) ile eklenir; uygulamalar `supabase/supplier.ts` ve `fixtures/supplier.ts`.
 */
export interface DataSource {
  /** products (kendi şirketi, her durum) + product_images + price_tiers — updated_at azalan */
  listMyProducts(): Promise<import("./types").MyProductRow[]>;
  /** products where id = … and company_id = kendi şirketi (başkasınınki → null) + görseller + kademeler */
  getMyProduct(id: import("./types").Uuid): Promise<import("./types").ProductEditable | null>;
  /** rpc('save_product', {p_id, p_product, p_tiers, p_images}) — tek işlem; kademe/görsel tam liste eşitlenir → {id, slug} */
  saveProduct(input: import("./types").ProductInput): Promise<{ id: import("./types").Uuid; slug: string }>;
  /** update products set status */
  setProductStatus(id: import("./types").Uuid, status: import("./types").ProductStatus): Promise<void>;
  /** delete from products (+ catalog görselleri); teklif/mesajda geçiyorsa `product_in_use` */
  deleteProduct(id: import("./types").Uuid): Promise<void>;
  /** rpc('resolve_duty', {p_hs_code, p_category}) — hs öneki → fasıl (kategori faslı yedek) → varsayılan */
  lookupDuty(hsCode: string | null, categoryId: import("./types").Uuid | null): Promise<import("./types").DutyLookup>;
  /** companies (kendi) + company_private */
  getMyCompany(): Promise<import("./types").CompanyProfile | null>;
  /** update companies (vitrin sütunları) + update company_private */
  updateMyCompany(input: import("./types").CompanyProfileInput): Promise<void>;
  /** rpc('request_verification', {p_note}) */
  requestVerification(note: string | null): Promise<void>;
  /** supplier_directory where slug = … */
  getSupplierBySlug(slug: string): Promise<import("./types").SupplierDirectoryRow | null>;
  /** supplier_directory (kategori: category_slugs @> {slug}) — doğrulanmış önce, puan, ürün sayısı */
  listSuppliers(filter?: { category?: string | null }): Promise<import("./types").SupplierDirectoryRow[]>;
  /** supplier_reviews where supplier_company_id = … order by created_at desc */
  listSupplierReviews(companyId: import("./types").Uuid, limit?: number): Promise<import("./types").SupplierReview[]>;
}

/**
 * Teklif oluşturma + sipariş akışı (orders ajanı). Declaration merging ile eklenir;
 * uygulamalar `supabase/orders.ts` ve `fixtures/orders.ts`.
 */
export interface DataSource {
  /** conversations + karşı şirket + sohbette geçen açık talepler (rfq_board) */
  getQuoteComposer(conversationId: import("./types").Uuid): Promise<import("./types").QuoteComposerContext | null>;
  /** products (kendi şirketi, paused hariç) + price_tiers */
  listQuoteProducts(): Promise<import("./types").QuoteProductOption[]>;
  /** rpc('send_quote', {p_conversation, p_quote, p_items}) → teklif id */
  sendQuote(conversationId: import("./types").Uuid, quote: import("./types").QuoteDraft, items: import("./types").QuoteDraftItem[]): Promise<import("./types").Uuid>;
  /** rpc('withdraw_quote', {p_quote}) */
  withdrawQuote(quoteId: import("./types").Uuid): Promise<void>;
  /** rpc('start_conversation_from_rfq', {p_rfq}) + (konuşmada yoksa) send_message(kind='rfq', p_rfq) → konuşma id */
  startConversationFromRfq(rfqId: import("./types").Uuid, lang: "es" | "tr" | "en"): Promise<import("./types").Uuid>;
  /** rfq_board where id = … (açık talep) */
  getRfq(id: import("./types").Uuid): Promise<import("./types").RfqBoardRow | null>;
  /** rfqs (kendi şirketi, her durum) + quotes (rfq_id) + tedarikçi şirketleri; id verilirse yalnız o */
  listMyRfqs(id?: import("./types").Uuid): Promise<import("./types").MyRfq[]>;
  /** orders + order_events + payments + quotes + reviews + freight_rates + imzalı URL'ler */
  getOrder(id: import("./types").Uuid): Promise<import("./types").OrderDetail | null>;
  /** payments (confirmed_at null) + reviews → sipariş kimlikleri */
  getOrderFlags(): Promise<import("./types").OrderFlags>;
  /** rpc('advance_order', {p_order, p_status, p_note, p_attachment_path, p_vessel, p_bl_number}) */
  advanceOrder(input: {
    order_id: import("./types").Uuid;
    status: import("./types").OrderStatus;
    note?: string;
    attachment_path?: string | null;
    vessel?: string | null;
    bl_number?: string | null;
  }): Promise<void>;
  /** rpc('report_payment', {p_order, p_method, p_amount_usd, p_reference, p_proof_path}) → ödeme id */
  reportPayment(input: {
    order_id: import("./types").Uuid;
    method: import("./types").PaymentMethod;
    amount_usd: number;
    reference: string;
    proof_path: string | null;
  }): Promise<import("./types").Uuid>;
  /** rpc('confirm_payment', {p_payment}) */
  confirmPayment(paymentId: import("./types").Uuid): Promise<void>;
  /** rpc('submit_review', {p_order, p_rating, p_comment}) */
  submitReview(orderId: import("./types").Uuid, rating: number, comment: string): Promise<void>;
}
