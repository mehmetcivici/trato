import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../config/env.dart';
import '../data/fixture/fixture_backend.dart';
import '../data/json_cache.dart';
import '../data/supabase/supabase_backend.dart';
import '../data/outbox.dart';
import '../data/repositories.dart';
import '../domain/models.dart';
import '../domain/notifications.dart';

// ───────────────────────── Altyapı ─────────────────────────

/// `main()` içinde gerçek örnekle geçersiz kılınır.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider override edilmeli'),
);

/// Saat; testler sabitler (göreli tarihler ve "cierra en N días").
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Tek arka uç: `--dart-define` ile Supabase verilmişse Supabase, yoksa sabit
/// veri (demo, testler, galeri). Testler bu sağlayıcıyı geçersiz kılar.
final backendProvider = Provider<Backend>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final Backend backend = Env.hasSupabase
      ? SupabaseBackend(
          client: Supabase.instance.client,
          cache: JsonCache(prefs),
          outboxStore: PrefsOutboxStore(prefs),
          webBaseUrl: Env.webBaseUrl,
        )
      : FixtureBackend(clock: ref.watch(clockProvider), outboxStore: PrefsOutboxStore(prefs));
  ref.onDispose(backend.dispose);
  return backend;
});

// ───────────────────────── Depolar ─────────────────────────
// Ekranlar depoları bu sağlayıcılardan okur; uygulama türünü bilmez.

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) => ref.watch(backendProvider));
final rfqRepositoryProvider = Provider<RfqRepository>((ref) => ref.watch(backendProvider));
final messagingRepositoryProvider = Provider<MessagingRepository>((ref) => ref.watch(backendProvider));
final orderRepositoryProvider = Provider<OrderRepository>((ref) => ref.watch(backendProvider));
final authRepositoryProvider = Provider<AuthRepository>((ref) => ref.watch(backendProvider));
final connectivityProvider = Provider<ConnectivitySource>((ref) => ref.watch(backendProvider));

// ───────────────────────── Ayarlar ─────────────────────────

@immutable
class AppSettings {
  const AppSettings({
    this.localeCode,
    this.themeMode = ThemeMode.system,
    this.destPort = 'VELAG',
    this.dataSaver = false,
  });

  /// null: cihaz dili.
  final String? localeCode;
  final ThemeMode themeMode;
  final String destPort;
  final bool dataSaver;

  AppSettings copyWith({String? Function()? localeCode, ThemeMode? themeMode, String? destPort, bool? dataSaver}) =>
      AppSettings(
        localeCode: localeCode != null ? localeCode() : this.localeCode,
        themeMode: themeMode ?? this.themeMode,
        destPort: destPort ?? this.destPort,
        dataSaver: dataSaver ?? this.dataSaver,
      );
}

class SettingsNotifier extends Notifier<AppSettings> {
  static const _kLocale = 'settings.locale';
  static const _kTheme = 'settings.theme';
  static const _kPort = 'settings.destPort';
  static const _kSaver = 'settings.dataSaver';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  AppSettings build() {
    final p = ref.watch(sharedPreferencesProvider);
    return AppSettings(
      localeCode: p.getString(_kLocale),
      themeMode: ThemeMode.values.asNameMap()[p.getString(_kTheme)] ?? ThemeMode.system,
      destPort: p.getString(_kPort) ?? 'VELAG',
      dataSaver: p.getBool(_kSaver) ?? false,
    );
  }

  Future<void> setLocale(String? code) async {
    state = state.copyWith(localeCode: () => code);
    code == null ? await _prefs.remove(_kLocale) : await _prefs.setString(_kLocale, code);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _prefs.setString(_kTheme, mode.name);
  }

  Future<void> setDestPort(String code) async {
    state = state.copyWith(destPort: code);
    await _prefs.setString(_kPort, code);
  }

