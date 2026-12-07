import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random, min;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models.dart';
import '../../domain/notifications.dart';
import '../json_cache.dart';
import '../outbox.dart';
import '../repositories.dart';
// Tedarikçi kataloğu / şirket profili / vitrin (ayrı dosya, aynı kitaplık: _call, _live, _touch).
import '../../domain/catalog_admin.dart';

part 'supabase_catalog_admin.dart';

/// Bütün depo arayüzlerinin Supabase uygulaması.
///
/// * Yazma işlemleri yalnız RPC (BRIEF §2.2); okuma tablo/görünüm/RPC.
/// * Canlı veri: oturum başına TEK Realtime kanalı (messages, conversations,
///   orders, order_events, payments, quotes, notifications); gelen olay iç veri yoluna
///   ([_touch]) konu olarak düşer, ilgili akışlar yeniden okur.
/// * Yavaş bağlantı: liste ve referans verisi önce [JsonCache]'ten, sonra ağdan;
///   ağ hatasında son başarılı yanıt kalır, bağlantı durumu `offline` olur.
/// * Mesajlar önce [Outbox]'a (diske) yazılır; aynı `client_id` ile gönderilir.
class SupabaseBackend implements Backend {
  SupabaseBackend({
    required this.client,
    required this.cache,
    required OutboxStore outboxStore,
    required this.webBaseUrl,
    this.timeout = const Duration(seconds: 15),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    outbox = Outbox(
      store: outboxStore,
      sender: _deliver,
      isRetryable: _retryable,
      // Eşlenmemiş hata (`unknown`) sınırlı denenir (Outbox.maxAttempts); bağlantı hataları sınırsız.
      isConnectivity: (e) => e is RepoException && const {'offline', 'timeout', 'rate_limited'}.contains(e.code),
      currentOwner: () => _uid,
    );
    _outboxSub = outbox.changes.listen((_) => _touch('outbox'));
    _sessionUser = _uid;
    unawaited(outbox.bindTo(_sessionUser));
    // Eski sürümlerin `u.` kapsamı dışındaki kullanıcıya özel önbellekleri (D4);
    // `containers.` ortak konteyner panosunundu (özellik 7 Ara 2026'da kalktı).
    unawaited(cache.clearScope('containers.'));
    unawaited(cache.clearScope('rfqs.'));
    _authSub = client.auth.onAuthStateChange.listen((s) {
      _onAuthChange(s.event);
      if (s.event == AuthChangeEvent.signedIn ||
          s.event == AuthChangeEvent.signedOut ||
          s.event == AuthChangeEvent.userUpdated ||
          s.event == AuthChangeEvent.initialSession) {
        unawaited(refreshContext().catchError((_) => _ctx));
      }
    });
    _subscribeRealtime();
  }

  final SupabaseClient client;
  final JsonCache cache;

  /// Çeviri ucu (`POST {webBaseUrl}/api/translate`).
  final String webBaseUrl;
  final Duration timeout;
  final DateTime Function() _clock;

  @override
  late final Outbox outbox;
  late final StreamSubscription<void> _outboxSub;
  late final StreamSubscription<AuthState> _authSub;

  MyContext _ctx = MyContext.anonymous;
  final _ctxCtl = StreamController<MyContext>.broadcast();
  final _changes = StreamController<String>.broadcast();
  final _onlineCtl = StreamController<bool>.broadcast();
  bool _online = true;
  Timer? _probe;
  Timer? _outboxRetry;
  RealtimeChannel? _channel;
  String? _channelUser;

  @override
  bool get isDemo => false;

  String? get _uid => client.auth.currentUser?.id;

  /// Kuyruğun ve önbellek kapsamının bağlı olduğu son oturum kullanıcısı.
  String? _sessionUser;

  /// Oturum değişince kuyruk yeni kullanıcıya bağlanır; çıkışta (kullanıcı
  /// isteğiyle ya da jeton geçersiz kalınca) önceki kullanıcının yerel verisi silinir.
  void _onAuthChange(AuthChangeEvent event) {
    final uid = _uid;
    final prev = _sessionUser;
    _sessionUser = uid;
    if (prev != null && prev != uid && event == AuthChangeEvent.signedOut) unawaited(_forgetUser(prev));
    unawaited(outbox.bindTo(uid));
  }

  /// Kullanıcıya bağlı yerel veri: giden kuyruk + `u.<uid>.` önbellekleri.
  Future<void> _forgetUser(String uid) async {
    await outbox.discard(uid);
    await cache.clearScope('u.$uid.');
  }

  bool get _asBuyer => _ctx.role != AccountRole.supplier;

  // ───────────────────────── Altyapı ─────────────────────────

  void _touch(String topic) {
    if (!_changes.isClosed) _changes.add(topic);
  }

  void _setOnline(bool value) {
    if (_online == value) return;
    _online = value;
    _onlineCtl.add(value);
    if (value) {
      _probe?.cancel();
      _probe = null;
      _touch('*');
      unawaited(_flushOutbox());
    } else {
      _probe ??= Timer.periodic(const Duration(seconds: 12), (_) => _ping());
    }
  }

  /// Testler için depo düzeyinde ağ kesintisi taklidi (istek hiç gönderilmez).
  @visibleForTesting
  bool debugNetworkDown = false;

  @visibleForTesting
  Future<void> debugSetNetwork({required bool up}) async {
    debugNetworkDown = !up;
    _setOnline(up);
  }

  /// Hafif erişim yoklaması. [offlineOnFail]: Realtime kanalı koptuğunda
  /// yoklama da başarısızsa şerit açılsın (kanal durumu + istek birlikte karar verir).
  Future<void> _ping({bool offlineOnFail = false}) async {
    if (debugNetworkDown) return;
    try {
      await client.from('ports').select('code').limit(1).timeout(const Duration(seconds: 6));
      _setOnline(true);
    } catch (_) {
      if (offlineOnFail) _setOnline(false);
    }
  }

  /// Her ağ çağrısı buradan: zaman aşımı, hata kodu eşlemesi, bağlantı durumu.
  Future<T> _call<T>(Future<T> Function() run) async {
    if (debugNetworkDown) {
      _setOnline(false);
      throw const RepoException('offline');
    }
    try {
      final out = await run().timeout(timeout);
      _setOnline(true);
      return out;
    } on TimeoutException {
      _setOnline(false);
      throw const RepoException('timeout');
    } on PostgrestException catch (e) {
      _setOnline(true);
      throw RepoException(_pgCode(e), e.details?.toString(), e.hint);
    } on AuthException catch (e) {
      throw RepoException(_authCode(e), e.message);
    } on RepoException {
      rethrow;
    } catch (e) {
      if (_isNetwork(e)) {
        _setOnline(false);
        throw RepoException('offline', e.toString());
      }
      throw RepoException('unknown', e.toString());
    }
  }

  static bool _isNetwork(Object e) {
    if (e is SocketException || e is HttpException || e is HandshakeException) return true;
    final s = e.toString();
    return s.contains('ClientException') || s.contains('SocketException') || s.contains('Connection');
  }

  /// Arka uç `error.message`'ı makine kodudur (snake_case); değilse genel kod.
  static String _pgCode(PostgrestException e) {
    final m = e.message.trim();
    if (RegExp(r'^[a-z_]+$').hasMatch(m)) return m;
    if (e.code == '42501') return 'forbidden';
    if (e.code == 'P0002' || e.code == 'PGRST116') return 'not_found';
    if (e.code == '22P02' || e.code == '23514' || e.code == '22023') return 'invalid_input';
    return 'unknown';
  }

  static String _authCode(AuthException e) {
    final c = (e.code ?? '').toLowerCase();
    final m = e.message.toLowerCase();
    if (c == 'invalid_credentials' || m.contains('invalid login')) return 'invalid_credentials';
    if (c == 'user_already_exists' || c == 'email_exists' || m.contains('already registered')) return 'email_taken';
    // "New password should be different…" de "password should" içerir: önce ayrı kodu yakala.
    if (c == 'same_password' || m.contains('different from the old password')) return 'same_password';
    if (c == 'reauthentication_needed' || m.contains('reauthentication')) return 'reauthentication_needed';
    if (c == 'weak_password' || m.contains('password should')) return 'weak_password';
    if (c == 'email_address_invalid' || c == 'validation_failed' || m.contains('invalid format')) {
      return 'invalid_email';
    }
    if (m.contains('socket') || m.contains('connection') || e.statusCode == null) return 'offline';
    return 'unknown';
  }

  bool _retryable(Object e) =>
      e is RepoException && const {'offline', 'timeout', 'rate_limited', 'unknown'}.contains(e.code);

  /// Oturuma bağlı anahtarlar (`u.<uid>.…`, oturumsuz `pub.…`) yalnız akışı kuran
  /// oturum sürerken yazılır.
  bool _cacheOwnerOk(String key, String? owner) => !(key.startsWith('u.') || key.startsWith('pub.')) || _uid == owner;

  /// Önce önbellek, sonra ağ; [topics] gelince yeniden okur. [local] konuları
  /// ağa gitmeden son yanıtı yeniden çözer (ör. çıkış kutusu değişimi).
  Stream<T> _live<T>({
    required bool Function(String topic) on,
    required Future<Object?> Function() fetch,
    required T Function(Object? json) decode,
    String? cacheKey,
    bool Function(String topic)? local,
  }) {
    StreamSubscription<String>? sub;
    Timer? debounce;
    Object? last;
    var hasValue = false;
    late final StreamController<T> ctl;
    // Anahtar kuruluştaki oturuma aittir; oturum değiştiyse (A çıktı, B girdi)
    // yeni yanıt A'nın anahtarına yazılmaz (O1). Sağlayıcı yeni oturumla yeniden kurulur.
    final owner = _uid;

    void emit(Object? json) {
      try {
        ctl.add(decode(json));
        hasValue = true;
      } catch (e, st) {
        ctl.addError(e, st);
      }
    }

    Future<void> refresh() async {
      try {
        final json = await _call(fetch);
        last = json;
        if (cacheKey != null && _cacheOwnerOk(cacheKey, owner)) unawaited(cache.write(cacheKey, json, _clock()));
        if (!ctl.isClosed) emit(json);
      } catch (e, st) {
        if (!hasValue && !ctl.isClosed) ctl.addError(e, st);
      }
    }

    ctl = StreamController<T>(
      onListen: () {
        sub = _changes.stream.listen((t) {
          if (local != null && local(t)) {
            if (last != null || hasValue) emit(last);
            return;
          }
          if (t == '*' || on(t)) {
            debounce?.cancel();
            debounce = Timer(const Duration(milliseconds: 250), refresh);
          }
        });
        final cached = cacheKey == null ? null : cache.read(cacheKey);
        if (cached != null) {
          last = cached.value;
          emit(cached.value);
        }
        unawaited(refresh());
      },
      onCancel: () {
        debounce?.cancel();
        return sub?.cancel();
      },
    );
    return ctl.stream;
  }

  /// Önbellek + ağ, `Fresh` sarmalıyla ("son güncelleme").
  Stream<Fresh<T>> _fresh<T>({
    // null → önbelleğe yazılmaz/okunmaz (ör. serbest metin aramaları).
    required String? cacheKey,
    required Future<Object?> Function() fetch,
    required T Function(Object? json) decode,
    bool Function(String topic)? on,
  }) {
    StreamSubscription<String>? sub;
    var hasValue = false;
    late final StreamController<Fresh<T>> ctl;
    final owner = _uid;

    Future<void> refresh() async {
      try {
        final json = await _call(fetch);
        final now = _clock();
        if (cacheKey != null && _cacheOwnerOk(cacheKey, owner)) unawaited(cache.write(cacheKey, json, now));
        if (!ctl.isClosed) {
          ctl.add(Fresh(decode(json), fetchedAt: now));
          hasValue = true;
        }
      } catch (e, st) {
        if (!hasValue && !ctl.isClosed) ctl.addError(e, st);
      }
    }

    ctl = StreamController<Fresh<T>>(
      onListen: () {
        sub = _changes.stream.listen((t) {
          if (t == '*' || (on != null && on(t))) unawaited(refresh());
        });
        final c = cacheKey == null ? null : cache.read(cacheKey);
        if (c != null) {
          try {
            ctl.add(Fresh(decode(c.value), fetchedAt: c.savedAt, fromCache: true));
            hasValue = true;
          } catch (_) {}
        }
        unawaited(refresh());
      },
      onCancel: () => sub?.cancel(),
    );
    return ctl.stream;
  }

  // ───────────────────────── Realtime ─────────────────────────

  void _subscribeRealtime() {
    final uid = _uid;
    if (_channel != null && _channelUser == uid) return;
    final old = _channel;
    if (old != null) unawaited(client.removeChannel(old));
    _channelUser = uid;
    // Oturumsuzken kanal tablo dinlemez; yalnız bağlantı durumunu bildirir.
    var ch = client.channel('live-${uid ?? 'anon'}-${_clock().millisecondsSinceEpoch}');
    if (uid != null) {
      ch = ch
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'messages',
            callback: (p) {
              final conv = (p.newRecord['conversation_id'] ?? p.oldRecord['conversation_id']) as String?;
              if (conv != null) {
                _touch('messages:$conv');
                _touch('quotes:$conv');
              }
              _touch('conversations');
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'conversations',
            callback: (_) {
              _touch('conversations');
              _touch('context');
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'orders',
            callback: (_) => _touch('orders'),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'order_events',
            callback: (_) => _touch('orders'),
          )
          // Yayına 20261206000004'te eklendi: ödeme bildirimi/onayı karşı tarafta
          // yenilemeden görünsün; teklif durumu (kabul/ret/geri çekme) sohbette.
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'payments',
            callback: (_) => _touch('orders'),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'quotes',
            callback: (p) {
              final conv = (p.newRecord['conversation_id'] ?? p.oldRecord['conversation_id']) as String?;
              final id = (p.newRecord['id'] ?? p.oldRecord['id']) as String?;
              if (conv != null) _touch('quotes:$conv');
              if (id != null) _touch('quote:$id');
              _touch('orders');
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'notifications',
            callback: (_) => _touch('notifications'),
          );
    }
    _channel = ch.subscribe((status, error) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        _setOnline(true);
      } else if (status == RealtimeSubscribeStatus.channelError ||
          status == RealtimeSubscribeStatus.timedOut ||
          status == RealtimeSubscribeStatus.closed) {
        // Kanal hatası tek başına "çevrimdışı" demek değil: yoklama da
        // başarısızsa çevrimdışıdır; başarılıysa çevrimiçi kalır.
        unawaited(_ping(offlineOnFail: true));
      }
    });
  }

