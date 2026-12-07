# Flutter uygulaması — kod doğruluk incelemesi (app/lib)

Tarih: 2026-12-06 · Kapsam: `app/lib/**` (l10n/gen hariç 83 dosya) · Yöntem: yalnız okuma + grep; test/derleme çalıştırılmadı.
Satır numaraları inceleme anındaki dosyalara göredir (başka ajanlar aynı anda düzenliyor; birkaç satır kayabilir).

Özet: **Kritik 1 · Yüksek 6 · Orta 10 · Düşük 11** · Doğrulanamadı 4.
Okunan: 59 / 83 (57 tam, 2 kısmi/grep). Okunmayan 24 dosya en altta listelendi.

---

## Ortak UI (ui/)

### [Kritik] K1 — TQtyStepper ondalık ayırıcıyı siliyor; m³ ve miktar 10×/100× büyüyor
`ui/field.dart:412-417`
```dart
void _commit() {
  final digits = _ctl.text.replaceAll(RegExp(r'[^0-9]'), '');
  final v = double.tryParse(digits);
  if (v != null && v > 0) widget.onChanged(v);
  _ctl.text = _fmt(v ?? widget.value);
}
```
Senaryo: Konteyner rezervasyonunda (`containers_screen.dart:268-274`) değer `f.number(v, decimals: 1)` ile "4,0" / "2,5" gösterilir. Kullanıcı alana dokunup başka yere geçer (odak kaybı → `_commit`) → "4,0" → "40" → `_cbm = 40`; "2,5" → 25. Ardından "Reservar" ile yanlış hacim gönderilir (bkz. Y1). Aynı bileşen ürün hesaplayıcısında (`product_screen.dart:499`) ve galeride kullanılıyor; `f.qty` binlik ayırıcıyı da siliyor ama ondalıklı MOQ'larda (ör. 2,5 ton) aynı 10× hata oluşur. Alan `[0-9.,]` kabul ettiği için kullanıcı "1,5" yazarsa 15 olur.
Düzeltme: `product_rules.parseDecimal(_ctl.text, lang)` ile yerel ayara göre ayrıştır; ondalık işaretini asla silme. Ayrıştırılamazsa değeri değiştirme.

