import 'dart:async';
import 'dart:math' as math;

import '../../domain/models.dart';
import '../../domain/notifications.dart';
import '../outbox.dart';
import '../repositories.dart';
import 'fixture_data.dart';
import 'fixture_notifications.dart';
import 'landed_cost.dart';
// Tedarikçi kataloğu / şirket profili / vitrin (ayrı dosya, aynı kitaplık).
import '../../domain/catalog_admin.dart';

part 'fixture_catalog_admin.dart';

/// Sabit veri kipinde açılıştaki oturum.
enum AuthStart { anonymous, buyer, supplier, needsOnboarding }

/// Bellekte duran sabit veri arka ucu: bütün depo arayüzlerini tek nesnede
/// uygular, yazma işlemlerinde RPC'lerin yan etkilerini (sipariş, olay,
/// sistem mesajı) taklit eder. Supabase deposu gelince yalnız testlerde ve
/// `--dart-define` verilmeden açılan demo kipinde kullanılır.
class FixtureBackend implements Backend {
  FixtureBackend({
    required DateTime Function() clock,
    this.latency = const Duration(milliseconds: 280),
    OutboxStore? outboxStore,
    AuthStart auth = AuthStart.buyer,
  }) : _clock = clock,
       _data = FixtureData(clock()) {
    // Tedarikçi bakışı verisi (app-orders): alıcı oturumu `buyer_id` süzgeciyle görmez.
    _messages = [..._data.messages, ..._data.supplierMessages];
    _quotes = {
      for (final q in [..._data.quotes, ..._data.supplierQuotes]) q['id'] as String: Json.of(q),
    };
    _orders = {
      for (final o in [..._data.orders, ..._data.supplierOrders])
        o['id'] as String: {
          ...o,
          'order_events': <Json>[for (final e in o['order_events'] as List<dynamic>) Json.of(e as Json)],
          'payments': <Json>[for (final p in o['payments'] as List<dynamic>) Json.of(p as Json)],
        },
    };
    _convs = [
      for (final c in [..._data.conversations, ..._data.supplierConversations]) Json.of(c),
    ];
    _products = _data.products;
    _rfqs = [for (final r in _data.rfqs) RfqItem.fromJson(r)];
    _ctx = switch (auth) {
      AuthStart.anonymous => MyContext.anonymous,
      AuthStart.buyer => _buyerContext(),
      AuthStart.supplier => _supplierContext(),
      AuthStart.needsOnboarding => const MyContext(email: 'nuevo@trato.test'),
    };
    _unread = {for (final c in _convs) c['id'] as String: c['unread'] as int};
    outbox = Outbox(store: outboxStore ?? MemoryOutboxStore(), sender: _deliver, currentOwner: () => _outboxOwner);
    unawaited(outbox.bindTo(_outboxOwner));
    _outboxSub = outbox.changes.listen((_) => _touch('outbox'));
    _seedAccountState();
  }

  final DateTime Function() _clock;
  final FixtureData _data;

  /// Ağ gecikmesi taklidi (yükleniyor durumları görünsün). Testlerde sıfır.
  final Duration latency;

  late final List<Json> _messages;
  late final List<Json> _convs;
  late final List<Json> _products;
  late final Map<String, Json> _quotes;
  late final Map<String, Json> _orders;
  late List<RfqItem> _rfqs;
  late final Map<String, int> _unread;
  @override
  late final Outbox outbox;

  bool _online = true;
  late MyContext _ctx;
  final _ctxCtl = StreamController<MyContext>.broadcast();
  late final StreamSubscription<void> _outboxSub;
  int _seq = 200;

  final _changes = StreamController<String>.broadcast();
  final _onlineCtl = StreamController<bool>.broadcast();

  Future<void> _wait() => latency == Duration.zero ? Future.value() : Future.delayed(latency);

  /// Canlı akış taklidi: önce değişikliklere abone olur, sonra ilk değeri
  /// verir (arada gelen değişiklik kaçmaz). Supabase'de Realtime kanalı.
  Stream<T> _live<T>(String topic, T Function() read, {String? alsoOn}) {
    StreamSubscription<String>? sub;
    late final StreamController<T> ctl;
    void emit() {
      try {
        ctl.add(read());
      } catch (e, st) {
        ctl.addError(e, st);
      }
    }

    ctl = StreamController<T>(
      onListen: () {
        sub = _changes.stream.listen((t) {
          if (t == topic || t == '*' || (alsoOn != null && t == alsoOn)) emit();
        });
        emit();
      },
      onCancel: () => sub?.cancel(),
    );
    return ctl.stream;
  }

  void _touch(String topic) => _changes.add(topic);

  // ───────────────────────── Bağlantı ─────────────────────────

  @override
  bool get isOnline => _online;

  @override
  Stream<bool> watchOnline() async* {
    yield _online;
    yield* _onlineCtl.stream;
  }

  /// Yalnız demo/test: bağlantıyı kes/aç. Açılınca kuyruk boşaltılır.
  Future<void> setOnline(bool value) async {
    if (_online == value) return;
    _online = value;
    _onlineCtl.add(value);
    if (value) {
      await outbox.bindTo(_outboxOwner);
      await outbox.flush();
    }
  }

  // ───────────────────────── Katalog ─────────────────────────

  @override
  bool get isDemo => true;

  @override
  String? catalogImageUrl(String path) => null;

  @override
  Stream<Fresh<ReferenceData>> watchReference() async* {
    await _wait();
    yield Fresh(
      ReferenceData.fromJson({
        'ports': FixtureData.ports,
        'categories': [
          for (final c in FixtureData.categories)
            {...c, 'product_count': _products.where((p) => p['category_id'] == c['id']).length},
        ],
        'fx': {..._data.fx, 'base': 'USD', 'quote': 'VES'},
        'constants': const {
          'usable_cbm': {'20DC': 28, '40HC': 68},
          'default_dest_port': 'VELAG',
        },
      }),
      fetchedAt: _clock(),
    );
  }