  // ───────────────────────── Bağlantı ─────────────────────────

  @override
  bool get isOnline => _online;

  @override
  Stream<bool> watchOnline() async* {
    yield _online;
    yield* _onlineCtl.stream;
  }

  // ───────────────────────── Kimlik ─────────────────────────

  @override
  MyContext get context => _ctx;

  /// İlk `my_context` denemesi bitene kadar akış değer vermez; böylece
  /// yönlendirici oturum geri yüklenmeden "oturum yok" kararı vermez.
  final _ready = Completer<void>();

  @override
  Stream<MyContext> watchContext() async* {
    if (!_ready.isCompleted) {
      unawaited(refreshContext().catchError((_) => _ctx));
      await _ready.future;
    }
    yield _ctx;
    yield* _ctxCtl.stream;
  }

  @override
  Future<MyContext> refreshContext() async {
    Object? json;
    final uid = _uid;
    try {
      // Oturum yoksa sunucuya sormaya gerek yok (çevrimdışı çıkışta da bağlam boşalsın).
      json = uid == null
          ? const {'email': null, 'profile': null, 'company': null}
          : await _call(() => client.rpc<dynamic>('my_context'));
      if (uid != null) unawaited(cache.write('u.$uid.context', json, _clock()));
    } catch (e) {
      // Çevrimdışı açılış: son bilinen bağlam (oturum varsa).
      final cached = uid == null ? null : cache.read('u.$uid.context');
      if (cached == null) {
        if (!_ready.isCompleted) _ready.complete();
        rethrow;
      }
      json = cached.value;
    }
    final next = MyContext.fromJson((json! as Map).cast<String, dynamic>());
    final userChanged = next.email != _ctx.email;
    _ctx = next;
    _ctxCtl.add(next);
    if (!_ready.isCompleted) _ready.complete();
    if (userChanged) {
      _subscribeRealtime();
      _touch('*');
      unawaited(_flushOutbox());
    }
    return next;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    await _call(() => client.auth.signInWithPassword(email: email.trim(), password: password));
    await refreshContext();
  }

