/// Depo (repository) arayüzleri.
///
/// Arayüz, veri kaynağından bağımsızdır: bu dalgada `fixture/` altındaki
/// sabit veri uygulaması, ikinci dalgada Supabase uygulaması aynı imzaların
/// arkasına girer. Dönüş tipleri BRIEF §2.2'deki RPC/görünüm çıktılarıyla
/// aynı şekilli modellerdir (`lib/domain/models.dart`).
///
/// Kurallar:
/// * Canlı değişen veri (`messages`, `conversations`, `orders`,
///   `order_events`) `Stream` döner; Supabase'de bu
///   Realtime `postgres_changes` aboneliğidir.
/// * Yazma işlemleri yalnız RPC'lerle yapılır; yöntem adı RPC adını izler.
/// * İş kuralı burada uygulanmaz; RPC hata verirse [RepoException] olarak
///   yukarı çıkar ve arayüz gösterir.
library;

import '../domain/models.dart';
import 'account_repositories.dart';
import 'outbox.dart';

export 'account_repositories.dart';
export 'catalog_admin_repository.dart';

class RepoException implements Exception {
  const RepoException(this.code, [this.message, this.hint]);

  /// Makine kodu: 'offline', 'not_found', 'forbidden', 'capacity',
  /// 'translation_unavailable', 'unknown'.
  final String code;
  final String? message;

  /// Arka ucun `hint` alanı (ör. `rate_limited` → pencere saniyesi).
  final String? hint;

  @override
  String toString() => 'RepoException($code${message == null ? '' : ': $message'})';
}

abstract interface class CatalogRepository {
  /// RPC `reference_data()`: limanlar, kategori ağacı, BCV kuru, sabitler.
  /// Önce disk önbelleği (varsa), sonra ağ.
  Stream<Fresh<ReferenceData>> watchReference();

  /// RPC `list_products` ilk sayfası; önce disk önbelleği, sonra ağ.
  Stream<Fresh<ProductPage>> watchProducts(ProductQuery query);

  /// RPC `list_products` herhangi bir sayfa (sonsuz kaydırma).
  Future<ProductPage> listProducts(ProductQuery query);

  /// RPC `list_products(p_ids)`: sohbetteki ürün kartları, bağlam bölmesi.
  Future<List<ProductListItem>> productCards(List<String> ids, {required String destPort});

  /// RPC `product_detail(p_slug, p_dest_port)` — ürün sayfası tek çağrı.
  Future<ProductDetail> product(String slug, {required String destPort});

  /// RPC `estimate_landed_cost`. İstemci formülü kopyalamaz (BRIEF §1.1).
  Future<LandedCost> estimateLandedCost({required String productId, required double qty, required String destPort});

  /// `catalog` kovasındaki görselin açık adresi; sabit veride null.
  String? catalogImageUrl(String path);
}

abstract interface class RfqRepository {
  /// Görünüm `rfq_board` (açık talepler); önce disk önbelleği, sonra ağ.
  Stream<Fresh<List<RfqItem>>> watchRfqBoard();

  /// `rfqs` tablosuna alıcının kendi talebi (RLS: sahibi ekler).
  Future<RfqItem> create({
    required String title,
    required String details,
    required double qty,
    required String unit,
    required String destPort,
    String? categoryId,
    double? targetPriceUsd,
    DateTime? neededBy,
  });

  /// Alıcının kendi talepleri (`rfqs`, her durumda) + gelen teklifler
  /// (konuşmaya bağlantı). Realtime: teklif mesajı / konuşma değişimi.
  Stream<List<MyRfq>> watchMyRfqs();

  /// Tek talep (`rfqs`; RLS: sahibi ya da konuşma karşı tarafı). Sohbetteki
  /// `kind='rfq'` kartı ve teklif formu için; göremezse null.
  Future<RfqItem?> rfqById(String id);

  /// Konuşmanın alıcısının açık talepleri (teklif formunda "talebe bağla").
  Future<List<RfqItem>> openRfqsForConversation(String conversationId);
}

/// Gönderilecek mesaj. `clientId` istemcide üretilir ve kuyrukta saklanır;
/// `send_message` aynı `client_id` için mevcut satırı döndürür, yani tekrar
/// gönderim güvenlidir.
class OutgoingMessage {
  const OutgoingMessage({
    required this.conversationId,
    required this.clientId,
    required this.body,
    required this.lang,
    required this.createdAt,
    this.kind = MessageKind.text,
    this.productId,
    this.rfqId,
  });

  factory OutgoingMessage.fromJson(Json j) => OutgoingMessage(
    conversationId: j['conversation_id'] as String,
    clientId: j['client_id'] as String,
    body: j['body'] as String,
    lang: j['lang'] as String,
    createdAt: DateTime.parse(j['created_at'] as String),
    kind: MessageKind.parse(j['kind'] as String),
    productId: j['product_id'] as String?,
    rfqId: j['rfq_id'] as String?,
  );

  final String conversationId;
  final String clientId;
  final String body;
  final String lang;
  final DateTime createdAt;
  final MessageKind kind;
  final String? productId;
  final String? rfqId;

  Json toJson() => {
    'conversation_id': conversationId,
    'client_id': clientId,
    'body': body,
    'lang': lang,
    'created_at': createdAt.toIso8601String(),
    'kind': kind.wire,
    'product_id': productId,
    'rfq_id': rfqId,
  };
}

abstract interface class MessagingRepository {
  /// Realtime `conversations`.
  Stream<List<ConversationSummary>> watchConversations();