  Json _landed(Json p, double qty, String dest) {
    final cat = FixtureData.categories.firstWhere((c) => c['id'] == p['category_id']);
    return estimateLandedCostFixture(
      product: p,
      qty: qty,
      destPort: dest,
      freightRates: FixtureData.freightRates,
      dutyRates: FixtureData.dutyRates,
      fx: _data.fx,
      categoryHsChapter: cat['hs_chapter'] as String?,
    );
  }

  static String _fold(String s) {
    const from = 'áéíóúüñçğışöÁÉÍÓÚÜÑÇĞİŞÖ';
    const to = 'aeiouuncgisoAEIOUUNCGISO';
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final i = from.indexOf(ch);
      b.write(i >= 0 ? to[i] : ch);
    }
    return b.toString().toLowerCase();
  }

  @override
  Stream<Fresh<ProductPage>> watchProducts(ProductQuery query) async* {
    yield Fresh(await listProducts(query), fetchedAt: _clock());
  }

  @override
  Future<ProductPage> listProducts(ProductQuery q) async {
    await _wait();
    final needle = _fold(q.query.trim());
    final rows = <Json>[];
    for (final p in _products) {
      if ((p['status'] ?? 'active') != 'active') continue; // taslak/duraklatılmış pazarda yok
      if (q.categoryId != null && p['category_id'] != q.categoryId) continue;
      if (q.supplierId != null && p['company_id'] != q.supplierId) continue;
      final s = FixtureData.suppliers[p['company_id']]!;
      if (needle.isNotEmpty) {
        final title = (p['title'] as Json).values.join(' ');
        final hay = _fold('$title ${s['name']} ${p['hs_code']}');
        if (!needle.split(RegExp(r'\s+')).every(hay.contains)) continue;
      }
      final moq = (p['moq'] as num).toDouble();
      final tiers = (p['price_tiers'] as List<dynamic>).cast<Json>();
      final landed = _landed(p, moq, q.destPort);
      rows.add({
        'id': p['id'],
        'slug': p['slug'],
        'title': p['title'],
        'category_id': p['category_id'],
        'image_path': null,
        'company_id': s['id'],
        'company_name': s['name'],
        'company_slug': s['slug'],
        'company_verification': s['verification'],
        'moq': moq,
        'unit': p['unit'],
        'fob_port': p['fob_port'],
        'price_moq_usd': tiers.first['unit_price_usd'],
        'price_best_usd': tiers.last['unit_price_usd'],
        'lead_time_days': p['lead_time_days'],
        'landed_unit_usd': landed['per_unit_usd'],
        'dest_port': q.destPort,
        'transit_days': landed['transit_days'],
        'freight_included': true,
        '_created': p['created_at'],
      });
    }
    switch (q.sort) {
      case ProductSort.relevance:
        break;
      case ProductSort.landedAsc:
        rows.sort((a, b) => (a['landed_unit_usd'] as num).compareTo(b['landed_unit_usd'] as num));
      case ProductSort.priceAsc:
        rows.sort((a, b) => (a['price_moq_usd'] as num).compareTo(b['price_moq_usd'] as num));
      case ProductSort.newest:
        rows.sort((a, b) => (b['_created'] as String).compareTo(a['_created'] as String));
    }
    return ProductPage(
      items: [for (final r in rows.skip(q.offset).take(q.limit)) ProductListItem.fromJson(r)],
      total: rows.length,
      offset: q.offset,
    );
  }

  Json _productJson(String idOrSlug) => _products.firstWhere(
    (p) => p['slug'] == idOrSlug || p['id'] == idOrSlug,
    orElse: () => throw const RepoException('not_found'),
  );

  @override
  Future<ProductDetail> product(String slug, {required String destPort}) async {
    await _wait();
    final p = _productJson(slug);
    final cat = FixtureData.categories.firstWhere((c) => c['id'] == p['category_id']);
    final tiers = (p['price_tiers'] as List<dynamic>).cast<Json>();
    return ProductDetail.fromJson({
      'product': p,
      'category': {...cat, 'parent': null},
      'images': const <Json>[],
      'tiers': [
        for (final t in tiers)
          () {
            final l = _landed(p, (t['min_qty'] as num).toDouble(), destPort);
            return {
              ...t,
              'landed_unit_usd': l['per_unit_usd'],
              'landed_unit_usd_low': l['per_unit_usd_low'],
              'landed_unit_usd_high': l['per_unit_usd_high'],
              'freight_included': true,
            };
          }(),
      ],
      'company': FixtureData.suppliers[p['company_id']],
      'landed': _landed(p, (p['moq'] as num).toDouble(), destPort),
      'more_from_supplier': const <Json>[],
    });
  }

  Json _cardRow(Json p, String destPort) {
    final s = FixtureData.suppliers[p['company_id']]!;
    final moq = (p['moq'] as num).toDouble();
    final tiers = (p['price_tiers'] as List<dynamic>).cast<Json>();
    return {
      ...p,
      'company_id': s['id'],
      'company_name': s['name'],
      'company_slug': s['slug'],
      'company_verification': s['verification'],
      'price_moq_usd': tiers.first['unit_price_usd'],
      'price_best_usd': tiers.last['unit_price_usd'],
      'landed_unit_usd': _landed(p, moq, destPort)['per_unit_usd'],
      'dest_port': destPort,
    };
  }

  @override
  Future<List<ProductListItem>> productCards(List<String> ids, {required String destPort}) async {
    await _wait();
    return [
      for (final id in ids)
        if (_products.any((p) => p['id'] == id)) ProductListItem.fromJson(_cardRow(_productJson(id), destPort)),
    ];
  }

  @override
  Future<LandedCost> estimateLandedCost({
    required String productId,
    required double qty,
    required String destPort,
  }) async {
    await _wait();
    if (qty <= 0) throw const RepoException('invalid_qty');
    return LandedCost.fromJson(_landed(_productJson(productId), qty, destPort));
  }

  // ───────────────────────── Talepler ─────────────────────────

  @override
  Stream<Fresh<List<RfqItem>>> watchRfqBoard() => _live(
    'rfqs',
    () => Fresh(
      [
        for (final r in _rfqs)
          if (r.status == RfqStatus.open)
            _asSupplier ? _rfqCopy(r, mine: false, quotedByMe: _quotedRfqs.contains(r.id)) : r,
      ]..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
      fetchedAt: _clock(),
    ),
  );

  @override
  Future<RfqItem> create({
    required String title,
    required String details,
    required double qty,
    required String unit,
    required String destPort,
    String? categoryId,
    double? targetPriceUsd,
    DateTime? neededBy,
  }) async {
    await _wait();
    if (!_online) throw const RepoException('offline');
    final now = _clock();
    final r = RfqItem(
      id: 'r-${_seq++}',
      categoryId: categoryId,
      title: title,
      details: details,
      lang: 'es',
      translations: const {},
      qty: qty,
      unit: unit,
      targetPriceUsd: targetPriceUsd,
      destPort: destPort,
      neededBy: neededBy,
      status: RfqStatus.open,
      quoteCount: 0,
      createdAt: now,
      expiresAt: now.add(const Duration(days: 30)),
      buyerRegion: FixtureData.buyerAccount['region'] as String,
      buyerVerified: true,
      mine: true,
    );
    _rfqs = [r, ..._rfqs];
    _touch('rfqs');
    return r;
  }

  // ───────────────────────── Mesajlaşma ─────────────────────────

  String _preview(Json m) {
    final kind = m['kind'] as String;
    if (kind != 'text') return '';
    final tr = (m['translations'] as Map<String, dynamic>? ?? const {})['es'] as String?;
    return tr ?? m['body'] as String;
  }

  List<ConversationSummary> _conversations() {
    final out = <ConversationSummary>[];
    for (final c in _convs) {
      if (!_visibleConv(c)) continue;
      final id = c['id'] as String;
      final msgs = _messages.where((m) => m['conversation_id'] == id).toList()
        ..sort((a, b) => (a['created_at'] as String).compareTo(b['created_at'] as String));
      final last = msgs.isEmpty ? null : msgs.last;
      out.add(
        ConversationSummary.fromJson({
          'id': id,
          'counterpart': _asSupplier
              ? FixtureData.buyers[c['buyer_id'] ?? FixtureData.buyerCompanyId]
              : FixtureData.suppliers[c['supplier_id']],
          'unread': _unread[id] ?? 0,
          'last_message_at': last?['created_at'],
          'last_message_preview': last == null ? null : _preview(last),
          'last_message_kind': last?['kind'],
        }),
      );
    }
    out.sort((a, b) => (b.lastMessageAt ?? DateTime(0)).compareTo(a.lastMessageAt ?? DateTime(0)));
    return out;
  }

  @override
  Stream<List<ConversationSummary>> watchConversations() => _live('conversations', _conversations);

  List<Message> _messagesFor(String conversationId) {
    final rows = [
      for (final m in _messages)
        if (m['conversation_id'] == conversationId) Message.fromJson(m, myProfileId: _myProfileId),
    ];
    final sentIds = {for (final m in rows) m.clientId};
    final failedIds = {for (final o in outbox.failed) o.clientId};
    for (final o in [...outbox.pending, ...outbox.failed]) {
      if (o.conversationId != conversationId || sentIds.contains(o.clientId)) continue;
      rows.add(
        Message(
          id: 'local-${o.clientId}',
          conversationId: o.conversationId,
          senderId: _myProfileId,
          kind: o.kind,
          body: o.body,
          lang: o.lang,
          clientId: o.clientId,
          createdAt: o.createdAt,
          productId: o.productId,
          delivery: failedIds.contains(o.clientId) ? Delivery.failed : Delivery.queued,
          mine: true,
        ),
      );
    }
    rows.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return rows;
  }

  @override
  Stream<List<Message>> watchMessages(String conversationId) =>
      _live('messages:$conversationId', () => _messagesFor(conversationId), alsoOn: 'outbox');

  /// Kuyruktan sunucuya: `send_message` taklidi (client_id ile tekil).
  Future<void> _deliver(OutgoingMessage o) async {
    if (!_online) throw const RepoException('offline');
    await _wait();
    if (!_online) throw const RepoException('offline');
    if (_messages.any((m) => m['client_id'] == o.clientId)) return;
    _messages.add({
      'id': 'm-${_seq++}',
      'conversation_id': o.conversationId,
      'sender_id': _myProfileId,
      'kind': o.kind.wire,
      'body': o.body,
      'lang': o.lang,
      'translations': <String, String>{},
      'product_id': o.productId,
      'rfq_id': o.rfqId,
      'client_id': o.clientId,
      'created_at': o.createdAt.toIso8601String(),
    });
    _touch('messages:${o.conversationId}');
    _touch('conversations');
  }

  @override
  Future<void> send(OutgoingMessage message) async {
    final owner = _outboxOwner;
    if (owner == null) throw const RepoException('not_authenticated');
    await outbox.bindTo(owner);
    await outbox.enqueue(message);
    if (_online) unawaited(outbox.flush());
  }

  @override
  Future<void> markRead(String conversationId) async {
    if ((_unread[conversationId] ?? 0) == 0) return;
    _unread[conversationId] = 0;
    _touch('conversations');
  }

  @override
  Future<String> startConversation(String supplierCompanyId) async {
    await _wait();
    final existing = _convs.where((c) => c['supplier_id'] == supplierCompanyId);
    if (existing.isNotEmpty) return existing.first['id'] as String;
    final id = 'c-${_seq++}';
    _convs.add({'id': id, 'supplier_id': supplierCompanyId, 'unread': 0});
    _touch('conversations');
    return id;
  }

  Quote _quote(String id) {
    final q = _quotes[id];
    if (q == null) throw const RepoException('not_found');
    return Quote.fromJson(q);
  }

  @override
  Stream<Quote> watchQuote(String quoteId) => _live('quote:$quoteId', () => _quote(quoteId));

  @override
  Stream<List<Quote>> watchQuotesFor(String conversationId) => _live(
    'quotes:$conversationId',
    () => [
      for (final q in _quotes.values)
        if (q['conversation_id'] == conversationId) Quote.fromJson(q),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
  );

  @override
  Future<String?> respondQuote(String quoteId, {required bool accept}) async {
    await _wait();
    if (!_online) throw const RepoException('offline');
    final q = _quotes[quoteId];
    if (q == null) throw const RepoException('not_found');
    if (q['status'] != 'sent') throw const RepoException('quote_not_open');
    final now = _clock().toIso8601String();
    final conv = q['conversation_id'] as String;
    q['status'] = accept ? 'accepted' : 'declined';
    q['responded_at'] = now;
    String? orderId;
    if (accept) {
      orderId = 'o-${_seq++}';
      final buyerOrders = _orders.values.where((o) => o['buyer_id'] == null).length;
      final number = 'TRT-26-000${122 + buyerOrders - 4}';
      q['order_id'] = orderId;
      final convRow = _convs.firstWhere((c) => c['id'] == conv);
      final supplierId = convRow['supplier_id'];
      _orders[orderId] = {
        'id': orderId,
        'number': number,
        'quote_id': quoteId,
        'conversation_id': conv,
        'supplier_id': supplierId,
        if (convRow['buyer_id'] != null) 'buyer_id': convRow['buyer_id'],
        'status': 'confirmed',
        'total_usd': q['total_usd'],
        'paid_usd': 0,
        'created_at': now,
        'updated_at': now,
        'order_events': [
          {'id': 'e-${_seq++}', 'status': 'confirmed', 'note': '', 'created_at': now},
        ],
        'payments': <Json>[],
      };
      _touch('orders');
    }
    _messages.add({
      'id': 'm-${_seq++}',
      'conversation_id': conv,
      'sender_id': null,
      'kind': 'system',
      'body': '',
      'lang': null,
      'translations': <String, String>{},
      'quote_id': quoteId,
      'system_event': accept ? 'quote_accepted' : 'quote_declined',
      'client_id': 'sys-${_seq++}',
      'created_at': now,
    });
    _touch('quote:$quoteId');
    _touch('quotes:$conv');
    _touch('messages:$conv');
    _touch('conversations');
    return orderId;
  }

  @override
  Future<void> requestTranslation(String messageId) async {
    await _wait();
    // Sabit veri kipinde çeviri servisi yok: web ucunun 503 davranışı.
    throw const RepoException('translation_unavailable');
  }

  // ───────────────────────── Siparişler ─────────────────────────

  Order _order(String id) {
    final o = _orders[id];
    if (o == null) throw const RepoException('not_found');
    return Order.fromJson({
      ...o,
      'supplier': FixtureData.suppliers[o['supplier_id']],
      'buyer': FixtureData.buyers[o['buyer_id'] ?? FixtureData.buyerCompanyId],
      'quote': _quotes[o['quote_id']],
    });
  }

  @override
  Stream<List<Order>> watchOrders() => _live(
    'orders',
    () => [
      for (final e in _orders.entries)
        if (_visibleOrder(e.value)) _order(e.key),
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)),
  );

  @override
  Stream<Order> watchOrder(String orderId) => _live('orders', () => _order(orderId));

  void _event(Json o, OrderStatus s, String note) {
    final now = _clock().toIso8601String();
    o['status'] = s.wire;
    o['updated_at'] = now;
    (o['order_events'] as List<dynamic>).add({'id': 'e-${_seq++}', 'status': s.wire, 'note': note, 'created_at': now});
    final conv = o['conversation_id'] as String;
    _messages.add({
      'id': 'm-${_seq++}',
      'conversation_id': conv,
      'sender_id': null,
      'kind': 'system',
      'body': '',
      'lang': null,
      'translations': <String, String>{},
      'system_event': 'order_status:${s.wire}',
      'client_id': 'sys-${_seq++}',
      'created_at': now,
    });
    _touch('orders');
    _touch('messages:$conv');
    _touch('conversations');
  }

  @override
  Future<String> reportPayment({
    required String orderId,
    required PaymentMethod method,
    required double amountUsd,
    required String reference,
  }) async {
    await _wait();
    if (!_online) throw const RepoException('offline');
    final o = _orders[orderId];
    if (o == null) throw const RepoException('not_found');
    if (o['status'] != 'proforma_sent') throw const RepoException('invalid_status');
    final id = 'pay-${_seq++}';
    (o['payments'] as List<dynamic>).add({
      'id': id,
      'method': method.wire,
      'amount_usd': amountUsd,
      'reference': reference,
      'reported_at': _clock().toIso8601String(),
    });
    _event(o, OrderStatus.paymentReported, '');
    return id;
  }

  @override
  Future<void> advance(String orderId, OrderStatus status, {String note = ''}) async {
    await _wait();
    if (!_online) throw const RepoException('offline');
    final o = _orders[orderId];
    if (o == null) throw const RepoException('not_found');
    final current = OrderStatus.parse(o['status'] as String);
    final allowed = switch (status) {
      OrderStatus.delivered => current == OrderStatus.shipped || current == OrderStatus.inCustoms,
      OrderStatus.cancelled => current.step >= 0 && current.step < OrderStatus.shipped.step,
      _ => false,
    };
    if (!allowed) throw const RepoException('invalid_status');
    _event(o, status, note);
  }

  // ───────────────────────── Teklif, talep yanıtı, sipariş eylemleri (app-orders) ─────────────────────────

  bool get _asSupplier => _ctx.role == AccountRole.supplier;
  String get _myProfileId => _ctx.account?.profileId ?? FixtureData.buyerProfileId;

  /// Giden kuyruğun sahibi: oturumdaki kullanıcı (oturumsuz: yok).
  String? get _outboxOwner => _ctx.account?.profileId ?? _ctx.email;
  String? get _myCompanyId => _ctx.account?.companyId;

  /// Tedarikçi: kendi konuşmaları; alıcı (ve oturumsuz demo): `co-buyer` konuşmaları.
  bool _visibleConv(Json c) => _asSupplier
      ? c['supplier_id'] == _myCompanyId
      : (c['buyer_id'] ?? FixtureData.buyerCompanyId) == FixtureData.buyerCompanyId;

  bool _visibleOrder(Json o) => _asSupplier
      ? o['supplier_id'] == _myCompanyId
      : (o['buyer_id'] ?? FixtureData.buyerCompanyId) == FixtureData.buyerCompanyId;

  /// Tedarikçinin teklif verdiği talepler (`rfq_board.quoted_by_me`).
  final Set<String> _quotedRfqs = {};

  /// Testler için: bir sonraki yükleme bu kodla başarısız olur (ör. `offline`).
  String? debugFailNextUpload;

  RfqItem _rfqCopy(RfqItem r, {bool? mine, bool? quotedByMe, int? quoteCount, RfqStatus? status}) => RfqItem(
    id: r.id,
    categoryId: r.categoryId,
    title: r.title,
    details: r.details,
    lang: r.lang,
    translations: r.translations,
    qty: r.qty,
    unit: r.unit,
    targetPriceUsd: r.targetPriceUsd,
    destPort: r.destPort,
    neededBy: r.neededBy,
    status: status ?? r.status,
    quoteCount: quoteCount ?? r.quoteCount,
    createdAt: r.createdAt,
    expiresAt: r.expiresAt,
    buyerRegion: r.buyerRegion,
    buyerVerified: r.buyerVerified,
    mine: mine ?? r.mine,
    quotedByMe: quotedByMe ?? r.quotedByMe,
  );

  /// Sabit veride talebin alıcısı: alıcının kendi talepleri `co-buyer`, diğerleri `co-llanos`.
  String _rfqBuyer(RfqItem r) => r.mine ? FixtureData.buyerCompanyId : 'co-llanos';

  RfqItem _rfqView(RfqItem r) => _asSupplier ? _rfqCopy(r, mine: false, quotedByMe: _quotedRfqs.contains(r.id)) : r;

  void _fail() {
    if (!_online) throw const RepoException('offline');
  }

  Json _sysMessage(String conv, String event, {String? quoteId}) => {
    'id': 'm-${_seq++}',
    'conversation_id': conv,
    'sender_id': null,
    'kind': 'system',
    'body': '',
    'lang': null,
    'translations': <String, String>{},
    'quote_id': quoteId,
    'system_event': event,
    'client_id': 'sys-${_seq++}',
    'created_at': _clock().toIso8601String(),
  };

  @override
  Future<String> startConversationFromRfq(String rfqId, {required String lang}) async {
    await _wait();
    _fail();
    if (!_asSupplier) throw const RepoException('not_supplier');
    final r = _rfqs.where((x) => x.id == rfqId).firstOrNull;
    if (r == null) throw const RepoException('rfq_not_found');
    if (r.status != RfqStatus.open) throw const RepoException('rfq_closed');
    final buyer = _rfqBuyer(r);
    var conv = _convs
        .where((c) => c['supplier_id'] == _myCompanyId && (c['buyer_id'] ?? FixtureData.buyerCompanyId) == buyer)
        .firstOrNull;
    if (conv == null) {
      conv = {'id': 'c-${_seq++}', 'supplier_id': _myCompanyId, 'buyer_id': buyer, 'unread': 0};
      _convs.add(conv);
    }
    final id = conv['id'] as String;
    if (!_messages.any((m) => m['conversation_id'] == id && m['rfq_id'] == rfqId)) {
      _messages.add({
        'id': 'm-${_seq++}',
        'conversation_id': id,
        'sender_id': _myProfileId,
        'kind': 'rfq',
        'body': '',
        'lang': lang,
        'translations': <String, String>{},
        'rfq_id': rfqId,
        'client_id': 'cl-rfq-${_seq++}',
        'created_at': _clock().toIso8601String(),
      });
    }
    _touch('conversations');
    _touch('messages:$id');
    return id;
  }

  @override
  Future<String> sendQuote(String conversationId, QuoteDraft draft) async {
    await _wait();
    _fail();
    if (!_asSupplier) throw const RepoException('not_supplier');
    if (draft.items.isEmpty) throw const RepoException('empty_quote');
    final today = _clock();
    if (draft.validUntil.isBefore(DateTime(today.year, today.month, today.day))) {
      throw const RepoException('invalid_valid_until');
    }
    for (final i in draft.items) {
      if (i.qty <= 0 || i.unitPriceUsd < 0 || i.description.trim().isEmpty) throw const RepoException('invalid_item');
    }
    if (draft.rfqId != null) {
      final r = _rfqs.where((x) => x.id == draft.rfqId).firstOrNull;
      if (r == null) throw const RepoException('rfq_not_found');
      if (r.status != RfqStatus.open) throw const RepoException('rfq_closed');
    }
    final id = 'q-${_seq++}';
    final now = _clock().toIso8601String();
    var n = 0;
    var cbm = 0.0;
    final items = <Json>[];
    for (final i in draft.items) {
      n++;
      final p = i.productId == null ? null : _products.where((x) => x['id'] == i.productId).firstOrNull;
      final c = i.cbm ?? (p == null ? 0.0 : (QuotableProduct.fromJson(p).cbmFor(i.qty) ?? 0.0));
      cbm += c;
      items.add({
        'id': '$id-$n',
        'product_id': i.productId,
        'description': i.description,
        'qty': i.qty,
        'unit': i.unit,
        'unit_price_usd': i.unitPriceUsd,
        'cbm': c,
        'sort': n,
      });
    }
    _quotes[id] = {
      'id': id,
      'number': 'COT-0$_seq',
      'conversation_id': conversationId,
      'rfq_id': draft.rfqId,
      'status': 'sent',
      ...draft.quoteJson(),
      'total_usd': draft.totalUsd,
      'total_cbm': (cbm * 1000).round() / 1000,
      'created_at': now,
      'quote_items': items,
    };
    _messages.add({
      'id': 'm-${_seq++}',
      'conversation_id': conversationId,
      'sender_id': _myProfileId,
      'kind': 'quote',
      'body': '',
      'lang': _ctx.account?.locale,
      'translations': <String, String>{},
      'quote_id': id,
      'rfq_id': draft.rfqId,
      'client_id': 'cl-$id',
      'created_at': now,
    });
    if (draft.rfqId != null) {
      _quotedRfqs.add(draft.rfqId!);
      _rfqs = [for (final r in _rfqs) r.id == draft.rfqId ? _rfqCopy(r, quoteCount: r.quoteCount + 1) : r];
      _touch('rfqs');
    }
    _touch('quotes:$conversationId');
    _touch('messages:$conversationId');
    _touch('conversations');
    return id;
  }

  @override
  Future<void> withdrawQuote(String quoteId) async {
    await _wait();
    _fail();
    final q = _quotes[quoteId];
    if (q == null) throw const RepoException('not_participant');
    if (q['status'] != 'sent') throw const RepoException('invalid_transition');
    q['status'] = 'withdrawn';
    q['responded_at'] = _clock().toIso8601String();
    final conv = q['conversation_id'] as String;
    _messages.add(_sysMessage(conv, 'quote_withdrawn', quoteId: quoteId));
    final rfq = q['rfq_id'] as String?;
    if (rfq != null) {
      _quotedRfqs.remove(rfq);
      _touch('rfqs');
    }
    _touch('quote:$quoteId');
    _touch('quotes:$conv');
    _touch('messages:$conv');
    _touch('conversations');
  }

  @override
  Future<List<QuotableProduct>> quotableProducts() async {
    await _wait();
    return [
      for (final p in _products)
        if (p['company_id'] == _myCompanyId) QuotableProduct.fromJson(p),
    ];
  }

  @override
  Stream<List<MyRfq>> watchMyRfqs() => _live('rfqs', () {
    if (_asSupplier || _ctx.account == null) return const <MyRfq>[];
    final refs = _data.myRfqQuotes;
    return [
      for (final r in _rfqs)
        if (r.mine)
          MyRfq(
            rfq: r,
            quotes: [
              for (final q in refs)
                if (q['rfq_id'] == r.id) RfqQuoteRef.fromJson(q),
              for (final q in _quotes.values)
                if (q['rfq_id'] == r.id)
                  RfqQuoteRef.fromJson({
                    ...q,
                    'supplier_name': FixtureData
                        .suppliers[_convs.firstWhere((c) => c['id'] == q['conversation_id'])['supplier_id']]?['name'],
                  }),
            ],
          ),
    ]..sort((a, b) => b.rfq.createdAt.compareTo(a.rfq.createdAt));
  }, alsoOn: 'conversations');

  @override
  Future<RfqItem?> rfqById(String id) async {
    await _wait();
    final r = _rfqs.where((x) => x.id == id).firstOrNull;
    return r == null ? null : _rfqView(r);
  }

  @override
  Future<List<RfqItem>> openRfqsForConversation(String conversationId) async {
    await _wait();
    final conv = _convs.where((c) => c['id'] == conversationId).firstOrNull;
    if (conv == null) return const [];
    final buyer = conv['buyer_id'] ?? FixtureData.buyerCompanyId;
    return [
      for (final r in _rfqs)
        if (r.status == RfqStatus.open && _rfqBuyer(r) == buyer) _rfqView(r),
    ];
  }

  static const _supplierSteps = {
    OrderStatus.confirmed: OrderStatus.proformaSent,
    OrderStatus.paymentConfirmed: OrderStatus.inProduction,
    OrderStatus.inProduction: OrderStatus.readyToShip,
    OrderStatus.readyToShip: OrderStatus.shipped,
    OrderStatus.shipped: OrderStatus.inCustoms,
  };

  @override
  Future<void> advanceOrder(
    String orderId,
    OrderStatus status, {
    String note = '',
    String? attachmentPath,
    String? vessel,
    String? blNumber,
  }) async {
    await _wait();
    _fail();
    final o = _orders[orderId];
    if (o == null || !_visibleOrder(o)) throw const RepoException('not_participant');
    final current = OrderStatus.parse(o['status'] as String);
    final ok = switch (status) {
      OrderStatus.cancelled => current.step >= 0 && current.step < OrderStatus.shipped.step,
      _ when _asSupplier => _supplierSteps[current] == status,
      OrderStatus.delivered => current == OrderStatus.shipped || current == OrderStatus.inCustoms,
      _ => false,
    };
    if (!ok) throw RepoException('invalid_transition', '${current.wire}->${status.wire}');
    if (attachmentPath != null && !attachmentPath.startsWith('$orderId/')) {
      throw const RepoException('invalid_attachment');
    }
    if ((vessel ?? '').trim().isNotEmpty) o['vessel'] = vessel!.trim();
    if ((blNumber ?? '').trim().isNotEmpty) o['bl_number'] = blNumber!.trim();
    _event(o, status, note);
    if (attachmentPath != null) (o['order_events'] as List<dynamic>).last['attachment_path'] = attachmentPath;
  }

  @override
  Future<String> reportPaymentWithProof({
    required String orderId,
    required PaymentMethod method,
    required double amountUsd,
    required String reference,
    String? proofPath,
  }) async {
    await _wait();
    _fail();
    final o = _orders[orderId];
    if (o == null || !_visibleOrder(o)) throw const RepoException('not_participant');
    if (_asSupplier) throw const RepoException('not_buyer');
    final s = OrderStatus.parse(o['status'] as String);
    if (s.step < OrderStatus.proformaSent.step || s.step > OrderStatus.readyToShip.step) {
      throw RepoException('order_not_payable', s.wire);
    }
    if (amountUsd <= 0) throw const RepoException('invalid_amount');
    // Arka uç (20261206000004): tutar ≤ (toplam − onaylı ödemeler) × 1,10.
    final balance = math.max(0.0, (o['total_usd'] as num).toDouble() - ((o['paid_usd'] as num?) ?? 0).toDouble());
    if ((amountUsd * 100).round() > (balance * 1.10 * 100).round()) {
      throw const RepoException('invalid_input', 'amount_usd');
    }
    final id = 'pay-${_seq++}';
    (o['payments'] as List<dynamic>).add({
      'id': id,
      'method': method.wire,
      'amount_usd': (amountUsd * 100).round() / 100,
      'reference': reference,
      'proof_path': proofPath,
      'reported_at': _clock().toIso8601String(),
    });
    if (s == OrderStatus.proformaSent) {
      _event(o, OrderStatus.paymentReported, reference);
      if (proofPath != null) (o['order_events'] as List<dynamic>).last['attachment_path'] = proofPath;
    } else {
      _touch('orders');
    }
    return id;
  }

  @override
  Future<void> confirmPayment(String paymentId) async {
    await _wait();
    _fail();
    if (!_asSupplier) throw const RepoException('not_supplier');
    for (final o in _orders.values) {
      final pays = (o['payments'] as List<dynamic>).cast<Json>();
      final p = pays.where((x) => x['id'] == paymentId).firstOrNull;
      if (p == null) continue;
      if (p['confirmed_at'] != null) throw const RepoException('payment_already_confirmed');
      if (o['status'] == 'cancelled') throw const RepoException('order_not_payable');
      p['confirmed_at'] = _clock().toIso8601String();
      o['paid_usd'] = pays
          .where((x) => x['confirmed_at'] != null)
          .fold<double>(0, (s, x) => s + (x['amount_usd'] as num).toDouble());
      if (o['status'] == 'payment_reported') {
        _event(o, OrderStatus.paymentConfirmed, '');
      } else {
        _touch('orders');
      }
      return;
    }
    throw const RepoException('not_participant');
  }

  @override
  Future<void> submitReview(String orderId, {required int rating, String comment = ''}) async {
    await _wait();
    _fail();
    final o = _orders[orderId];
    if (o == null || !_visibleOrder(o)) throw const RepoException('not_participant');
    if (_asSupplier) throw const RepoException('not_buyer');
    if (o['status'] != 'delivered') throw const RepoException('order_not_delivered');
    if (rating < 1 || rating > 5) throw const RepoException('invalid_rating');
    if (o['reviews'] != null) throw const RepoException('already_reviewed');
    o['reviews'] = {'rating': rating, 'comment': comment, 'created_at': _clock().toIso8601String()};
    _touch('orders');
  }

  @override
  Future<String> uploadOrderDoc(String orderId, UploadFile file, {void Function(double progress)? onProgress}) async {
    onProgress?.call(0);
    await _wait();
    final fail = debugFailNextUpload;
    if (fail != null) {
      debugFailNextUpload = null;
      throw RepoException(fail);
    }
    _fail();
    if (file.size > 25 * 1024 * 1024) throw const RepoException('file_too_large');
    onProgress?.call(0.5);
    await _wait();
    onProgress?.call(1);
    return '$orderId/${_seq++}-${file.name}';
  }

  @override
  Future<Uri> orderDocUrl(String path) async => Uri(scheme: 'https', host: 'example.invalid', path: '/docs/$path');

  // ───────────────────────── Hesap ─────────────────────────

  static MyContext _buyerContext() {
    const a = FixtureData.buyerAccount;
    return MyContext(
      email: a['email'] as String,
      unreadMessages: 3,
      account: Account(
        profileId: a['profile_id'] as String,
        role: AccountRole.parse(a['role'] as String),
        fullName: a['full_name'] as String,
        email: a['email'] as String,
        phone: a['phone'] as String,
        locale: a['locale'] as String,
        companyId: a['company_id'] as String,
        companyName: a['company_name'] as String,
        companyVerification: Verification.parse(a['verification'] as String),
        region: a['region'] as String,
        city: a['city'] as String,
        mainPort: a['main_port'] as String,
      ),
    );
  }

  static MyContext _supplierContext() => const MyContext(
    email: 'proveedor@trato.test',
    account: Account(
      profileId: 'u-karadeniz',
      role: AccountRole.supplier,
      fullName: 'Emre Yıldız',
      email: 'proveedor@trato.test',
      locale: 'tr',
      companyId: 'co-karadeniz',
      companyName: 'Karadeniz Metal',
      companyVerification: Verification.verified,
      region: 'Kayseri',
      city: 'Melikgazi',
      mainPort: 'TRMER',
    ),
  );

  void _setCtx(MyContext c) {
    _ctx = c;
    _ctxCtl.add(c);
  }

  @override
  MyContext get context => _ctx;

  @override
  Stream<MyContext> watchContext() async* {
    yield _ctx;
    yield* _ctxCtl.stream;
  }

  @override
  Future<MyContext> refreshContext() async => _ctx;

  @override
  Future<void> signIn({required String email, required String password}) async {
    await _wait();
    if (password.length < 6) throw const RepoException('invalid_credentials');
    _password = password;
    _setCtx(email.startsWith('proveedor') ? _supplierContext() : _buyerContext());
    await outbox.bindTo(_outboxOwner);
    _seedAccountState();
    _touch('*');
  }

  @override
  Future<void> signUp({required String email, required String password}) async {
    await _wait();
    if (password.length < 6) throw const RepoException('weak_password');
    _setCtx(MyContext(email: email));
  }

  @override
  Future<void> signOut() async {
    final owner = _outboxOwner;
    _setCtx(MyContext.anonymous);
    // Çıkış: kullanıcının bekleyen/başarısız mesajları bellekten ve diskten silinir.
    if (owner != null) await outbox.discard(owner);
    await outbox.bindTo(null);
    _seedAccountState();
    _touch('*');
  }

  @override
  Future<String> completeOnboarding({
    required AccountRole role,
    required String fullName,
    required String companyName,
    String? region,
    String? city,
    String? phone,
    required String locale,
  }) async {
    await _wait();
    if (companyName.trim().length < 2) throw const RepoException('invalid_company_name');
    final id = 'co-${_seq++}';
    _setCtx(
      MyContext(
        email: _ctx.email,
        account: Account(
          profileId: 'u-${_seq++}',
          role: role,
          fullName: fullName,
          locale: locale,
          email: _ctx.email,
          phone: phone,
          companyId: id,
          companyName: companyName,
          companyVerification: Verification.none,
          region: region,
          city: city,
          mainPort: role == AccountRole.supplier ? 'TRMER' : 'VELAG',
        ),
      ),
    );
    return id;
  }

  // ───────────────────────── Bildirim, hesap ayarı, favori ─────────────────────────

  List<Json> _notifs = [];
  List<String> _favs = [];
  int _notifSeq = 0;

  void _seedAccountState() {
    final role = _ctx.role;
    _notifs = role == null ? [] : fixtureNotifications(_clock(), supplier: role == AccountRole.supplier);
    _favs = role == AccountRole.buyer ? ['p-termo-1l', 'p-termo-500'] : [];
  }

  /// Yalnız test/demo: sunucudan yeni bildirim düşmüş gibi ekler (Realtime
  /// `notifications` INSERT taklidi).
  void pushNotification(String kind, Json payload) {
    _notifs.insert(0, {
      'id': 'n-live-${++_notifSeq}',
      'kind': kind,
      'payload': payload,
      'read_at': null,
      'created_at': _clock().toUtc().toIso8601String(),
    });
    _touch('notifications');
  }

  @override
  Stream<List<AppNotification>> watchNotifications() =>
      _live('notifications', () => [for (final r in _notifs) AppNotification.fromJson(r)]);

  @override
  Future<void> markNotificationRead(String id) async {
    await _wait();
    if (!_online) throw const RepoException('offline');
    final i = _notifs.indexWhere((n) => n['id'] == id);
    if (i < 0) throw const RepoException('not_found');
    _notifs[i] = {..._notifs[i], 'read_at': _notifs[i]['read_at'] ?? _clock().toUtc().toIso8601String()};
    _touch('notifications');
  }

  @override
  Future<void> markAllNotificationsRead() async {
    await _wait();
    if (!_online) throw const RepoException('offline');
    final now = _clock().toUtc().toIso8601String();
    _notifs = [
      for (final n in _notifs) {...n, 'read_at': n['read_at'] ?? now},
    ];
    _touch('notifications');
  }

  @override
  Future<void> reloadNotifications() async {
    await _wait();
    _touch('notifications');
  }

  void _patchAccount(Account Function(Account a) change, {bool? dataSaver}) {
    final a = _ctx.account;
    if (a == null) throw const RepoException('not_authenticated');
    _setCtx(
      MyContext(
        email: _ctx.email,
        account: change(a),
        unreadMessages: _ctx.unreadMessages,
        unreadNotifications: _ctx.unreadNotifications,
        dataSaver: dataSaver ?? _ctx.dataSaver,
      ),
    );
  }

  @override
  Future<void> updateProfile({required String fullName, String? phone, String? whatsapp}) async {
    await _wait();
    if (!_online) throw const RepoException('offline');
    _patchAccount(
      (a) => Account(
        profileId: a.profileId,
        role: a.role,
        fullName: fullName.trim(),
        locale: a.locale,
        email: a.email,
        phone: phone,
        whatsapp: whatsapp,
        companyId: a.companyId,
        companyName: a.companyName,
        companyVerification: a.companyVerification,
        region: a.region,
        city: a.city,
        mainPort: a.mainPort,
      ),
    );
  }

  @override
  Future<void> saveLocale(String code) async {
    await _wait();
    if (!_online) throw const RepoException('offline');
    _patchAccount(
      (a) => Account(
        profileId: a.profileId,
        role: a.role,
        fullName: a.fullName,
        locale: code,
        email: a.email,
        phone: a.phone,
        whatsapp: a.whatsapp,
        companyId: a.companyId,
        companyName: a.companyName,
        companyVerification: a.companyVerification,
        region: a.region,
        city: a.city,
        mainPort: a.mainPort,
      ),
    );
  }

  @override
  Future<void> saveDataSaver(bool value) async {
    await _wait();
    if (!_online) throw const RepoException('offline');
    _patchAccount((a) => a, dataSaver: value);
  }

  @override
  Future<void> changePassword(String newPassword) async {
    await _wait();
    if (_ctx.email == null) throw const RepoException('not_authenticated');
    if (newPassword.length < 6) throw const RepoException('weak_password');
    if (newPassword == _password) throw const RepoException('same_password');
    _password = newPassword;
  }

  /// Son girişteki/değiştirilen şifre (`same_password` taklidi için).
  String? _password;

  @override
  Future<void> onResume() async {
    _touch('*');
  }

  @override
  Stream<Set<String>> watchFavoriteIds() => _live('favorites', () => {..._favs});

  @override
  Future<void> setFavorite(String productId, bool on) async {
    await _wait();
    if (_ctx.email == null) throw const RepoException('not_authenticated');
    if (!_online) throw const RepoException('offline');
    _favs.remove(productId);
    if (on) _favs.insert(0, productId);
    _touch('favorites');
  }

  @override
  Future<List<ProductListItem>> favoriteProducts({required String destPort}) =>
      productCards(List.of(_favs), destPort: destPort);

  @override
  Future<void> dispose() async {
    await _ctxCtl.close();
    await _outboxSub.cancel();
    await _changes.close();
    await _onlineCtl.close();
    await outbox.dispose();
  }
}