  @override
  Future<void> signUp({required String email, required String password}) async {
    final res = await _call(() => client.auth.signUp(email: email.trim(), password: password));
    if (res.session == null) {
      // E-posta onayı açıksa oturum gelmez; yerel yapılandırmada kapalı.
      await _call(() => client.auth.signInWithPassword(email: email.trim(), password: password));
    }
    await refreshContext();
  }

  @override
  Future<void> signOut() async {
    final uid = _uid;
    try {
      // gotrue oturumu önce yerelde siler, sonra sunucuda iptal eder; ağ
      // hatası çıkışı engellemez, yerel veri her durumda silinir.
      await client.auth.signOut().timeout(timeout);
    } catch (_) {}
    if (uid != null) await _forgetUser(uid);
    _sessionUser = _uid;
    await outbox.bindTo(_uid);
    await refreshContext().catchError((_) => MyContext.anonymous);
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
    final id = await _call(
      () => client.rpc<dynamic>(
        'complete_onboarding',
        params: {
          'p_role': role.wire,
          'p_full_name': fullName.trim(),
          'p_company_name': companyName.trim(),
          'p_region': region,
          'p_city': city,
          'p_phone': phone,
          'p_locale': locale,
        },
      ),
    );
    await refreshContext();
    return id as String;
  }

