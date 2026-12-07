# Uygulama (Flutter) — durum

Tarih: 5 Ara 2026 · Alan: `app/` (+ `docs/shots/app-*.png`). Çalışma kuralları: `app/CONVENTIONS.md`.

## 2. dalga (2a): Supabase, kimlik, canlı mesajlaşma, çevrimdışı kuyruk

### Doğrulama (bu makinede çalıştırıldı)

```
cd app
dart run tool/l10n_merge.dart --check   → 371 anahtar, 4 parça — güncel
dart analyze                            → No issues found!
flutter test                            → +84 ~9: All tests passed!   (9 atlanan = bütünleşme, bayraksız)
  test/unit     → 41   test/widget → 12   test/golden → 31
flutter test --tags integration --dart-define=INTEGRATION=true   → +9: All tests passed!  (yerel Supabase, 59321)
```
Bütünleşme testleri **gerçek yerel arka uca** karşı (`SupabaseBackend` + `SupabaseClient`, gerçek HTTP ve
Realtime soketi; `HttpOverrides.global = null`): benzersiz e-postayla alıcı + tedarikçi kaydı ve
`complete_onboarding` · demo alıcı girişi/yanlış şifre/çıkış · `list_products` sayfalama →
`product_detail` → `estimate_landed_cost` (liste = MOQ dökümü, döküm toplamı = toplam, birim = toplam/adet)
→ `list_products(p_ids)` · `start_conversation` (ikinci çağrı aynı id) → `send_message` aynı `client_id`
iki kez → **tek satır** → tedarikçi oturumunda **Realtime ile düşüyor** → tedarikçi yanıtı alıcıya düşüyor
→ `mark_conversation_read` · çeviri ucu 503/erişilemez → `translation_unavailable` · **çıkış kutusu**:
depo düzeyinde taklit ağ kesintisinde mesaj kuyrukta (`Delivery.queued`), ağ gelince aynı `client_id`
ile gidiyor ve tek satır · konteyner payı ayırt → kendi sarı dilimi → iptal (doluluk eski değerine döner)
· kapasite aşımı hata kodu · talep panosu ikinci açılışta önbellekten başlıyor. Testler demo verisine ve
herkese açık talep panosuna yazmaz; her çalıştırma iki `it-<zaman>-…@trato.test` kullanıcısı ve aralarında
bir konuşma bırakır. `supabase db reset` çalıştırılmadı.

**Derleme:** macOS derlemesi **denenmedi (disk)** — başta 2,4 GB, sonda 1,8 GB boş (eşik 3 GB). iOS/Android/
Windows derlemesi yok. Yani uygulamanın gerçek arka uçla **ekranda** açıldığı doğrulanmadı; doğrulanan
depo katmanı (bütünleşme testleri) ve ekranlar (fixture ile widget/golden). Swift/C++/manifest
değişiklikleri derlenerek doğrulanmadı.

### Yapılanlar

**Veri katmanı.** `lib/data/repositories.dart` arayüzleri güncellendi ve `Backend` birleşimi eklendi
(Catalog, Container, Rfq, Messaging, Order, **Auth**, Connectivity + `outbox`). İki uygulama:
`lib/data/supabase/supabase_backend.dart` (gerçek) ve `lib/data/fixture/fixture_backend.dart` (testler,
galeri, `--dart-define` verilmeden açılan demo). Seçim `state/providers.dart` → `backendProvider`:
`SUPABASE_URL` + `SUPABASE_ANON_KEY` varsa Supabase, yoksa fixture. Testler `backendProvider`'ı geçersiz kılar.
* Her ağ çağrısı `_call`: 15 sn zaman aşımı → `timeout`; `PostgrestException.message` (arka ucun makine
  kodu) → `RepoException(code, details, hint)`; Auth hataları → `invalid_credentials`, `email_taken`,
  `weak_password`, `invalid_email`; soket hataları → `offline` + bağlantı durumu. Çevrimdışıyken 12 sn'de
  bir hafif yoklama; bağlantı gelince bütün canlı akışlar tazelenir ve kuyruk boşaltılır.