  Future<void> setDataSaver(bool value) async {
    state = state.copyWith(dataSaver: value);
    await _prefs.setBool(_kSaver, value);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

// ───────────────────────── Bağlantı ─────────────────────────

final onlineProvider = StreamProvider<bool>((ref) => ref.watch(connectivityProvider).watchOnline());

final outboxCountProvider = StreamProvider<int>((ref) async* {
  final outbox = ref.watch(backendProvider).outbox;
  yield outbox.pending.length;
  await for (final p in outbox.changes) {
    yield p.length;
  }
});

// ───────────────────────── Okuma ─────────────────────────

/// `my_context()`: oturum, profil, şirket, okunmamış sayaçları.
final contextProvider = StreamProvider<MyContext>((ref) => ref.watch(authRepositoryProvider).watchContext());

/// Oturumdaki hesap (kayıt tamamlanmamışsa ya da oturum yoksa null).
final accountProvider = Provider<AsyncValue<Account?>>((ref) => ref.watch(contextProvider).whenData((c) => c.account));

/// `reference_data()` — önce önbellek, sonra ağ.
final referenceProvider = StreamProvider<Fresh<ReferenceData>>(
  (ref) => ref.watch(catalogRepositoryProvider).watchReference(),
);

final portsProvider = Provider<AsyncValue<List<Port>>>(
  (ref) => ref.watch(referenceProvider).whenData((f) => f.value.ports),
);

/// Liman kodu → ad. Yüklenmemişse boş; arayüz kodu gösterir.
final portNamesProvider = Provider<Map<String, String>>((ref) {
  final ports = ref.watch(portsProvider).value ?? const <Port>[];
  return {for (final p in ports) p.code: p.name};
});

/// Kök kategoriler (alt kategoriler `children`).
final categoriesProvider = Provider<AsyncValue<List<Category>>>(
  (ref) => ref.watch(referenceProvider).whenData((f) => f.value.categories),
);

final fxProvider = Provider<AsyncValue<FxRate?>>((ref) => ref.watch(referenceProvider).whenData((f) => f.value.fx));

/// `list_products` ilk sayfası (önbellek → ağ). Sonraki sayfalar ekranda.
final productsProvider = StreamProvider.autoDispose.family<Fresh<ProductPage>, ProductQuery>(
  (ref, q) => ref.watch(catalogRepositoryProvider).watchProducts(q),
);

/// (slug, varış limanı) → `product_detail`.
final productProvider = FutureProvider.autoDispose.family<ProductDetail, (String, String)>((ref, k) {
  _keepBriefly(ref);
  return ref.watch(catalogRepositoryProvider).product(k.$1, destPort: k.$2);
});

/// (ürün id, miktar, varış limanı)
typedef LandedKey = (String productId, double qty, String destPort);

final landedCostProvider = FutureProvider.autoDispose.family<LandedCost, LandedKey>((ref, k) {
  _keepBriefly(ref);
  return ref.watch(catalogRepositoryProvider).estimateLandedCost(productId: k.$1, qty: k.$2, destPort: k.$3);
});

// Kullanıcıya özel akışlar oturuma bağlı (O1): `_profileIdProvider` değişince
// (çıkış/giriş) yeniden kurulur; önbellek anahtarı yeni kullanıcınınki olur.
final rfqBoardProvider = StreamProvider<Fresh<List<RfqItem>>>((ref) {
  ref.watch(_profileIdProvider);
  return ref.watch(rfqRepositoryProvider).watchRfqBoard();
});

final rfqsProvider = Provider<AsyncValue<List<RfqItem>>>((ref) => ref.watch(rfqBoardProvider).whenData((f) => f.value));

final conversationsProvider = StreamProvider<List<ConversationSummary>>((ref) {
  ref.watch(_profileIdProvider);
  return ref.watch(messagingRepositoryProvider).watchConversations();
});

final messagesProvider = StreamProvider.autoDispose.family<List<Message>, String>((ref, id) {
  ref.watch(_profileIdProvider);
  return ref.watch(messagingRepositoryProvider).watchMessages(id);
});

final quoteProvider = StreamProvider.autoDispose.family<Quote, String>((ref, id) {
  ref.watch(_profileIdProvider);
  return ref.watch(messagingRepositoryProvider).watchQuote(id);
});

final conversationQuotesProvider = StreamProvider.autoDispose.family<List<Quote>, String>((ref, id) {
  ref.watch(_profileIdProvider);
  return ref.watch(messagingRepositoryProvider).watchQuotesFor(id);
});

final ordersProvider = StreamProvider<List<Order>>((ref) {
  ref.watch(_profileIdProvider);
  return ref.watch(orderRepositoryProvider).watchOrders();
});

final orderProvider = StreamProvider.autoDispose.family<Order, String>((ref, id) {
  ref.watch(_profileIdProvider);
  return ref.watch(orderRepositoryProvider).watchOrder(id);
});

/// Ürün kartı mesajı için kart verisi (MOQ'daki indirilmiş maliyetle).
final productCardProvider = FutureProvider.autoDispose.family<ProductListItem?, (String, String)>((ref, k) async {
  _keepBriefly(ref);
  final list = await ref.watch(catalogRepositoryProvider).productCards([k.$1], destPort: k.$2);
  return list.firstOrNull;
});

/// Oturum açıksa okunmamış mesaj toplamı (konuşmalar canlı).
final unreadProvider = Provider<int>((ref) {
  final ctx = ref.watch(contextProvider).value;
  if (ctx == null || !ctx.signedIn || ctx.account == null) return 0;
  final convs = ref.watch(conversationsProvider).value;
  return convs == null ? ctx.unreadMessages : convs.fold<int>(0, (s, c) => s + c.unread);
});

// ───────────────────────── Arayüz durumu ─────────────────────────

/// ⌘/Ctrl+K ile odaklanan pazar arama alanı.
final searchFocusProvider = Provider<FocusNode>((ref) {
  final node = FocusNode(debugLabel: 'market-search');
  ref.onDispose(node.dispose);
  return node;
});

// ───────────────────────── Bildirim · hesap · favori ─────────────────────────

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) => ref.watch(backendProvider));
final profileRepositoryProvider = Provider<AccountRepository>((ref) => ref.watch(backendProvider));
final favoritesRepositoryProvider = Provider<FavoritesRepository>((ref) => ref.watch(backendProvider));