  // ───────────────────────── Katalog ─────────────────────────

  @override
  String? catalogImageUrl(String path) => client.storage.from('catalog').getPublicUrl(path);

  @override
  Stream<Fresh<ReferenceData>> watchReference() => _fresh(
    cacheKey: 'reference',
    fetch: () => client.rpc<dynamic>('reference_data'),
    decode: (j) => ReferenceData.fromJson((j as Map).cast<String, dynamic>()),
  );

  Map<String, dynamic> _listParams(ProductQuery q) => {
    'p_dest_port': q.destPort,
    'p_query': q.query.trim().isEmpty ? null : q.query.trim(),
    'p_category': q.categoryId,
    'p_supplier': q.supplierId,
    'p_sort': q.sort.wire,
    'p_limit': q.limit,
    'p_offset': q.offset,
  };

  static List<Json> _rows(Object? j) => [for (final r in j as List<dynamic>) (r as Map).cast<String, dynamic>()];

  @override
  Stream<Fresh<ProductPage>> watchProducts(ProductQuery query) => _fresh(
    // Yalnız aramasız sorgular önbelleğe alınır (disk şişmesin). Arama hiç
    // önbelleklenmez: tek ortak anahtar yeni aramada eski sonuçları gösteriyordu (O3).
    cacheKey: query.query.trim().isEmpty
        ? 'products.${query.destPort}.${query.categoryId ?? '-'}.${query.sort.wire}.${query.supplierId ?? '-'}'
        : null,
    fetch: () => client.rpc<dynamic>('list_products', params: _listParams(query)),
    decode: (j) => ProductPage.fromRows(_rows(j), query.offset),
  );

  @override
  Future<ProductPage> listProducts(ProductQuery query) async {
    final j = await _call(() => client.rpc<dynamic>('list_products', params: _listParams(query)));
    return ProductPage.fromRows(_rows(j), query.offset);
  }

  @override
  Future<List<ProductListItem>> productCards(List<String> ids, {required String destPort}) async {
    if (ids.isEmpty) return const [];
    final j = await _call(
      () => client.rpc<dynamic>(
        'list_products',
        params: {'p_ids': ids, 'p_dest_port': destPort, 'p_limit': ids.length.clamp(1, 100)},
      ),
    );
    return [for (final r in _rows(j)) ProductListItem.fromJson(r)];
  }

  @override
  Future<ProductDetail> product(String slug, {required String destPort}) async {
    final key = 'product.$slug.$destPort';
    try {
      final j = await _call(
        () => client.rpc<dynamic>('product_detail', params: {'p_slug': slug, 'p_dest_port': destPort}),
      );
      if (j == null) throw const RepoException('product_not_found');
      unawaited(cache.write(key, j, _clock()));
      return ProductDetail.fromJson((j as Map).cast<String, dynamic>());
    } on RepoException catch (e) {
      final c = cache.read(key);
      if ((e.code == 'offline' || e.code == 'timeout') && c != null) {
        return ProductDetail.fromJson((c.value! as Map).cast<String, dynamic>());
      }
      rethrow;
    }
  }

  @override
  Future<LandedCost> estimateLandedCost({
    required String productId,
    required double qty,
    required String destPort,
  }) async {
    final j = await _call(
      () => client.rpc<dynamic>(
        'estimate_landed_cost',
        params: {'p_product': productId, 'p_qty': qty, 'p_dest_port': destPort},
      ),
    );
    return LandedCost.fromJson((j as Map).cast<String, dynamic>());
  }

  // ───────────────────────── Talepler ─────────────────────────

  @override
  Stream<Fresh<List<RfqItem>>> watchRfqBoard() => _fresh(
    cacheKey: _uid == null ? 'pub.rfqs' : 'u.$_uid.rfqs',
    on: (t) => t == 'rfqs',
    fetch: () => client.from('rfq_board').select().order('created_at', ascending: false).limit(100),
    decode: (j) => [for (final r in _rows(j)) RfqItem.fromJson(r)],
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
    final company = _ctx.account?.companyId;
    if (company == null || company.isEmpty) throw const RepoException('not_onboarded');
    final row = await _call(
      () => client
          .from('rfqs')
          .insert({
            'buyer_company_id': company,
            'category_id': categoryId,
            'title': title,
            'details': details,
            'lang': _ctx.account?.locale ?? 'es',
            'qty': qty,
            'unit': unit,
            'target_price_usd': targetPriceUsd,
            'dest_port': destPort,
            'needed_by': neededBy?.toIso8601String().substring(0, 10),
          })
          .select('id')
          .single(),
    );
    final id = row['id'] as String;
    final board = await _call(() => client.from('rfq_board').select().eq('id', id).maybeSingle());
    _touch('rfqs');
    if (board == null) throw const RepoException('rfq_not_found');
    return RfqItem.fromJson(board);
  }

  // ───────────────────────── Mesajlaşma ─────────────────────────

  static const _companyCols =
      'id,name,slug,region,city,verification,avg_response_minutes,rating_avg,rating_count,export_since,main_port,certifications,employees_range,founded_year';

  @override
  Stream<List<ConversationSummary>> watchConversations() => _live(
    on: (t) => t == 'conversations',
    cacheKey: 'u.${_uid ?? '-'}.conversations',
    fetch: () => client
        .from('conversations')
        .select(
          '*,buyer:companies!conversations_buyer_company_id_fkey($_companyCols),'
          'supplier:companies!conversations_supplier_company_id_fkey($_companyCols)',
        )
        .order('last_message_at', ascending: false, nullsFirst: false),
    decode: (j) => [for (final r in _rows(j)) ConversationSummary.fromRow(r, asBuyer: _asBuyer)],
  );