  /// Realtime `messages` + yerel kuyruktaki gönderilmemiş mesajlar
  /// (`Delivery.queued`) aynı listede, zamana göre sıralı.
  Stream<List<Message>> watchMessages(String conversationId);

  /// Mesajı kuyruğa yazar ve hemen döner; bağlantı varsa RPC `send_message`
  /// ile gönderir. Arayüz iyimser satırı hemen gösterir.
  Future<void> send(OutgoingMessage message);

  /// RPC `mark_conversation_read`.
  Future<void> markRead(String conversationId);

  /// RPC `start_conversation` (alıcı) → konuşma id.
  Future<String> startConversation(String supplierCompanyId);

  /// `quotes` + `quote_items`; Realtime ile durum değişimi.
  Stream<Quote> watchQuote(String quoteId);

  /// Konuşmanın teklifleri (bağlam bölmesi için), yeniden eskiye.
  Stream<List<Quote>> watchQuotesFor(String conversationId);

  /// RPC `respond_quote` → kabulde sipariş id, retde null.
  Future<String?> respondQuote(String quoteId, {required bool accept});

  /// Web ucu `POST /api/translate {message_id}`. 503 ise
  /// `RepoException('translation_unavailable')`.
  Future<void> requestTranslation(String messageId);

  // ── app-orders: tedarikçi teklifi ve talebe yanıt ──

  /// RPC `start_conversation_from_rfq` (tedarikçi) → konuşma id. Talep sohbette
  /// yoksa ilk mesaj olarak `kind='rfq'` iliştirilir (web ile aynı).
  Future<String> startConversationFromRfq(String rfqId, {required String lang});

  /// RPC `send_quote` → teklif id.
  Future<String> sendQuote(String conversationId, QuoteDraft draft);

  /// RPC `withdraw_quote` (yalnız `sent`).
  Future<void> withdrawQuote(String quoteId);

  /// Teklif formu için tedarikçinin kendi ürünleri (taslak + aktif) ve kademeleri.
  Future<List<QuotableProduct>> quotableProducts();
}

abstract interface class OrderRepository {
  /// Realtime `orders`.
  Stream<List<Order>> watchOrders();

  /// Realtime `orders` + `order_events`.
  Stream<Order> watchOrder(String orderId);

  /// RPC `report_payment` → ödeme id.
  Future<String> reportPayment({
    required String orderId,
    required PaymentMethod method,
    required double amountUsd,
    required String reference,
  });

  /// RPC `advance_order` (alıcı için yalnız `delivered`, `cancelled`).
  Future<void> advance(String orderId, OrderStatus status, {String note = ''});

  // ── app-orders: iki rolün sipariş eylemleri ──

  /// RPC `advance_order` tüm parametreleriyle (ek: `docs/<order_id>/…`).
  Future<void> advanceOrder(
    String orderId,
    OrderStatus status, {
    String note = '',
    String? attachmentPath,
    String? vessel,
    String? blNumber,
  });

  /// RPC `report_payment` + dekont yolu → ödeme id.
  Future<String> reportPaymentWithProof({
    required String orderId,
    required PaymentMethod method,
    required double amountUsd,
    required String reference,
    String? proofPath,
  });

  /// RPC `confirm_payment` (tedarikçi).
  Future<void> confirmPayment(String paymentId);

  /// RPC `submit_review` (alıcı, yalnız `delivered`).
  Future<void> submitReview(String orderId, {required int rating, String comment = ''});

  /// `docs` kovasına `<order_id>/<zaman>-<ad>` yükler, yolu döner. İlerleme 0–1.
  /// Hatalar: `offline`, `timeout`, `file_too_large`, `unsupported_file`, `upload_failed`.
  Future<String> uploadOrderDoc(String orderId, UploadFile file, {void Function(double progress)? onProgress});

  /// Özel belge için imzalı adres (1 saat).
  Future<Uri> orderDocUrl(String path);
}

/// Kimlik ve oturum. Oturum `supabase_flutter` tarafından kalıcı tutulur.
abstract interface class AuthRepository {
  /// RPC `my_context()`; oturum açılınca/kapanınca yeniden yayınlanır.
  Stream<MyContext> watchContext();
  MyContext get context;

  Future<void> signIn({required String email, required String password});

  /// Kayıt; e-posta onayı kapalı olduğundan oturum hemen açılır,
  /// `profile` null döner → kayıt tamamlama.
  Future<void> signUp({required String email, required String password});
  Future<void> signOut();

  /// RPC `complete_onboarding` → şirket id.
  Future<String> completeOnboarding({
    required AccountRole role,
    required String fullName,
    required String companyName,
    String? region,
    String? city,
    String? phone,
    required String locale,
  });

  /// `my_context()`'i yeniden okur (okunmamış sayaçları dahil).
  Future<MyContext> refreshContext();
}

/// Bağlantı durumu. İkinci dalgada Supabase Realtime soket durumu ve
/// başarısız istekler bu akışı besler.
abstract interface class ConnectivitySource {
  Stream<bool> watchOnline();
  bool get isOnline;
}

/// Bütün depoların tek uygulamada birleşimi (sabit veri ya da Supabase).
abstract interface class Backend
    implements
        CatalogRepository,
        RfqRepository,
        MessagingRepository,
        OrderRepository,
        AuthRepository,
        ConnectivitySource,
        NotificationRepository,
        AccountRepository,
        FavoritesRepository {
  /// Çevrimdışı mesaj kuyruğu.
  Outbox get outbox;

  /// Sabit veri (demo) kipi mi.
  bool get isDemo;

  Future<void> dispose();
}