/// Oturumdaki profil kimliği (null: oturum yok). Kullanıcıya bağlı akışlar
/// bunu izler: kullanıcı değişince yeniden abone olur, önbellek anahtarı karışmaz.
final _profileIdProvider = Provider<String?>(
  (ref) => ref.watch(contextProvider.select((v) => v.value?.account?.profileId)),
);

final _notificationsStreamProvider = StreamProvider<List<AppNotification>>((ref) {
  if (ref.watch(_profileIdProvider) == null) return Stream.value(const <AppNotification>[]);
  return ref.watch(notificationRepositoryProvider).watchNotifications();
});

/// İyimser "okundu": sunucu yanıtı gelmeden satır okunmuş görünür; hata olursa geri alınır.
class NotificationReadOverlay extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  Future<void> markRead(AppNotification n) async {
    if (n.isRead || state.contains(n.id)) return;
    state = {...state, n.id};
    try {
      await ref.read(notificationRepositoryProvider).markNotificationRead(n.id);
    } catch (_) {
      state = {...state}..remove(n.id);
      rethrow;
    }
  }

  /// [current]: ekrandaki liste (sağlayıcıdan okumak döngüsel bağımlılık olur).
  Future<void> markAll(List<AppNotification> current) async {
    final unread = [
      for (final n in current)
        if (!n.isRead && !state.contains(n.id)) n.id,
    ];
    state = {...state, ...unread};
    try {
      await ref.read(notificationRepositoryProvider).markAllNotificationsRead();
    } catch (_) {
      state = {...state}..removeAll(unread);
      rethrow;
    }
  }
}