* **Kodu kullanıcı mesajına çeviren tek yer:** `lib/l10n/errors.dart` (`describeError`) +
  `lib/l10n/parts/errors.*.arb` (backend.md'deki bütün kodlar + istemci kodları). Ekranlar ve `ErrorState`
  bunu kullanır; hata ekranlarında "Reintentar".
* **Yavaş bağlantı:** açılışta `reference_data()` (limanlar, kategori ağacı + ürün sayıları, BCV, sabitler)
  ve `my_context()`; ürün sayfası **tek** `product_detail` çağrısı. **Disk önbelleği** `lib/data/json_cache.dart`
  (shared_preferences, ham JSON + kayıt zamanı): referans verisi, `list_products` ilk sayfası (aramasız
  sorgular), talep panosu, konteyner panosu, konuşmalar, mesajlar, siparişler, son açılan ürün sayfaları,
  `my_context`. Akışlar önce önbelleği verir, sonra ağı (`Fresh.fromCache/fetchedAt`); pazarda
  "Actualizado hace …" satırı. Oturuma bağlı önbellek çıkışta silinir.
* **Canlı veri:** oturum başına tek Realtime kanalı (`messages`, `conversations`, `orders`, `order_events`,
  `shared_containers`; RLS süzer). Olay → iç konu (`messages:<id>`, `conversations`, `orders`, `containers`)
  → ilgili akış 250 ms gecikmeyle yeniden okur. Önce abone olup sonra ilk değer verilir (olay kaçmaz).
* **Çevrimdışı kuyruk** (`lib/data/outbox.dart`, `PrefsOutboxStore` ile diskte; uygulama kapanıp açılsa da
  korunur): mesaj önce kuyruğa, ekranda hemen (bekliyor/gönderiliyor/gönderilemedi); `send_message` aynı
  `client_id` ile. Geçici hata (`offline`, `timeout`, `rate_limited`, bilinmeyen) → sıra korunur;
  `rate_limited` → arka ucun `hint` saniyesi kadar bekleyip yeniden dener; kalıcı hata (ör. `body_too_long`)
  → "No enviado · Reintentar". Eşzamanlı iki boşaltma aynı işi bekler (çift gönderim yok).
* **Çeviri:** metin mesajı gidince `POST {WEB_BASE_URL}/api/translate` (`Authorization: Bearer <access token>`,
  `{message_id}`); 503 ya da uç erişilemezse sessizce orijinal kalır (balon "Sin traducción · original en …"
  der). Bu makinede web ucu yok → yol bütünleşme testinde sınandı. Önizleme `last_message_translations`
  ile okuyucunun dilinde.
* Modeller (`domain/models.dart`) gerçek yanıt biçimleriyle: `ProductDetail.fromJson` = `product_detail`;
  `ProductPage` (`total_count`); `PriceTier.landedUnitUsd(_low/_high)`; `ImageRef` (`thumb_path`) +
  `ImageCredit`; `LandedCost` yeni alanlar (`duty_basis`, `duty_hs_prefix`, aralık, güven, `per_unit_usd_low/high`,
  `freight_confidence/as_of`, `freight_included`, `customs_fee_pct`); `SharedContainer.slices`;
  `ConversationSummary.fromRow` (rol tarafı); `MyContext`; `ReferenceData`; `Fresh<T>`. Gerçek yanıtlar
  `test/fixtures_json/`'da, `test/unit/rpc_shapes_test.dart` okur.

**Kimlik.** `/entrar`, `/registro` (hesap türü: "Comprador — Venezuela" / "Proveedor — Türkiye"),
`/registro/empresa` (`complete_onboarding`; ad, şirket, eyalet/il listesi — `features/auth/regions.dart`:
24 VE eyaleti, 81 il — şehir, telefon/WhatsApp), çıkış (Hesap). Oturum `supabase_flutter` ile kalıcı.
Yönlendirme saf işlev `authRedirect` (`app/router.dart`, birim testli): oturumsuz kullanıcı pazar, ürün,
konteyner ve talep panolarını gezer; `/mensajes`, `/pedidos`, `/cuenta`, `/mis-productos` → `/entrar?de=…`
ve girişten sonra geri döner; `profile: null` → kayıt tamamlama; `my_context` gelmeden karar verilmez
(açılışta oturum geri yüklenirken yanlış yönlendirme olmaz; çevrimdışı açılışta son bilinen bağlam).
Geniş ekranda giriş formunun yanında pazarın o anki durumu (ürün sayısı, BCV, kesimi en yakın 3 konteyner).

**Role göre kabuk.** Tedarikçi: Mis productos, Solicitudes, Mensajes, Pedidos, Cuenta; alıcı/oturumsuz:
pazar düzeni. `/mis-productos` (`features/supplier/supplier_home_screen.dart`): tedarikçinin pazarda görünen
ürünleri (`list_products(p_supplier)`), açık talep ve okunmamış sayısı, katalog düzenlemenin sonraki teslimde
geleceği notu. Sohbette karşı tarafın dili ve yazma ipucu role göre; teklif kabul/ret yalnız alıcıda;
sipariş eylemleri (ödeme bildir, teslim aldım) yalnız alıcıda; karşı taraf adı role göre.

**Pazar + ürün (gerçek veri).** Arama 250 ms gecikmeli; kategori (kök kategoriler, alt kategorileri RPC
kapsar), sıralama, varış limanı; **sonsuz kaydırma** (liste sonuna 600 dp kala sonraki sayfa + "Cargar N más").
Görseller Storage `catalog` kovasından: listelerde her zaman `-thumb`, ürün sayfasında tam boy (veri
tasarrufunda `-thumb`); **disk önbelleği** `lib/ui/net_image.dart` (bağımlılıksız `ImageProvider`,
`path_provider` önbellek klasörü, FNV-64 dosya adı; `cached_network_image` eklenmedi). Ürün sayfası:
galeri (çoklu görselde 1/2/3 seçici), CC BY / BY-SA görsellerde "Foto: yazar · lisans" (lisans bağlantısı),
kademe tablosu, hesaplayıcı RPC'den; birim "≈ $X" etiketi + "entre $low y $high" (vergi aralığı), döküm
altında sakin notlar: vergi dayanağı (partida/capítulo/genel) · aralık · güven; navlun vekil/düşük güvenli
ise "Flete de referencia (2026-11): …", navlun yoksa "total sin flete". Hizmet bedeli adı "Tasa por
Determinación del Régimen Aduanero". "Más de este proveedor" şeridi (`more_from_supplier`).

**Mesajlar (gerçek, canlı).** Liste + sohbet Supabase'den; Realtime ile yeni mesaj, okunmamış sayacı,
liste sırası; açık sohbete mesaj düşünce `mark_conversation_read` (bu otomatik okundu işareti ve sohbet ekranının canlı güncellenmesi yalnız depo düzeyinde sınandı, ekranda gerçek veriyle görülmedi); ürün sayfasından `start_conversation` +
ürün kartı mesajı; teklif kartında `respond_quote`; sistem mesajları; teklifler `quotes(*, quote_items(*), orders(id))`.

**Konteyner, talep, sipariş.** `container_board` dilimleri çubukta **ayrı ayrı** (1 px ayraçla; kendi payın
sarı); ayırt + "Cancelar mi reserva" (`cancel_container_slot`, onaylı). Talep panosu + yeni talep (`rfqs`
insert, RLS). Sipariş listesi + çizelgeli detay; `report_payment` (**dekont dosyası seçimi bu turda yok**,
referans metniyle; `p_proof_path = null`); `advance_order(delivered)`; Realtime ile durum canlı.

**ARB parçaları.** `lib/l10n/parts/{core,auth,errors,supplier}.{es,tr,en}.arb` kaynak;
`dart run tool/l10n_merge.dart` birleştirir ve doğrular (aynı anahtar iki parçada / dil kümesi farkı / es
dışında `@` açıklaması → hata; `--check` testte koşar). 371 anahtar.

**Yapılandırma.** `lib/config/env.dart`: `SUPABASE_URL`, `SUPABASE_ANON_KEY` (publishable), `WEB_BASE_URL`
(varsayılan `http://127.0.0.1:3100`). `tool/run_local.sh` yerel değerlerle `flutter run` yapar.
**Android emülatörü:** `HOST=10.0.2.2 tool/run_local.sh -d emulator-…` (makinenin 127.0.0.1'i emülatörde
10.0.2.2); yalnız debug manifest'e `usesCleartextTraffic="true"` eklendi. iOS/macOS'ta `127.0.0.1` IP
adresine düz http'nin ATS'ye takılmadığı varsayıldı — **cihazda denenmedi**.

**Paketler.** Yeni: `path_provider` 2.1.6 (görsel disk önbelleği). Supabase yığını: supabase_flutter 2.18.3,
supabase 2.16.5, gotrue 2.27.3, realtime_client 2.13.2.

**Ekran görüntüleri** (`docs/shots/`, 31 dosya, fixture veriyle): önceki 22'ye ek
`app-signin-{phone,desktop}`, `app-signup-{phone,desktop}`, `app-onboarding-{phone,desktop}`,
`app-supplier-{phone,tablet,desktop}`. Bakıp düzelttiklerim: geniş ekranda giriş formunun dev boş sayfada
kalması (yanına pazar durumu), kayıt formunda eyalet seçicinin daralması, dar hesaplayıcıda liman adı
yerine kod eşiği. Gerçek veriyle ekran görüntüsü yok (macOS derlemesi yapılmadı).

### Sonraki ajanlar için bağlantı noktaları

Ayrıntı `app/CONVENTIONS.md`. Kısaca: her ajan `lib/features/<özellik>/` + `lib/l10n/parts/<özellik>.*.arb`
+ önekli test dosyaları; ortak dosyalara yalnız ekleme. Tedarikçi kataloğu → `/mis-productos` dalı ve
yeni bir `CatalogAdminRepository` (ürün/görsel/kademe yazma, `catalog/<company_id>/` yükleme + `-thumb`);
tedarikçi teklif/talep → `start_conversation_from_rfq`, `send_quote` (MessagingRepository'e ekleme);
sipariş ilerletme ve ödeme onayı → `features/orders`'ta `isBuyer == false` dalı.

### Eksikler / bilerek ertelenenler

* macOS derlemesi ve gerçek veriyle ekran belgesi (disk). Uygulama gerçek arka uçla hiç çalıştırılmadı.
* Ödeme dekontu dosyası, mesaj ekleri (görsel/dosya) — Storage yükleme yok.
* Bildirimler (`notifications`) ekranı yok; `my_context.unread_notifications` okunuyor ama gösterilmiyor.
* Tedarikçi ekranları (katalog, teklif gönderme, sipariş ilerletme) — sonraki ajan.
* Okunmamış sayısı oturumsuzken gösterilmez; teklif durumları (`quotes` Realtime yayınında değil) mesaj olayı
  ya da kendi eylemimizle tazelenir.
* `start_conversation` için hız sınırı (`rate_limited`) dışında kalıcı hata ekranı genel mesajla gösterilir.
* Görsel disk önbelleğinin boyut sınırı/temizliği yok (katalog görselleri ≤180 KB, thumb ≤25 KB).
* Android uyarlanır simge, Android/iOS'ta ATS/cleartext cihazda sınanmadı.

### Sözleşmeden sapmalar / notlar

* `Quote.number` şemada yok: istemci `COT-` + id'nin ilk 6 hanesi gösteriyor.
* FCL eşiği sabit veride arka uçla aynı (%100); web sabit verisi %85 kullanıyordu (web ekibine not).
* Bütünleşme testleri DB'ye test kullanıcıları ve bir konuşma bırakır (silme yetkisi yok); herkese açık
  panolara yazmaz.

# 1. dalga (temel, tasarım sistemi, sabit veri) — arşiv

Tarih: 5 Ara 2026 · Alan: `app/` (+ `docs/shots/app-*.png`)

## Yapılanlar

**Proje.** `flutter create --org com.trato --project-name trato --platforms=android,ios,macos,windows app`.
Flutter 3.47.1 / Dart 3.13.1. Bağımlılıklar (pubspec.lock):

| paket | sürüm |
|---|---|
| flutter_riverpod (riverpod) | 3.5.0 |
| go_router | 18.1.5 |
| supabase_flutter | 2.18.3 (yalnız iskelet: `Env.hasSupabase` ise `Supabase.initialize`) |
| intl + flutter_localizations | 0.20.3 / SDK |
| url_launcher | 6.3.3 (WhatsApp `wa.me` paylaşımı) |
| shared_preferences | 2.5.6 (ayarlar + çevrimdışı mesaj kuyruğu) |
| flutter_lints (dev) | 6.0.0 |

`cupertino_icons`, `google_fonts` vb. yok. Archivo değişken yazı tipi (`Archivo[wdth,wght].ttf`, OFL) google/fonts
deposundan `assets/fonts/Archivo-Variable.ttf` olarak gömülü, lisans `assets/fonts/OFL.txt`.

**Yapılandırma.** `lib/config/brand.dart` (ad tek yerde: `Brand.wordmark`, `Brand.displayName`, `WEB_BASE_URL`),
`lib/config/env.dart` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `API_BASE_URL`, hepsi `--dart-define`).

**Tasarım sistemi** (`lib/theme`, `lib/ui`):
- `TratoColors` (ThemeExtension) BRIEF belirteçleri birebir + koyu tema; `TratoType`: her stil `wght` ve `wdth`
  eksenini açıkça verir (dosyanın varsayılan ağırlığı 600 olduğu için şart), başlıklar wdth 100–112, veri/etiket 84–88,
  rakamlarda `tabularFigures`. Material yalnız altyapı: dalga efekti, yükselti, hap köşe kapalı.
- Kendi bileşenler: `Pressable` (imleç, hover, odak halkası, Enter/Space, sağ tık/uzun basma), `TButton`
  (primary/secondary/ghost/danger, 36 dp masaüstü / 44 dp dokunmatik), `TIconButton`, `TLink`, `TField`, `TSearchField`
  (⌘K / Ctrl K ipucu), `TSelect`, `TSegmented`, `TQtyStepper` (kademe eşiklerine atlar), `TChip`, `TToggle`
  (dikdörtgen), `StatusLabel`, `CountBadge`, `TCard`, `SectionHeader`, `KeyValueRow`, `Monogram`, `PaneHeader`,
  `MasterDetail`, `LoadingBlock` (ince çizgi + iskelet), `EmptyState`, `ErrorState`, `OfflineBanner`/`OfflineStrip`,
  `confirmDialog`, `showSheetOrDialog` (telefonda alt sayfa, genişte pencere).
- İmza bileşenleri (`lib/ui/signature`, web bileşenleriyle aynı çizim kuralları): `LandedTag`/`PriceTag` (sol kenarı V
  çentikli `ClipPath`, web `clip-path` ile aynı geometri), `LandedCostBreakdown`, `ContainerBar` (CustomPainter, 5:1,
  oluklu sac, `sea` dilimler, kendi payı `tag`, girilen hacim önizlemesi, köşe dikmeleri) + `ContainerFill`
  (genişte çubuk solda/rakamlar sağda), `ContainerCard`, `RouteStrip` (300 dp altında yalnız kodlar), `ProductCard`,
  `ProductImage` (görsel yoksa `ground` + ürün adı), `SupplierBadge`/`VerificationMark`, `QuoteCard` (proforma tablosu,
  <380 dp'de satır düzeni, kabul/ret onaylı), `OrderTimeline` (≥600 dp yatay, darda dikey, şimdiki durak `tag` halkalı),
  `ChatBubble` (çeviri/orijinal geçişi, çeviri yoksa açıkça "Sin traducción", sağ tık/uzun basma menüsü: kopyala /
  orijinali göster, kuyruk durumu), `SystemLine`, `DayDivider`, `RfqRow`, `Logo`.

**Uyarlanır kabuk** (`lib/app`): `LayoutSize` <600 / 600–1100 / ≥1100 dp, `MediaQuery` genişliğinden anlık.
`StatefulShellRoute.indexedStack` (dal durumu korunur). Telefonda alt çubuk 5 sekme (web ile aynı: Mercado,
Solicitudes, Mensajes, Pedidos, Cuenta; Contenedores pazardan açılır; sohbette alt çubuk gizlenir), tablette ray
(6 bölüm), masaüstünde 232 dp yan menü (rozetler, BCV kuru, hesap). Ana/detay: her bölümde iç içe `ShellRoute`; darda
detay yığına biner (geri hareketi çalışır), genişte liste sabit kalır ve detay geçişsiz değişir. Seçim yokken geniş
ekranda boş bölme bırakılmaz (konteyner/talep/sipariş: ilk kayıt; mesajlar: "Pendiente de su respuesta" iş listesi).

Rotalar (web yollarıyla uyumlu, dil öneki yok): `/`, `/producto/:slug`, `/solicitudes[/:id]`, `/contenedores[/:code]`,
`/mensajes[/:id]`, `/pedidos[/:id]`, `/cuenta`, `/dev/galeria` (yalnız debug derlemesi).

**Ekranlar** (`lib/features`, hepsi sabit veriyle, gerçek gezinme ve durumlarla):
- Pazar: masaüstünde sol süzgeç sütunu (kategoriler + sıralama), üstte arama + "Puesto en" liman seçici, açık
  konteynerler ve son talepler yan yana, ürün ızgarası (sütun sayısı genişlikten, en dar kart 196 dp). Tablet: çip
  şeridi + iki sütunlu bant + 3 sütun; telefon: yatay konteyner şeridi, 2 talep, 2 sütun. Arama 250 ms gecikmeli,
  aksan duyarsız; aşağı çek-yenile.
- Ürün: kademeli fiyat tablosu (mevcut kademe vurgulu, % indirim), **indirilmiş maliyet hesaplayıcı** (adet stepper +
  liman seçici → tam döküm, birim etiket, Bs., koli/m³, "estimado" notu; uygun ortak konteyner varsa "Cabe en
  MER-LAG-0126…" önerisi), paketleme (40HC'ye sığan koli dahil), özellikler, açıklama, tedarikçi kutusu,
  "Contactar al proveedor" (konuşmayı açar/başlatır, ürün kartı mesajı ekler), WhatsApp paylaşımı. Telefonda alt sabit
  eylem çubuğu.
- Mesajlar: telefonda liste → sohbet; tablette liste + sohbet; masaüstünde üç bölme (liste, sohbet, bağlam: tedarikçi,
  süren sipariş çizelgesi, konuşulan ürün, teklifler). Çevirili balonlar, ürün kartı mesajı, teklif kartı, sistem
  mesajı, gün ayraçları. Enter gönder / Shift+Enter satır; Esc önce bağlam bölmesini, sonra seçimi kapatır; çevrimdışı
  gönderilen mesaj "En cola" görünür, bağlantı gelince gönderilir.
- Konteynerler: liste (açık + yolda) + detay (rota, büyük çubuk + girilen hacim önizlemesi, kesim/ETD/ETA/m³ fiyatı/boş
  hacim/katılımcı, "Reservar espacio" + navlun payı hesabı, WhatsApp paylaşımı).
- Talepler: liste (Todas / Mis solicitudes) + detay (çeviri varsa arayüz dilinde, "Publicada en español" notu) +
  "Nueva solicitud" formu.
- Siparişler: liste (durum, ilerleme çubuğu) + detay (sıradaki adım metni, alıcı eylemi: "Reportar pago" formu /
  "Confirmar recepción", ödeme çubuğu, çizelge, kalemler, ödemeler, sevkiyat).
- Hesap: şirket/kullanıcı, dil (es/tr/en), tema (sistem/açık/koyu), varsayılan liman, veri tasarrufu; demo verisi notu;
  debug'da "Simular sin conexión" ve galeri bağlantısı.
- Bileşen galerisi `/dev/galeria`.

**Masaüstü dokunuşları:** ⌘K / Ctrl+K (başka daldayken pazara gidip aramaya odaklanır), ⌘1–6 / Ctrl+1–6 bölümler,
hover durumları ve tıklama imleçleri, sağ tık menüsü (mesaj), macOS `PlatformMenuBar` (Trato / Ver: Buscar, Cambiar
tema / Ir: bölümler / Ventana), Esc ile bölme kapatma. Mobil: aşağı çek-yenile, ≥44 dp hedefler, `SafeArea`.

**Platform ayarları:** macOS debug+release entitlements `com.apple.security.network.client`; `MainFlutterWindow.swift`
`contentMinSize` 900×600, ilk boyut 1280×800; `PRODUCT_NAME = Trato`. Windows: `WM_GETMINMAXINFO` ile en küçük
900×600 (DPI ölçekli), başlık "Trato", Runner.rc ürün adı. Android: `INTERNET`, `android:label="Trato"`.
iOS: `CFBundleName`/`CFBundleDisplayName` Trato. Simgeler logodan tek betikle: `tool/make_icons.sh`
(Flutter test ortamında logo şekli + Archivo ile 1024 px çizer → `tool/icon/make_icons.py` Pillow ile Android
mipmap'leri, iOS AppIcon (alfasız), macOS AppIcon (kenar boşluklu yuvarlatılmış kare), Windows `.ico` üretir). Çalıştırıldı.

**l10n:** `lib/l10n/app_{es,tr,en}.arb` (es şablon, ~300 anahtar, usted, "cotización/solicitud/contenedor/flete";
tr ve en tam). Koda gömülü arayüz metni yok (istisna: dil seçicideki dil adları `languageEndonyms` — veri; galeride
bileşen adları). Biçim `lib/core/format.dart`: es/tr `1.234,56` (CLDR es 4 haneyi gruplamadığı için ayırıcılar elle),
en `1,234.56`; tarih es `5 dic 2026`, tr `5 Ara 2026`, en `5 Dec 2026`; yüzde es `16 %`, tr `%16`, en `16%`.

## Doğrulama (bu makinede çalıştırıldı)

```
cd app
dart analyze                 → No issues found!
flutter test                 → 00:07 +60: All tests passed!
```
60 test = 29 birim + 9 widget + 22 altın görüntü.
- Birim: biçimleyiciler (es/tr/en sayı, para, Bs., m³, yüzde, tarih, gün farkı), l10n geri düşme
  (kullanıcı dili → es → en → tr; arayüz dili kayıtlı → cihaz → es), ARB anahtar eşitliği, ARB'de marka adı yok,
  sabit veri maliyet hesabı (termo 1 L × 1.200 → La Guaira tüm kalemler elle hesapla; FCL eşiği; MOQ'ya yükseltme;
  liman farkı; `list_products` satırı = MOQ hesabı), çevrimdışı kuyruk (bekletme/sıra/tekil `client_id`),
  teklif kabulü yan etkileri.
- Widget: üç kırılımda doğru gezinme (alt çubuk / ray / yan menü, liste→sohbet, üç bölme + Esc), pencere daraltılınca
  anlık düzen değişimi ve dal durumunun korunması, ⌘K odak, derin bağlantı; teklif kartı kabul akışı (onay penceresi →
  "Aceptada" → sistem mesajı → "Ver pedido" → TRT-26-000122 detay), ret iptali, Enter ile gönderme + çevrimdışı kuyruk.
- Altın görüntüler: gerçek Archivo + Material ikon yazı tipi `test/flutter_test_config.dart`'ta `FontLoader` ile
  yüklenir. Üretmek/kopyalamak: `tool/update_shots.sh`.

Ekran görüntüleri (`docs/shots/`, 22 dosya; telefon 390×844 @2x, tablet 834×1194 @1,5x, masaüstü 1440×900 @1,5x):
`app-{market,product,messages,containers,gallery}-{phone,tablet,desktop}.png`,
`app-market-{phone,tablet,desktop}-dark.png`, `app-product-phone-{tr,en}.png`, `app-market-desktop-{tr,en}.png`.
Hepsini açıp inceledim; düzeltilenler: konteyner çubuğunun geniş alanda dev görünmesi (genişlik sınırı + yan yana
düzen), boş görsel alanlarının sayfayı kaplaması (kartta 2,4:1, ürün sayfasında küçük kutu/ince bant + çerçeve),
masaüstü ürün sayfasında hesaplayıcının katın altında kalması, ⌘ glifinin Archivo'da olmaması (ikonla çizildi),
telefonda yazma alanı ipucunun kesilmesi, dar liman seçicide "Puerto Ca…" (kod gösterilir), tr negatif yüzde
(`-%6,1`), canlı akışta ilk değer ile abonelik arasında değişiklik kaçması (okunmamış sayısı güncellenmiyordu).
Taşma (overflow) uyarısı kalmadı.

## Depo arayüzleri ve 2. dalga (Supabase) notları

Arayüzler: `lib/data/repositories.dart` — `CatalogRepository`, `ContainerRepository`, `RfqRepository`,
`MessagingRepository`, `OrderRepository`, `AccountRepository`, `ConnectivitySource`; modeller
`lib/domain/models.dart` (her biri snake_case `fromJson`; sabit veri de aynı JSON'dan okunur). Sabit veri uygulaması
`lib/data/fixture/fixture_backend.dart` (tek nesne, RPC yan etkilerini taklit eder), çevrimdışı kuyruk
`lib/data/outbox.dart` (`PrefsOutboxStore` ile kalıcı). Sağlayıcılar `lib/state/providers.dart`: 2. dalgada yalnız
`*RepositoryProvider`'lar `Env.hasSupabase` ise Supabase uygulamasını döndürecek; ekran kodu değişmez.

Dikkat edilecekler:
1. `list_products` dönüş adları arka uçla karşılaştırıldı ve uyuyor (`price_moq_usd`, `price_best_usd`,
   `landed_unit_usd` null olabilir, `company_verification`). Ek sütunlar (`transit_days`, `freight_included`,
   `total_count`) modele henüz eklenmedi. `p_category` arka uçta slug ya da id kabul ediyor; uygulama id gönderiyor.
2. `CatalogRepository.productCard(id)` (sohbetteki ürün kartı/bağlam bölmesi) için `list_products`'ta ürün id süzgeci
   yok; `p_query` ile değil, ya küçük bir `product_card(p_product, p_dest_port)` RPC'si ya da `p_ids` parametresi gerekir.
3. `estimate_landed_cost`: `freight_usd` null + `freight_included` false olabilir; model ve döküm bunu karşılıyor
   ("sin tarifa de flete"). Sabit veri formülü arka uç `private.landed_calc` ile hizalandı (FCL eşiği %100 = 68 m³,
   kalem başı 2 hane yuvarlama, toplam = kalemler toplamı, LCL'de `containers` = 1).
4. `Quote.number` şemada yok (fixture `COT-0412`); istemci id'den kısa numara türetmeli ya da görünümden gelmeli.
   `Order.supplier`, `Order.quote`, `container_code` ve `ConversationSummary.counterpart` birleşik (join) alanlardır;
   Supabase sorgusunda `select('*, quote:quotes(*, quote_items(*)), order_events(*), payments(*)')` biçiminde.
   `SharedContainer.myReservedCbm` için `container_slots` (kendi satırları) ayrıca okunmalı.
5. Realtime: `watch*` yöntemleri akış döndürür; Supabase'de `postgres_changes` kanalları (messages, conversations,
   orders, order_events, payments, quotes, notifications) + ilk sorgu. Akışta önce abone olup sonra ilk değeri vermek gerekir
   (fixture'da bu yarış yaşandı).
6. Mesaj kuyruğu: `send()` önce `Outbox`'a yazar; gönderici `send_message(..., p_client_id)`; bağlantı durumu için
   `ConnectivitySource`'u Realtime soket durumu + başarısız isteklerle besleyin (paket listesinde connectivity_plus yok).
   Kuyruktaki mesaj sunucu satırı gelince `client_id` ile tekilleşir.
7. Çeviri: `requestTranslation` → web `POST /api/translate` (`Authorization: Bearer <access token>`, `API_BASE_URL`);
   503'te arayüz zaten orijinali gösterir. Bu dalgada sohbetteki karşı tarafın dili `'tr'` sabit (alıcı bakışı).
8. Oturum: `AccountRepository.current()` null ise giriş, `profiles` yoksa `complete_onboarding` ekranı gerekecek
   (bu dalgada yok).

## Bilerek ertelenenler

- Giriş/kayıt/onboarding ekranları, tedarikçi bakışı (teklif gönderme, ürün yönetimi, talebe yanıt), admin.
- Ek/görsel gönderme (yazma alanındaki ek düğmesi kaldırıldı; `attach` anahtarı ARB'de duruyor), görsel yükleme ve
  iki boyuta küçültme, Storage'dan ürün görseli (`ProductImage` yer tutucu gösteriyor; sabit veride görsel yok).
- Bildirimler, değerlendirme gönderme, konteyner slotunu iptal, siparişi iptal.
- Android uyarlanır (adaptive) simge; yalnız klasik `ic_launcher.png` üretildi.
- iOS/Android/macOS/Windows derlemesi yapılmadı (disk ve görev talimatı); Swift/C++ değişiklikleri derlenerek
  doğrulanmadı, yalnız kod olarak yazıldı.

## BRIEF'ten sapmalar

- Marka adı platform dosyalarında da var (Android label, iOS Info.plist, macOS PRODUCT_NAME, Windows pencere başlığı /
  Runner.rc): işletim sistemi bunları Dart'tan okuyamaz. Liste `brand.dart` başında.
- Logo ayrı SVG değil: uygulamada `Logo` widget'ı aynı çentik geometrisini (`notchedTagPath`) çizer; simgeler de bundan
  üretilir. SVG'yi okuyacak paket eklemedim.
- Sabit verideki navlun/kur/vergi oranları web sabit verisiyle aynı; FCL eşiği web'de %85, arka uçta ve uygulamada %100
  (web ekibine bildirilmeli).
- İkonlar Material "sharp/outlined" (pakette gömülü yazı tipi), tek yerden `lib/ui/icons.dart`.

## 7 Ara 2026 — ortak konteyner kaldırıldı

Ürün kararı: platform gönderim düzenlemiyor; firmalar gönderimi kendileri ayarlıyor.

- Silindi: `features/containers/`, `/contenedores[/:code]` rotası ve kabuk dalı (`Section.containers`; dal sırası
  kaydı), `ui/signature/container_card.dart`, `ContainerRepository` (`watchBoard`/`reserveSlot`/`cancelMySlots`),
  `releaseOrderSlot`, `SharedContainer`/`ContainerSlice`/`ContainerStatus`, `Order.containerId/containerCode`,
  `containersProvider`, Realtime `shared_containers`, önbellek `pub|u.<uid>.containers` (eski `containers.` kapsamını
  silme kalır), bildirim türü `container_closing` (eski satır artık "bilinmeyen tür": temiz metin, rota yok), hata
  eşlemeleri (`container_full`/`capacity`, `container_closed`/`closed`, `order_already_booked`,
  `container_not_found`, `invalid_port`/`invalid_cbm` ayrıntı metinleri), ürün sayfasındaki "konteynere sığar" ipucu,
  sipariş embarque kartındaki konteyner satırı, sabit verideki konteynerler.
- `container_bar.dart` → `volume_bar.dart` (`VolumeBar`): yalnız teklif formundaki "40HC'nin %x'i" hacim gösterimi.
- Gezinme: alıcıda üç kırılımda aynı 5 öge (alt çubuk = ray = yan menü; `bottomSectionsFor` kalktı). macOS "Ir"
  menüsü role göre `sectionsFor` sırası + `Section.path` (eski `_paths` tedarikçide çöküyordu).
- Pazar: "Contenedores abiertos" yerine "Solicitudes recientes" tam genişlik; sütun başına ≥ 440 dp ise 2 sütunlu
  şerit (masaüstü 2×2), darda tek sütun 3 satır (tablet), telefonda eski akış (2 satır). Giriş/kayıt yan paneli:
  konteyner kartları yerine son 4 talep.
- İndirilmiş maliyet: navlun satırının altında `bdFreightEstimate` ("Flete estimado; el envío lo coordinan comprador
  y proveedor." — web ile aynı); `bdFreightLcl` "en contenedor compartido" → "en carga consolidada (LCL)".
- ARB: 42 anahtar çıktı, 1 eklendi → 611. `containers.*.arb` parçası silindi. `authSignInLead`, `notifEmptyBody`
  konteynersiz yazıldı.
- Testler: `containers_reserve_test` silindi; K1 (TQtyStepper yerel ondalık) → `product_qty_stepper_test.dart`
  (indirilmiş maliyet hesaplayıcısı), O9 (600 dp eşiğinde detay girdisi korunur) → `messages_chat_test.dart`; O8
  `rfqs_form_test`'te zaten var. Konteyner bütünleşme testleri ve `container_board.json` silindi. Goldens yenilendi,
  `app-containers-*` silindi.

## 7 Ara 2026 — numune iste
- Ürün ekranı: `sampleAvailable` true ve bakan tedarikçi değilse "Solicitar muestra / Numune iste / Request a sample" ikincil düğmesi (`AppIcons.sample`); dar genişlikte (<520 dp) kendi satırında, geniş satırda tek sırada. Akış `_contact(sample: true)`: giriş yönlendirmesi, çift dokunuş koruması ve hata yakalama ortak.
- Taslak `/mensajes/<id>?producto=<id>&muestra=1` ile taşınır; `_Composer` ürün kartını okuyup arayüz dilinde taslağı yazı alanına koyar (otomatik gönderilmez). ARB: `productSampleRequest`, `productSampleDraft` (parça `product.*.arb`).
- Test: `test/widget/product_sample_test.dart` (7). Golden yenilendi: ürün ekranı (desktop/tablet/phone/phone-tr/phone-en).