  List<Message> _mergeOutbox(String conversationId, List<Json> rows) {
    final me = _uid;
    final out = [for (final r in rows) Message.fromJson(r, myProfileId: me)];
    final sent = {for (final m in out) m.clientId};
    // Kuyruk başka kullanıcıya bağlıysa (geçiş anı) yerel mesaj gösterilmez.
    final mine = me != null && outbox.owner == me;
    Message local(OutgoingMessage o, Delivery d) => Message(
      id: 'local-${o.clientId}',
      conversationId: o.conversationId,
      senderId: me,
      kind: o.kind,
      body: o.body,
      lang: o.lang,
      clientId: o.clientId,
      createdAt: o.createdAt,
      productId: o.productId,
      delivery: d,
      mine: true,
    );
    for (final o in mine ? outbox.pending : const <OutgoingMessage>[]) {
      if (o.conversationId == conversationId && !sent.contains(o.clientId)) {
        out.add(local(o, _online ? Delivery.sending : Delivery.queued));
      }
    }
    for (final o in mine ? outbox.failed : const <OutgoingMessage>[]) {
      if (o.conversationId == conversationId && !sent.contains(o.clientId)) out.add(local(o, Delivery.failed));
    }
    out.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return out;
  }

  @override
  Stream<List<Message>> watchMessages(String conversationId) => _live(
    on: (t) => t == 'messages:$conversationId',
    local: (t) => t == 'outbox',
    cacheKey: 'u.${_uid ?? '-'}.messages.$conversationId',
    // En YENİ 300 mesaj (azalan; postgrest `order` varsayılanı da azalandır — açık yazıldı).
    // `_mergeOutbox` istemcide eskiden yeniye sıralar. Eski mesajlara sayfalama yok.
    fetch: () => client
        .from('messages')
        .select()
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: false)
        .limit(300),
    decode: (j) => _mergeOutbox(conversationId, j == null ? const [] : _rows(j)),
  );

  /// Kuyruktan sunucuya: `send_message` (aynı `client_id` → aynı satır).
  Future<void> _deliver(OutgoingMessage o) async {
    final row = await _call(
      () => client.rpc<dynamic>(
        'send_message',
        params: {
          'p_conversation': o.conversationId,
          'p_body': o.body,
          'p_lang': o.lang,
          'p_client_id': o.clientId,
          'p_kind': o.kind.wire,
          'p_product': o.productId,
          'p_rfq': o.rfqId,
        },
      ),
    );
    _touch('messages:${o.conversationId}');
    _touch('conversations');
    final id = row is Map ? row['id'] as String? : null;
    if (id != null && o.kind == MessageKind.text) unawaited(requestTranslation(id).catchError((_) {}));
  }

  Future<void> _flushOutbox() async {
    final uid = _uid;
    if (uid == null) return;
    await outbox.bindTo(uid);
    await outbox.flush();
    final err = outbox.lastError;
    if (outbox.pending.isEmpty || err == null) return;
    // Hız sınırı: arka ucun verdiği pencere kadar bekle; ağ/zaman aşımı: bağlantı gelince.
    if (err is RepoException && err.code == 'rate_limited') {
      final secs = int.tryParse(err.hint ?? '') ?? 20;
      _outboxRetry?.cancel();
      _outboxRetry = Timer(Duration(seconds: secs.clamp(3, 120)), () => unawaited(_flushOutbox()));
    } else if (err is RepoException && err.code == 'unknown') {
      _outboxRetry?.cancel();
      _outboxRetry = Timer(const Duration(seconds: 15), () => unawaited(_flushOutbox()));
    }
  }

  @override
  Future<void> send(OutgoingMessage message) async {
    final uid = _uid;
    if (uid == null) throw const RepoException('not_authenticated');
    await outbox.bindTo(uid);
    await outbox.enqueue(message);
    unawaited(_flushOutbox());
  }

  @override
  Future<void> markRead(String conversationId) async {
    await _call(() => client.rpc<dynamic>('mark_conversation_read', params: {'p_conversation': conversationId}));
    _touch('conversations');
    unawaited(refreshContext().catchError((_) => _ctx));
  }

  @override
  Future<String> startConversation(String supplierCompanyId) async {
    final id = await _call(
      () => client.rpc<dynamic>('start_conversation', params: {'p_supplier_company': supplierCompanyId}),
    );
    _touch('conversations');
    return id as String;
  }

  Quote _quoteFrom(Json r) => Quote.fromJson(r);

  @override
  Stream<Quote> watchQuote(String quoteId) => _live(
    on: (t) => t.startsWith('quotes:') || t == 'quote:$quoteId',
    fetch: () => client.from('quotes').select('*,quote_items(*),orders(id)').eq('id', quoteId).single(),
    decode: (j) {
      final r = (j! as Map).cast<String, dynamic>();
      final orders = (r['orders'] as List<dynamic>? ?? const []);
      return _quoteFrom({...r, if (orders.isNotEmpty) 'order_id': (orders.first as Map)['id']});
    },
  );

  @override
  Stream<List<Quote>> watchQuotesFor(String conversationId) => _live(
    on: (t) => t == 'quotes:$conversationId',
    fetch: () => client
        .from('quotes')
        .select('*,quote_items(*),orders(id)')
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: false),
    decode: (j) => [
      for (final r in _rows(j))
        _quoteFrom({
          ...r,
          if ((r['orders'] as List<dynamic>? ?? const []).isNotEmpty)
            'order_id': ((r['orders'] as List<dynamic>).first as Map)['id'],
        }),
    ],
  );

  @override
  Future<String?> respondQuote(String quoteId, {required bool accept}) async {
    final id = await _call(
      () => client.rpc<dynamic>('respond_quote', params: {'p_quote': quoteId, 'p_accept': accept}),
    );
    _touch('quote:$quoteId');
    _touch('orders');
    _touch('conversations');
    return id as String?;
  }

  @override
  Future<void> requestTranslation(String messageId) async {
    final token = client.auth.currentSession?.accessToken;
    if (token == null) throw const RepoException('not_authenticated');
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await http.postUrl(Uri.parse('$webBaseUrl/api/translate'));
      req.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer $token')
        ..contentType = ContentType.json;
      req.write(jsonEncode({'message_id': messageId}));
      final res = await req.close().timeout(const Duration(seconds: 20));
      await res.drain<void>();
      if (res.statusCode >= 200 && res.statusCode < 300) return;
      throw const RepoException('translation_unavailable');
    } on RepoException {
      rethrow;
    } catch (_) {
      // Uç erişilemiyor: arayüz orijinali gösterir (sahte çeviri yok).
      throw const RepoException('translation_unavailable');
    } finally {
      http.close(force: true);
    }
  }

  // ───────────────────────── Siparişler ─────────────────────────

  static const _orderSelect =
      '*,quote:quotes!orders_quote_id_fkey(*,quote_items(*)),order_events(*),payments(*),'
      'supplier:companies!orders_supplier_company_id_fkey($_companyCols),'
      'buyer:companies!orders_buyer_company_id_fkey($_companyCols),'
      'reviews(rating,comment,created_at)';

  @override
  Stream<List<Order>> watchOrders() => _live(
    on: (t) => t == 'orders',
    cacheKey: 'u.${_uid ?? '-'}.orders',
    fetch: () => client.from('orders').select(_orderSelect).order('updated_at', ascending: false),
    decode: (j) => [for (final r in _rows(j)) Order.fromJson(r)],
  );

  @override
  Stream<Order> watchOrder(String orderId) => _live(
    on: (t) => t == 'orders',
    fetch: () => client.from('orders').select(_orderSelect).eq('id', orderId).single(),
    decode: (j) => Order.fromJson((j! as Map).cast<String, dynamic>()),
  );

  @override
  Future<String> reportPayment({
    required String orderId,
    required PaymentMethod method,
    required double amountUsd,
    required String reference,
  }) async {
    final id = await _call(
      () => client.rpc<dynamic>(
        'report_payment',
        params: {
          'p_order': orderId,
          'p_method': method.wire,
          'p_amount_usd': amountUsd,
          'p_reference': reference,
          'p_proof_path': null,
        },
      ),
    );
    _touch('orders');
    return id as String;
  }

  @override
  Future<void> advance(String orderId, OrderStatus status, {String note = ''}) async {
    await _call(
      () => client.rpc<dynamic>('advance_order', params: {'p_order': orderId, 'p_status': status.wire, 'p_note': note}),
    );
    _touch('orders');
  }

  // ───────────────────────── Teklif, talep yanıtı, sipariş eylemleri (app-orders) ─────────────────────────

  @override
  Future<String> startConversationFromRfq(String rfqId, {required String lang}) async {
    final conv =
        await _call(() => client.rpc<dynamic>('start_conversation_from_rfq', params: {'p_rfq': rfqId})) as String;
    // Talep sohbette yoksa iliştir (kind='rfq'); varsa tekrar ekleme (web ile aynı).
    final existing = await _call(
      () => client.from('messages').select('id').eq('conversation_id', conv).eq('rfq_id', rfqId).limit(1),
    );
    if (_rows(existing).isEmpty) {
      await _call(
        () => client.rpc<dynamic>(
          'send_message',
          params: {
            'p_conversation': conv,
            'p_body': '',
            'p_lang': lang,
            'p_client_id': _uuid(),
            'p_kind': 'rfq',
            'p_rfq': rfqId,
          },
        ),
      );
    }
    _touch('conversations');
    _touch('messages:$conv');
    return conv;
  }

  static String _uuid() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  @override
  Future<String> sendQuote(String conversationId, QuoteDraft draft) async {
    final id = await _call(
      () => client.rpc<dynamic>(
        'send_quote',
        params: {'p_conversation': conversationId, 'p_quote': draft.quoteJson(), 'p_items': draft.itemsJson()},
      ),
    );
    _touch('messages:$conversationId');
    _touch('quotes:$conversationId');
    _touch('conversations');
    _touch('rfqs');
    return id as String;
  }

  @override
  Future<void> withdrawQuote(String quoteId) async {
    await _call(() => client.rpc<dynamic>('withdraw_quote', params: {'p_quote': quoteId}));
    _touch('quote:$quoteId');
    _touch('conversations');
    _touch('rfqs');
  }

  @override
  Future<List<QuotableProduct>> quotableProducts() async {
    final company = _ctx.account?.companyId;
    if (company == null || company.isEmpty) return const [];
    final rows = await _call(
      () => client
          .from('products')
          .select(
            'id,slug,title,unit,moq,fob_port,lead_time_days,units_per_carton,carton_cbm,status,'
            'price_tiers(min_qty,unit_price_usd)',
          )
          .eq('company_id', company)
          .neq('status', 'paused')
          .order('updated_at', ascending: false),
    );
    return [for (final r in _rows(rows)) QuotableProduct.fromJson(r)];
  }

  RfqItem _rfqRow(Json r) => RfqItem.fromJson({...r, 'is_mine': r['buyer_company_id'] == _ctx.account?.companyId});

  @override
  Stream<List<MyRfq>> watchMyRfqs() => _live(
    on: (t) => t == 'rfqs' || t == 'conversations' || t.startsWith('quotes:'),
    cacheKey: 'u.${_uid ?? '-'}.myrfqs',
    fetch: () async {
      final company = _ctx.account?.companyId;
      if (company == null || company.isEmpty || _ctx.role != AccountRole.buyer) {
        return {'rfqs': const <Json>[], 'quotes': const <Json>[]};
      }
      final rfqs = _rows(
        await client.from('rfqs').select().eq('buyer_company_id', company).order('created_at', ascending: false),
      );
      final quotes = rfqs.isEmpty
          ? const <Json>[]
          : _rows(
              await client
                  .from('quotes')
                  .select(
                    'id,status,total_usd,total_cbm,incoterm,created_at,conversation_id,rfq_id,'
                    'supplier:companies!quotes_supplier_company_id_fkey(name,verification)',
                  )
                  .inFilter('rfq_id', [for (final r in rfqs) r['id']])
                  .order('created_at', ascending: false),
            );
      return {'rfqs': rfqs, 'quotes': quotes};
    },
    decode: (j) {
      final m = (j! as Map).cast<String, dynamic>();
      final quotes = _rows(m['quotes']);
      return [
        for (final r in _rows(m['rfqs']))
          MyRfq(
            rfq: _rfqRow(r),
            quotes: [
              for (final q in quotes)
                if (q['rfq_id'] == r['id']) RfqQuoteRef.fromJson(q),
            ],
          ),
      ];
    },
  );

  @override
  Future<RfqItem?> rfqById(String id) async {
    final r = await _call(() => client.from('rfqs').select().eq('id', id).maybeSingle());
    return r == null ? null : _rfqRow(r);
  }

  @override
  Future<List<RfqItem>> openRfqsForConversation(String conversationId) async {
    final conv = await _call(
      () => client.from('conversations').select('buyer_company_id').eq('id', conversationId).maybeSingle(),
    );
    if (conv == null) return const [];
    final rows = await _call(
      () => client
          .from('rfqs')
          .select()
          .eq('buyer_company_id', conv['buyer_company_id'] as String)
          .eq('status', 'open')
          .gt('expires_at', DateTime.now().toUtc().toIso8601String())
          .order('created_at', ascending: false),
    );
    return [for (final r in _rows(rows)) _rfqRow(r)];
  }

  @override
  Future<void> advanceOrder(
    String orderId,
    OrderStatus status, {
    String note = '',
    String? attachmentPath,
    String? vessel,
    String? blNumber,
  }) async {
    await _call(
      () => client.rpc<dynamic>(
        'advance_order',
        params: {
          'p_order': orderId,
          'p_status': status.wire,
          'p_note': note,
          'p_attachment_path': attachmentPath,
          'p_vessel': vessel,
          'p_bl_number': blNumber,
        },
      ),
    );
    _touch('orders');
  }

  @override
  Future<String> reportPaymentWithProof({
    required String orderId,
    required PaymentMethod method,
    required double amountUsd,
    required String reference,
    String? proofPath,
  }) async {
    final id = await _call(
      () => client.rpc<dynamic>(
        'report_payment',
        params: {
          'p_order': orderId,
          'p_method': method.wire,
          'p_amount_usd': amountUsd,
          'p_reference': reference,
          'p_proof_path': proofPath,
        },
      ),
    );
    _touch('orders');
    return id as String;
  }

  @override
  Future<void> confirmPayment(String paymentId) async {
    await _call(() => client.rpc<dynamic>('confirm_payment', params: {'p_payment': paymentId}));
    _touch('orders');
  }

  @override
  Future<void> submitReview(String orderId, {required int rating, String comment = ''}) async {
    await _call(
      () =>
          client.rpc<dynamic>('submit_review', params: {'p_order': orderId, 'p_rating': rating, 'p_comment': comment}),
    );
    _touch('orders');
  }

  /// Dosya adını depolama yoluna uygun hale getirir (aksan atılır, güvenli karakterler).
  @visibleForTesting
  static String safeDocName(String name) {
    const from = 'áéíóúüñçğışöÁÉÍÓÚÜÑÇĞİŞÖ';
    const to = 'aeiouuncgisoAEIOUUNCGISO';
    final b = StringBuffer();
    for (final ch in name.split('')) {
      final i = from.indexOf(ch);
      b.write(i >= 0 ? to[i] : ch);
    }
    var s = b.toString().replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '-').replaceAll(RegExp(r'-+'), '-');
    if (s.length > 80) s = s.substring(s.length - 80);
    return s.isEmpty || s == '-' ? 'documento' : s;
  }

  /// Yükleme `HttpClient` ile parça parça yazılır: gerçek ilerleme, bağlantı
  /// koparsa `offline`. Supabase Storage REST: `POST /object/docs/<yol>`.
  @override
  Future<String> uploadOrderDoc(String orderId, UploadFile file, {void Function(double progress)? onProgress}) async {
    if (debugNetworkDown) {
      _setOnline(false);
      throw const RepoException('offline');
    }
    final token = client.auth.currentSession?.accessToken;
    if (token == null) throw const RepoException('not_authenticated');
    final api = client.storage.from('docs');
    final path = '$orderId/${_clock().millisecondsSinceEpoch.toRadixString(36)}-${safeDocName(file.name)}';
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await http.postUrl(Uri.parse('${api.url}/object/docs/$path'));
      api.headers.forEach(req.headers.set);
      req.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer $token')
        ..set(HttpHeaders.contentTypeHeader, file.mime)
        ..set('x-upsert', 'false')
        ..set(HttpHeaders.cacheControlHeader, 'max-age=3600');
      req.contentLength = file.size;
      const chunk = 64 * 1024;
      final total = file.size == 0 ? 1 : file.size;
      onProgress?.call(0);
      for (var i = 0; i < file.size; i += chunk) {
        final end = min(i + chunk, file.size);
        req.add(Uint8List.sublistView(file.bytes, i, end));
        await req.flush().timeout(const Duration(seconds: 30));
        onProgress?.call(end / total);
      }
      final res = await req.close().timeout(const Duration(seconds: 60));
      final body = await utf8.decodeStream(res).timeout(const Duration(seconds: 30));
      _setOnline(true);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        onProgress?.call(1);
        return path;
      }
      throw RepoException(_storageCode(res.statusCode, body), body);
    } on RepoException {
      rethrow;
    } on TimeoutException {
      _setOnline(false);
      throw const RepoException('timeout');
    } catch (e) {
      if (_isNetwork(e)) {
        _setOnline(false);
        throw RepoException('offline', e.toString());
      }
      throw RepoException('upload_failed', e.toString());
    } finally {
      http.close(force: true);
    }
  }

  static String _storageCode(int status, String body) {
    var code = '$status';
    var error = '';
    try {
      final j = jsonDecode(body);
      if (j is Map) {
        code = '${j['statusCode'] ?? status}';
        error = '${j['error'] ?? ''} ${j['message'] ?? ''}'.toLowerCase();
      }
    } catch (_) {}
    if (status == 413 || code == '413' || error.contains('exceeded') || error.contains('too large')) {
      return 'file_too_large';
    }
    if (status == 415 || code == '415' || error.contains('mime')) return 'unsupported_file';
    if (status == 401 || status == 403 || code == '403' || error.contains('row-level security')) return 'forbidden';
    return 'upload_failed';
  }

  @override
  Future<Uri> orderDocUrl(String path) async {
    final url = await _call(() => client.storage.from('docs').createSignedUrl(path, 3600));
    return Uri.parse(url);
  }

  // ───────────────────────── Bildirimler ─────────────────────────

  @override
  Stream<List<AppNotification>> watchNotifications() => _live(
    on: (t) => t == 'notifications',
    cacheKey: 'u.${_uid ?? '-'}.notifications',
    fetch: () async {
      if (_uid == null) return const <Object?>[];
      return client.from('notifications').select().order('created_at', ascending: false).limit(60);
    },
    decode: (j) => [for (final r in _rows(j)) AppNotification.fromJson(r)],
  );

  @override
  Future<void> markNotificationRead(String id) async {
    await _call(
      () => client
          .from('notifications')
          .update({'read_at': _clock().toUtc().toIso8601String()})
          .eq('id', id)
          .isFilter('read_at', null),
    );
    _touch('notifications');
    unawaited(refreshContext().catchError((_) => _ctx));
  }

  @override
  Future<void> markAllNotificationsRead() async {
    final uid = _uid;
    if (uid == null) return;
    await _call(
      () => client
          .from('notifications')
          .update({'read_at': _clock().toUtc().toIso8601String()})
          .eq('user_id', uid)
          .isFilter('read_at', null),
    );
    _touch('notifications');
    unawaited(refreshContext().catchError((_) => _ctx));
  }

  @override
  Future<void> reloadNotifications() async {
    _touch('notifications');
    await refreshContext();
  }

  // ───────────────────────── Hesap ayarları ─────────────────────────

  Future<void> _updateProfile(Map<String, Object?> values) async {
    final uid = _uid;
    if (uid == null) throw const RepoException('not_authenticated');
    await _call(() => client.from('profiles').update(values).eq('id', uid));
    await refreshContext();
  }

  @override
  Future<void> updateProfile({required String fullName, String? phone, String? whatsapp}) =>
      _updateProfile({'full_name': fullName.trim(), 'phone': phone, 'whatsapp': whatsapp});

  @override
  Future<void> saveLocale(String code) => _updateProfile({'locale': code});

  @override
  Future<void> saveDataSaver(bool value) => _updateProfile({'data_saver': value});

  @override
  Future<void> changePassword(String newPassword) async {
    if (_uid == null) throw const RepoException('not_authenticated');
    await _call(() => client.auth.updateUser(UserAttributes(password: newPassword)));
  }

  @override
  Future<void> onResume() async {
    if (_uid != null) {
      final exp = client.auth.currentSession?.expiresAt;
      final msLeft = exp == null ? 0 : exp * 1000 - DateTime.now().millisecondsSinceEpoch;
      if (msLeft < 120000) {
        try {
          await _call(() => client.auth.refreshSession());
        } on RepoException {
          // Ağ yoksa ya da jeton reddedildiyse: auth akışı oturum durumunu bildirir.
        }
      }
      await refreshContext().catchError((_) => _ctx);
    }
    if (!_online) await _ping();
    _touch('*');
    unawaited(_flushOutbox());
  }

  // ───────────────────────── Favoriler ─────────────────────────

  @override
  Stream<Set<String>> watchFavoriteIds() => _live(
    on: (t) => t == 'favorites',
    cacheKey: 'u.${_uid ?? '-'}.favorites',
    fetch: () async {
      if (_uid == null) return const <Object?>[];
      return client.from('favorites').select('product_id').order('created_at', ascending: false);
    },
    decode: (j) => {for (final r in _rows(j)) r['product_id'] as String},
  );

  @override
  Future<void> setFavorite(String productId, bool on) async {
    final uid = _uid;
    if (uid == null) throw const RepoException('not_authenticated');
    await _call(() async {
      if (on) {
        try {
          await client.from('favorites').insert({'profile_id': uid, 'product_id': productId});
        } on PostgrestException catch (e) {
          if (e.code != '23505') rethrow; // zaten kayıtlı
        }
      } else {
        await client.from('favorites').delete().eq('profile_id', uid).eq('product_id', productId);
      }
    });
    _touch('favorites');
  }

  @override
  Future<List<ProductListItem>> favoriteProducts({required String destPort}) async {
    final uid = _uid;
    if (uid == null) return const [];
    final rows = await _call(() => client.from('favorites').select('product_id').order('created_at', ascending: false));
    final ids = [for (final r in _rows(rows)) r['product_id'] as String].take(100).toList();
    final cards = await productCards(ids, destPort: destPort);
    final byId = {for (final c in cards) c.id: c};
    return [
      for (final id in ids)
        if (byId[id] != null) byId[id]!,
    ];
  }

  @override
  Future<void> dispose() async {
    _probe?.cancel();
    _outboxRetry?.cancel();
    await _authSub.cancel();
    await _outboxSub.cancel();
    final ch = _channel;
    if (ch != null) await client.removeChannel(ch);
    await _changes.close();
    await _onlineCtl.close();
    await _ctxCtl.close();
    await outbox.dispose();
  }
}