final notificationReadOverlayProvider = NotifierProvider<NotificationReadOverlay, Set<String>>(
  NotificationReadOverlay.new,
);

/// Bildirim listesi (en yeni önce), iyimser okundu bilgisiyle birleşik.
final notificationsProvider = Provider<AsyncValue<List<AppNotification>>>((ref) {
  final overlay = ref.watch(notificationReadOverlayProvider);
  final now = ref.watch(clockProvider)();
  return ref
      .watch(_notificationsStreamProvider)
      .whenData(
        (list) => [
          for (final n in list)
            if (!n.isRead && overlay.contains(n.id)) n.markedRead(now) else n,
        ],
      );
});

/// Zildeki rozet: liste yüklüyse ondan (canlı), değilse `my_context` sayacından.
final unreadNotificationsProvider = Provider<int>((ref) {
  final ctx = ref.watch(contextProvider).value;
  if (ctx == null || ctx.account == null) return 0;
  final list = ref.watch(notificationsProvider).value;
  if (list == null || list.length >= 60) return ctx.unreadNotifications;
  return list.where((n) => !n.isRead).length;
});

/// Girişsiz kullanıcının kaydetmek istediği ürün: girişten dönünce tamamlanır.
class PendingFavorite extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? productId) => state = productId;
}

final pendingFavoriteProvider = NotifierProvider<PendingFavorite, String?>(PendingFavorite.new);

/// Kaydedilmiş ürün kimlikleri; [toggle] iyimser günceller, hata olursa geri alır.
///
/// İşlem sürerken sunucudan gelen küme ezilmesin diye bekletilir ve son işlem
/// bitince uygulanır (ilk yükleme işlem sırasında gelirse kaybolmaz). Oturum
/// değişince ([build] yeniden koşar) önceki kullanıcının süren işlemi duruma yazmaz.
class FavoritesNotifier extends Notifier<Set<String>> {
  int _inFlight = 0;
  int _epoch = 0;
  Set<String>? _deferred;
  Object? _loadError;

  /// Kimlik akışının son hatası (null: sağlıklı). Hata olunca durum yeni bir küme
  /// örneğiyle yeniden yayılır; izleyen ekran bunu okuyup hata gösterir (inceleme D11).
  Object? get loadError => _loadError;

  @override
  Set<String> build() {
    _epoch++;
    _inFlight = 0;
    _deferred = null;
    _loadError = null;
    final uid = ref.watch(_profileIdProvider);
    if (uid == null) return const {};
    final sub = ref
        .watch(favoritesRepositoryProvider)
        .watchFavoriteIds()
        .listen(
          (ids) {
            _loadError = null;
            if (_inFlight == 0) {
              state = ids;
            } else {
              _deferred = ids;
            }
            _applyPending();
          },
          onError: (Object e) {
            _loadError = e;
            state = {...state};
          },
        );
    ref.onDispose(sub.cancel);
    return const {};
  }

  void _applyPending() {
    final p = ref.read(pendingFavoriteProvider);
    if (p == null) return;
    ref.read(pendingFavoriteProvider.notifier).set(null);
    if (!state.contains(p)) unawaited(toggle(p).catchError((_) {}));
  }

  Future<void> toggle(String productId) async {
    Set<String> apply(Set<String> s, bool add) => add ? {...s, productId} : ({...s}..remove(productId));
    final on = !state.contains(productId);
    final epoch = _epoch;
    _inFlight++;
    state = apply(state, on);
    var ok = false;
    try {
      await ref.read(favoritesRepositoryProvider).setFavorite(productId, on);
      ok = true;
    } finally {
      if (epoch == _epoch) {
        _inFlight--;
        final server = _deferred;
        if (server != null) {
          // Sunucu kümesi işlemden önce okunmuş olabilir: başarılı değişikliği üstüne uygula.
          _deferred = ok ? apply(server, on) : server;
          if (_inFlight == 0) {
            state = _deferred!;
            _deferred = null;
          } else if (!ok) {
            state = apply(state, !on);
          }
        } else if (!ok) {
          state = apply(state, !on);
        }
      }
    }
  }
}