**ui/ okundu, sorun yok:** dialog.dart, pane.dart, states.dart (geri dene notu D1'de), net_image.dart; button.dart (yalnız grep: `loading` dokunmayı kapatıyor), signature/quote_card.dart, signature/chat_bubble.dart (40-169), signature/landed_cost_breakdown.dart (kısmi; sıfıra bölme korumalı).

---

## containers

### [Yüksek] Y1 — Rezervasyon kırpılmamış `_cbm` gönderiyor; ekranda gösterilenden farklı hacim
`features/containers/containers_screen.dart:153` ve `:207`
```dart
// 153 (_reserve)
await ref.read(containerRepositoryProvider).reserveSlot(containerId: k.id, cbm: _cbm);
// 207 (build)
final cbm = _cbm.clamp(0.5, k.freeCbm < 0.5 ? 0.5 : k.freeCbm).toDouble();
```
Senaryo: Boş alan 2,5 m³; kullanıcı + ile 4'e çıkar (veya K1 yüzünden 40 olur). Ekran ve maliyet payı 2,5 gösterir, RPC 4/40 alır → sunucu reddeder ya da yanlış rezervasyon; snackbar da `_cbm` gösterir.
Düzeltme: `_reserve` içinde de aynı clamp'lenmiş `cbm` değerini gönder ve göster.

### [Orta] O8 — Liste boş/hatalı/çevrimdışıyken sonsuz yükleniyor
`features/containers/containers_screen.dart:46-47` (aynı kalıp `features/rfqs/rfqs_screen.dart:51-52`)
```dart
if (first == null) return ColoredBox(color: context.c.ground, child: const LoadingBlock());
```
Senaryo: Orta/geniş ekranda açık konteyner yokken ya da akış hata verdiğinde `first` null kalır → iskelet sonsuza kadar döner, hata/boş durumu ve "Tekrar dene" hiç görünmez. RFQ'da "Mis solicitudes" filtresi boşken de aynı.
Düzeltme: `AsyncValue` durumunu ayır: loading → LoadingBlock, error → ErrorState, boş veri → EmptyState.

---

## quotes

### [Yüksek] Y2 — `parseNum` "0.580"i 580 okuyor (es/tr)
`features/quotes/quote_form_model.dart:16`
```dart
} else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(s)) {
```
Senaryo: es/tr kullanıcısı birim fiyatı "0.580" (0,58 USD) yazar → binlik ayırıcı sanılır → 580 USD teklif gider. `product_rules.parseDecimal` bu durumu `parts[0] != '0'` ile zaten dışlıyor; iki ayrıştırıcı birbirinden ayrışmış.
Düzeltme: Formda `parseDecimal` kullan ya da baştaki `0` grubunu binlik kalıbından hariç tut.

### [Yüksek] Y3 — Cmd/Ctrl+Enter çift teklif gönderebiliyor
`features/quotes/quote_form_screen.dart:89-98, 143-144`
```dart
Future<void> _submit() async {
  ...
  setState(() => _busy = true);
...
const SingleActivator(LogicalKeyboardKey.enter, meta: true): () => _model == null ? null : _submit(),
const SingleActivator(LogicalKeyboardKey.enter, control: true): () => _model == null ? null : _submit(),
```
Senaryo: Kısayol iki kez basılırsa ya da düğme yüklenirken kısayol kullanılırsa `_submit` ikinci kez çalışır; `send_quote` RPC'sinde idempotency yok → aynı RFQ'ya iki teklif.
Düzeltme: `_submit` başına `if (_busy) return;`.

### [Düşük] D2 — `ref.invalidate` await sonrası mounted kontrolsüz
`features/quotes/quote_form_screen.dart:101` — Gönderim sürerken sayfa kapanırsa ConsumerState `ref` dispose sonrası kullanılır (hata fırlatır). Düzeltme: `if (!mounted) return;` önce.

**quotes okundu, sorun yok:** rfq_message_card.dart (D9 dışında).

---

## messages

### [Yüksek] Y4 — Sohbet en ESKİ 300 mesajı çekiyor
`data/supabase/supabase_backend.dart:729`
```dart
fetch: () => client.from('messages').select().eq('conversation_id', conversationId).order('created_at').limit(300),
```
Senaryo: 300'den uzun konuşmada yeni gelen mesajlar hiç görünmez; kullanıcının gönderdiği mesaj outbox temizlenince kaybolur (`_mergeOutbox` yalnız bekleyen/başarısızları ekliyor).
Düzeltme: `.order('created_at', ascending: false).limit(300)` ve istemcide ters çevir.

### [Orta] O6 — Ters ListView öğelerinde anahtar yok; durum yanlış mesaja kayıyor
`features/messages/messages_screen.dart:404-411`
```dart
ListView.builder(
  reverse: true,
  ...
  itemBuilder: (_, i) => reversed[i],
```
Senaryo: QuoteCard'da "Aceptar" basılıp istek sürerken yeni mesaj gelir → indeksler kayar, `_busy/_error` başka karta geçer, asıl kartın düğmesi yeniden aktif olur (ikinci tık sunucuda invalid_transition). ChatBubble `_alt` (çeviri/orijinal) durumu da kayar.
Düzeltme: Her öğeye `ValueKey(m.id ?? m.clientId)`.

### [Orta] O10 — Composer metni await öncesi siliyor; hata yakalanmıyor
`features/messages/messages_screen.dart:588-604` (`_Composer._send`)
Senaryo: Oturum düşmüş (not_authenticated) veya sıraya alma hata verirse metin zaten silinmiştir ve istisna işlenmez → yazılan mesaj kaybolur; ardından mounted kontrolsüz `_focus.requestFocus()`.
Düzeltme: Metni başarıdan sonra temizle ya da hata durumunda geri koy; `try/catch` + `if (!mounted) return;`.

### [Düşük] D7 — Sohbet ekranı konuşma listesi hatasında "bulunamadı" gösteriyor
`ChatPage` — `conversationsProvider` hata verince bulunamadı durumuna düşüyor, hata/yeniden dene yerine. Düzeltme: error dalını ayrı işle.

---

## product

### [Yüksek] Y5 — "Contactar" oturumsuz/çevrimdışıda sessizce çöküyor; çift dokunmada iki konuşma mesajı
`features/product/product_screen.dart:111-130`
```dart
Future<void> _contact(BuildContext context, WidgetRef ref, ProductDetail p) async {
  ...
  final id = await repo.startConversation(p.supplier.id);
```
Senaryo: Ürün sayfası oturumsuz açılır (herkese açık rota) → dokunma → yakalanmamış RepoException, kullanıcıya hiçbir şey olmaz. Tedarikçi ya da çevrimdışı kullanıcı da aynı. Hızlı iki dokunuş iki ürün mesajı kuyruğa alır.
Düzeltme: `storefront_screen.dart:60-74` kalıbını kopyala (oturum yoksa `/entrar?de=…`, `on RepoException` → snackbar) ve meşgul bayrağı ekle.

**product:** başka sorun bulunmadı (tiers.first riski Doğrulanamadı'da).

---

## rfqs

### [Yüksek] Y6 — RFQ formu sayıları yerel ayarı yok sayarak ayrıştırıyor
`features/rfqs/rfqs_screen.dart:348`
```dart
double? _num(String s) => double.tryParse(s.replaceAll('.', '').replaceAll(',', '.'));
```
Senaryo: İngilizce arayüzde miktar "1,000" → 1; hedef fiyat "2.5" → 25. RFQ yanlış miktar/fiyatla yayımlanır.
Düzeltme: `parseDecimal(s, context.lang)`.

### [Düşük] D3 — catch içinde mounted kontrolsüz setState
`features/rfqs/rfqs_screen.dart:374` — Gönderim sırasında sayfa kapanırsa setState-after-dispose. Düzeltme: `if (mounted)`.

(O8 bu dosyada da geçerli: `rfqs_screen.dart:51-52`.)

---

## state / data (providers, backend, outbox)

### [Orta] O1 — Kullanıcıya özel sağlayıcılar kullanıcıya bağlı değil; önbellek kullanıcılar arası sızıyor
`state/providers.dart:182-212`
Etkilenen: conversationsProvider, ordersProvider, messagesProvider, myRfqsProvider, containersProvider, rfqBoardProvider, quote/order aileleri. Hepsi autoDispose değil ve bir kez kuruluyor; `_live` önbellek anahtarı (`'u.${_uid}.orders'`) akış kurulduğu anda sabitleniyor.
Senaryo: Aynı süreçte A çıkış → B giriş: B'nin verisi `u.A.*` anahtarına yazılır; A sonraki açılışta çevrimdışıyken B'nin sipariş ve konuşmalarını görür. B de ilk anda A'nın önbelleğini görebilir.
Düzeltme: Bu sağlayıcılarda `ref.watch(_profileIdProvider)` (bildirim/favorilerde olduğu gibi) ile oturum değişince yeniden kurulmasını sağla.

### [Orta] O2 — autoDispose olmayan family'ler akış sızdırıyor
`state/providers.dart` — productsProvider (her arama sorgusu ayrı), messagesProvider, conversationQuotesProvider (`_PendingPane` konuşma başına bir tane), landedCostProvider, orderProvider, quoteProvider.
Senaryo: Kullanıcı 30 arama yapıp 20 sohbet açar → her `'*'` dokunuşunda (resume, reconnect, login) onlarca ağ isteği tekrarlanır; bellek sürekli büyür.
Düzeltme: `.autoDispose` (gerekirse `keepAlive` + zamanlayıcı).

### [Orta] O3 — Tüm aramalar aynı önbellek anahtarını paylaşıyor
`data/supabase/supabase_backend.dart:532-536`
```dart
        : 'products.search',
```
Senaryo: Yeni arama önce önceki aramanın sonuçlarını `fromCache` olarak yayar; çevrimdışıyken yanlış sonuçlar ekranda kalır.
Düzeltme: Aramayı önbelleğe alma ya da sorguyu anahtara kat.

### [Orta] O4 — Başarısız mesajlar yalnız bellekte; yeniden başlatmada iz bırakmadan kayboluyor
`data/outbox.dart:30, 159-161`
```dart
final List<OutgoingMessage> _failed = [];
...
_failed.add(m);
```
Senaryo: Kalıcı hata (ör. lang reddi) → mesaj pending'den çıkarılıp kaydedilir, `_failed` kaydedilmez → uygulama kapanınca kullanıcının metni yok olur.
Düzeltme: `_failed` listesini de `outbox.v2.<uid>` altında kalıcı yaz.

### [Orta] O5 — Eşlenmemiş hata kodu sonsuz yeniden denemeye ve kuyruk tıkanmasına yol açıyor
`data/supabase/supabase_backend.dart:205-206` ve `:765-768` — `'unknown'` yeniden denenebilir sayılıyor; her 15 sn'de sonsuza kadar. Sıralı gönderim olduğu için baştaki mesaj kalıcı hata veriyorsa (eşlenmemiş Postgres hatası) arkasındaki tüm mesajlar bekler.
Düzeltme: Mesaj başına deneme sayacı tut; N denemeden sonra `failed`'a taşı.

### [Orta] O7 — Ürün koşulları güncellemesi atomik değil
`data/supabase/supabase_catalog_admin.dart:41-68` — `updateProductTerms` üç ayrı istek (ürün update, tier upsert, delete). Ağ ortada koparsa MOQ ile fiyat basamakları uyumsuz kalır (ör. MOQ 1000 ama 500'lük kademe duruyor).
Düzeltme: Atomik `save_product` RPC'sini ya da tek bir terms RPC'sini kullan.

### [Düşük] D8 — Çıkışta gönderilmemiş mesajlar uyarısız siliniyor
`_forgetUser` → `outbox.discard` — Çevrimdışı yazılmış mesajlar oturum kapatılınca sessizce yok olur. Düzeltme: Bekleyen varsa çıkışta onay iste.

**state/data okundu, sorun yok:** json_cache.dart, image_cache.dart, repositories.dart, domain/enums.dart (DB enum'larıyla birebir), domain/notifications.dart, domain/models.dart (tiers.first notu Doğrulanamadı'da). RPC parametre adları `database.types.ts` ile eşleşiyor; landed cost yüzde birimleri (×/100) SQL ile tutarlı.

---

## app (router / shell)

### [Orta] O9 — 600 dp sınırını geçince detay sayfasının durumu sıfırlanıyor
`app/router.dart:263-266` (`_detailPage`; kullanım 102, 123, 148, 153, 182)
Senaryo: Compact'ta `MaterialPage`, diğerlerinde `NoTransitionPage` dönüyor; telefon döndürme / masaüstü pencere boyutlandırma sayfa runtimeType'ını değiştirir → Navigator rotayı değiştirir → teklif formu girdileri, sohbet yazı alanı, konteyner m³ seçimi kaybolur.
Düzeltme: Tek sayfa tipi (ör. `CustomTransitionPage`) kullan, geçişi içeride boyuta göre seç.

### [Düşük] D10 — Rol kontrolü yalnız oturum düzeyinde
`app/router.dart` — `/mis-productos` yalnız girişle korunuyor; alıcı derin bağlantıyla açarsa sunucudan `not_supplier` hatası görür. Veri sunucu tarafında korunuyor; yalnız UX. Düzeltme: redirect'te rol kontrolü.

**app okundu, sorun yok:** app.dart, breakpoints.dart, menu_bar.dart, shell.dart; main.dart.

---

## market / notifications

### [Düşük] D1 — "Tekrar dene" türetilmiş sağlayıcıyı geçersiz kılıyor; hiçbir şey olmuyor
`features/market/market_screen.dart:244` (`rfqsProvider`), `features/notifications/notifications_screen.dart:180`
```dart
onRetry: () => ref.invalidate(notificationsProvider),
```
Türetilmiş Provider yeniden hesaplanır ama alttaki StreamProvider hatada kalır. Düzeltme: Kaynak stream sağlayıcıyı ya da repo `reload…` metodunu çağır.

**okundu, sorun yok:** notification_text.dart.

---

## orders

### [Düşük] D4 — DocFieldState `_pick` await sonrası mounted kontrolsüz
`features/orders/order_actions.dart:285-296` — Dosya seçici açıkken sayfa kapanırsa setState-after-dispose. Düzeltme: `if (!mounted) return;`.

### [Düşük] D6 — OrderActionBar düğmelerinde meşgul koruması yok
`features/orders/order_actions.dart` — İkinci dokunuş sunucudan invalid_transition snackbar'ı getirir (veri bozulmaz). Düzeltme: işlem sürerken düğmeyi `loading` yap.

**orders okundu, sorun yok:** doc_picker.dart, orders_screen.dart.

---

## account

### [Düşük] D5 — Form kaydı sonrası mounted kontrolsüz `onDone` (sayfa kapanmış olabilir)
`features/account/account_forms.dart:62-63` ve `:156-157`
```dart
await ref.read(profileRepositoryProvider).updateProfile(...);
messenger?.showSnackBar(SnackBar(content: Text(l.acctSaved)));
widget.onDone();
```
Senaryo: Kayıt sürerken alt sayfa (sheet) dışarı dokunarak kapatılır → `onDone` → `Navigator.of(ctx).pop()` alttaki rotayı kapatır. Ayrıca ProfileForm `_save` başında `_busy` koruması yok (TButton loading yalnız düğmeyi kapatıyor).
Düzeltme: `if (!mounted) return;` önce `onDone()`.

**account okundu, sorun yok:** account_screen.dart, app_host.dart.

---

## favorites

### [Düşük] D11 — Favori akışı hatası yutuluyor
`features/favorites/favorite_button.dart` (FavoritesNotifier) — `onError` boş; durum `{}` kalır → favoriler ekranı hata yerine "boş" gösterir. Düzeltme: Hata durumunu state'e taşı.

**okundu, sorun yok:** favorites_screen.dart.

---

## supplier / auth / core / config

**okundu, sorun yok:** storefront_screen.dart, company_profile_screen.dart, catalog_providers.dart, product_rules.dart, my_products_screen.dart, terms_editor.dart (Doğrulanamadı notu hariç); auth_screens.dart, regions.dart; core/format.dart, phone.dart, ids.dart, share.dart; config/env.dart, brand.dart; l10n/errors.dart; data/supabase/supabase_backend.dart ve outbox.dart (yukarıdaki bulgular dışında), domain/catalog_admin.dart (1-140).

### [Düşük] D9 — RFQ mesaj kartı kapanmış/ödüllendirilmiş RFQ'da "bulunamadı"
`features/quotes/rfq_message_card.dart` → `/solicitudes/<id>`; `rfq_board` görünümü yalnız açık ve süresi dolmamış RFQ döndürüyor → tedarikçi geçmiş RFQ'yu açamıyor. Düzeltme: Detayı `rfqs` tablosundan/ayrı RPC'den çek ya da kapalı durumu göster.

---

## Doğrulanamadı
- `features/supplier/terms_editor.dart:131-135` `_removeRow` denetleyiciyi hemen dispose ediyor; TextField o karede hâlâ tutuyorsa "used after disposed" olabilir (çalıştırmadan doğrulanamadı).
- `tiers.first` (product_screen 103/361/397, models `tierFor`): kademesiz ürün çökme yapar. Aktif ürünlerde save_product kademe zorunlu tutuyor; tohum/doğrudan tablo yazımı (izinler hâlâ açık) bu kuralı atlayabilir.
- `Outbox.flush` döngü bitişiyle yeni ekleme arasında dar bir yarış penceresi (mesaj bir sonraki tetiklemeye kalabilir).
- Release derlemede `WEB_BASE_URL` verilmezse paylaşım bağlantıları localhost'a düşebilir (config/env.dart varsayılanı).

## Okunmayan dosyalar (24)
data/account_repositories.dart, data/catalog_admin_repository.dart, data/fixture/{fixture_backend, fixture_catalog_admin, fixture_data, fixture_notifications, landed_cost}.dart, features/gallery/gallery_screen.dart (yalnız TQtyStepper çağrısı görüldü), l10n/l10n.dart, theme/{theme, tokens, type}.dart, ui/{basics, icons, pressable}.dart, ui/signature/{container_bar, container_card, order_timeline, price_tag, product_card, rfq_row, route_strip, supplier_badge, tag_shape}.dart.

## Düzeltme durumu (6 Ara 2026)

Ortak sayı kuralı: `app/lib/core/numbers.dart` (`parseDecimal`/`tryParseDecimal`); tüm sayı alanları (TQtyStepper, teklif formu, RFQ formu, ürün koşulları, ödeme) bunu kullanır. Belirsiz giriş doğrulama hatasıdır.

| Bulgu | Durum |
|---|---|
| K1 | düzeltildi — `ui/field.dart` ortak ayrıştırıcı; test: containers_reserve_test "K1: odak kaybı "4,0" m³ değerini 40 yapmaz (es)", "K1: en dilinde "2.5" → 2.5"; core_numbers_test (es/tr/en × 12 giriş matrisi) |
| Y1 | düzeltildi — `_shownCbm` kırpılmış hacim gönderilir; test: containers_reserve_test "Y1: rezervasyon ekranda gösterilen (kırpılmış) hacmi gönderir" |
| Y2 | düzeltildi — `parseNum` → ortak ayrıştırıcı; test: quotes_form_model_test "Y2: es'te "0.580" birim fiyatı 580 sayılmaz, satır hatası verir" |
| Y3 | düzeltildi — `_submit` `_busy` koruması (+ giriş/kayıt/kuruluş/RFQ/konteyner/ödeme/sohbet formları tarandı, aynı koruma); test: quotes_double_submit_test "Y3: Cmd+Enter iki kez (gönderim sürerken) tek teklif gönderir" |
| Y4 | geçersiz — postgrest-dart `order()` varsayılanı `ascending: false`; en yeni 300 zaten geliyordu. Sıra açık yazıldı; koruma testi: messages_fetch_order_test "Y4: 350 mesajlık sohbette son 300 gelir, eskiden yeniye sıralı" |
| Y5 | düzeltildi — oturumsuz → `/entrar?de=…`, hata snackbar, meşgul koruması; test: product_contact_test (3 test "Y5: …") |
| Y6 | düzeltildi — RFQ formu ortak ayrıştırıcı + `rfqFormNumberInvalid`; test: rfqs_form_test "Y6: en dilinde "1,000" adet ve "2.5" hedef fiyat doğru okunur", "Y6: es'te belirsiz "1.5" adet yayımlanmaz, sayı hatası gösterilir" |
| O1 | düzeltildi — kullanıcıya özel sağlayıcılar `_profileIdProvider` izler; `_live/_fresh` u./pub. anahtarına yalnız akışın sahibi yazar; test: providers_dispose_test "O1: oturum değişince kullanıcıya özel akışlar yeniden kurulur", user_cache_scope_test "oturum değişince eski akış eski kullanıcının anahtarına yazmaz" |
| O2 | düzeltildi — family'ler `autoDispose` (+ Future'larda 2 dk keepAlive); test: providers_dispose_test "family sağlayıcılar dinleyici kalmayınca bırakılır" |
| O3 | düzeltildi — arama önbelleğe alınmaz; test: products_search_cache_test "O3: yeni arama önceki aramanın sonuçlarını önbellekten göstermez" |
| O4 | düzeltildi — başarısızlar `outbox.failed.v1.<uid>` altında kalıcı, sohbette "gönderilemedi" olarak görünür; test: outbox_failed_test "O4: kalıcı hatayla başarısız mesaj yeniden açılışta da "gönderilemedi" olarak durur" |
| O5 | düzeltildi — bağlantı dışı hatada mesaj başına 5 deneme, sonra başarısız; kuyruk arkası gider; test: outbox_failed_test "O5: eşlenmemiş hata (unknown) sınırlı denenir, …", "bağlantı hatası (offline) sınırsız beklenir, sıra korunur" |
| O6 | düzeltildi — ValueKey + `findChildIndexCallback`; test: messages_chat_test "O6: yeni mesaj gelince balon durumu (orijinali göster) aynı mesajda kalır" |
| O7 | düzeltildi — `updateProductTerms` atomik `save_product` RPC'si; test: supplier_integration_test 2b adımı (kademe reddinde MOQ/termin değişmez) |
| O8 | düzeltildi — konteyner ve RFQ liste/detay: yükleniyor/hata/boş ayrımı; test: containers_reserve_test ve rfqs_form_test "O8: … sonsuz iskelet yok" (boş + hata) |
| O9 | düzeltildi — tek sayfa tipi `CustomTransitionPage`; test: containers_reserve_test "O9: 600 dp eşiği geçilince detaydaki seçim korunur (sayfa tipi sabit)" |
| O10 | düzeltildi — metin yalnız başarıdan sonra silinir, hata snackbar; test: messages_chat_test "O10: gönderim reddedilirse yazılan metin kaybolmaz ve hata gösterilir" |
| D1 | düzeltildi — kaynak sağlayıcı yeniden kurulur; test: retry_test "D1: pazar — …", "D1: bildirimler hata → …" |
| D2 | geçersiz — Riverpod 3.5'te dispose sonrası `ref.invalidate` istisna atmıyor (yeniden üretilemedi); mounted koruması yine eklendi; koruma testi: quotes_double_submit_test "D2: …" |
| D3 | düzeltildi — catch içinde `mounted` kontrolü (ayrı test yok; rfqs_form_test formu koşar) |
| D4 | geçersiz — yeniden üretilemedi; `!mounted` koruması yine eklendi; koruma testi: orders_busy_test "D4: dosya seçici açıkken sayfa kapanırsa dispose sonrası setState yok" |
| D5 | geçersiz (zararsız) — kapanmış bağlamda `Navigator.of` hata atar, `catch` yutar; alttaki rota kapanmıyor (eski kodda da yeşil). `mounted` + `_busy` koruması eklendi; koruma testi: account_forms_busy_test "D5: kayıt sürerken pencere kapatılırsa alttaki sayfa kapanmaz" |
| D6 | düzeltildi — eylem sürerken düğmeler kapalı; test: orders_busy_test "D6: sipariş eylemi sürerken eylem düğmeleri meşgul (ikinci dokunuş yok)" |
| D7 | düzeltildi — konuşma listesi hatasında hata + tekrar dene; test: messages_chat_test "D7: …" |
| D8 | düzeltildi — bekleyen/başarısız mesaj varken çıkış onay ister; test: signout_pending_test "D8: bekleyen mesaj varken çıkış onay ister; …", "D8: bekleyen mesaj yoksa çıkış onaysız" |
| D9 | düzeltildi — panoda olmayan talep `rfqs` tablosundan okunur, durum etiketiyle açılır, teklif düğmesi gizli; test: rfq_closed_detail_test "D9: ödüllendirilmiş talep durumuyla açılır, "bulunamadı" yok" |
| D10 | düzeltildi — `/mis-productos` alıcıya kapalı (redirect `/`); test: rpc_shapes_test "D10: tedarikçi yolları alıcıya kapalı (ana sayfaya)" |
| D11 | düzeltildi — favori akışı hatası ekranda hata + tekrar dene; test: favorites_error_test "D11: favori akışı hatası yutulmaz; Reintentar yeniden kurar" |
| Ek: UTC saat | düzeltildi — `core/time.dart parseTimestamp` (`toLocal`), `Fmt` yerel gösterir; test: core_time_test (TZ=America/Caracas ve Asia/Tokyo alt süreç) |
| Ek: kayıt şifresi 8 | düzeltildi — kayıt ekranı + ARB "Mínimo 8 caracteres"; test: auth_register_rules_test. Not: sunucu `supabase/config.toml` `minimum_password_length = 6` (bu ajan yazamaz) |
| Ek: landed cost FCL+LCL | düzeltildi — yeni alanlar, döküm "n × 40HC completo + X m³ LCL", sabit veri yeni kural; test: landed_cost_test "karma: …", "sunucu yanıtı: containers numeric …", product_contact_test "navlun dökümü karma …" |
| Ek: ödeme > bakiye×1,10 | düzeltildi — istemci + sunucu `amount_usd` → alan hatası; test: orders_busy_test "ödeme: bakiyenin %10 fazlası → …", errors_details_test |
| Ek: invalid_port / invalid_cbm | düzeltildi — ayrıntılı metin; test: errors_details_test |
| Ek: FOB/EXW navlun | düzeltildi — form navlun göndermez, `freight_usd` metni; test: quotes_form_model_test "send_quote: FOB/EXW'de navlun gönderilmez …" |
| Ek: Realtime payments/quotes | düzeltildi — aboneliğe eklendi (birim testi yok; bütünleşme Realtime adımları yeşil) |
| Ek: reauthentication_needed | düzeltildi — `_authCode` + `errReauthNeeded` (es/tr/en); test: account_password_test "yeniden kimlik doğrulama gerekir: …" |

Bilinen ayrışma: web tarafındaki sayı ayrıştırıcıları (`web/src/components/orders/num.ts`, `web/src/components/supplier/product-rules.ts`) eski kuralı kullanıyor (bu ajan web/'e yazamaz).