final favoritesProvider = NotifierProvider<FavoritesNotifier, Set<String>>(FavoritesNotifier.new);

/// Favoriler ekranı: kartlar (`list_products(p_ids)`), en son eklenen önce.
/// Ekran açılınca yeniden okunur; ekrandaki kaldırmalar [favoritesProvider] ile süzülür.
final favoriteProductsProvider = FutureProvider.autoDispose<List<ProductListItem>>((ref) async {
  ref.watch(_profileIdProvider);
  final port = ref.watch(settingsProvider.select((s) => s.destPort));
  return ref.watch(favoritesRepositoryProvider).favoriteProducts(destPort: port);
});

// ───────────────────────── Tedarikçi kataloğu ─────────────────────────

/// Ürünlerim / şirket profili / vitrin deposu (`Backend` arayüzünün dışında
/// ayrı nesne; aynı arka uç örneğinin altyapısını kullanır).
final catalogAdminRepositoryProvider = Provider<CatalogAdminRepository>((ref) {
  final b = ref.watch(backendProvider);
  if (b is SupabaseBackend) return SupabaseCatalogAdmin(b);
  if (b is FixtureBackend) return FixtureCatalogAdmin.of(b);
  throw UnsupportedError('CatalogAdminRepository: ${b.runtimeType}');
});

// ───────────────────────── Teklif, talep yanıtı, sipariş eylemleri (app-orders) ─────────────────────────

/// Teklif formu: tedarikçinin kendi ürünleri ve kademeleri (form açılınca okunur).
final quotableProductsProvider = FutureProvider.autoDispose<List<QuotableProduct>>(
  (ref) => ref.watch(messagingRepositoryProvider).quotableProducts(),
);

/// Alıcının kendi talepleri + gelen teklifler ("Mis solicitudes").
final myRfqsProvider = StreamProvider<List<MyRfq>>((ref) {
  ref.watch(_profileIdProvider);
  return ref.watch(rfqRepositoryProvider).watchMyRfqs();
});

/// Tek talep (sohbetteki `kind='rfq'` kartı, teklif formu).
final rfqByIdProvider = FutureProvider.autoDispose.family<RfqItem?, String>((ref, id) {
  _keepBriefly(ref);
  return ref.watch(rfqRepositoryProvider).rfqById(id);
});

/// Konuşmanın alıcısının açık talepleri (teklif formunda "talebe bağla").
final conversationOpenRfqsProvider = FutureProvider.autoDispose.family<List<RfqItem>, String>(
  (ref, conversationId) => ref.watch(rfqRepositoryProvider).openRfqsForConversation(conversationId),
);

// ───────────────────────── Yeniden dene (inceleme D1) ─────────────────────────

/// "Reintentar": türetilmiş [notificationsProvider]'ı geçersiz kılmak hatadaki
/// kaynak akışı yeniden kurmaz; kaynağı kur.
void retryNotifications(WidgetRef ref) => ref.invalidate(_notificationsStreamProvider);

/// Parametreli (family) sağlayıcılar `autoDispose` (inceleme O2: her arama/sohbet
/// açık akış olarak birikiyordu). Tek seferlik okumalar geri gezinmede yeniden
/// istenmesin diye kısa süre tutulur, sonra bırakılır.
void _keepBriefly(Ref ref, [Duration keep = const Duration(minutes: 2)]) {
  final link = ref.keepAlive();
  final timer = Timer(keep, link.close);
  ref.onDispose(timer.cancel);
}
