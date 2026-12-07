# app/ — çalışma kuralları (paralel ajanlar için)

Önce oku: `../docs/BRIEF.md` (§3 tasarım dili bağlayıcı), `../docs/status/backend.md` (RPC ve hata
kodları), `../docs/status/app.md` (durum). Ortam:

```
export PATH="$HOME/flutter/bin:$HOME/.orbstack/bin:$HOME/.local/bin:/opt/homebrew/bin:$PATH"
```

## Doğrulama (her teslimden önce, hepsi yeşil)

```
dart run tool/l10n_merge.dart          # ARB parçalarını birleştir (+ doğrula)
dart format -l 120 lib test tool
dart analyze                           # flutter analyze DEĞİL (yolda Türkçe karakter)
flutter test                           # birim + widget + golden (fixture, ağ yok)
flutter test --tags integration --dart-define=INTEGRATION=true   # yerel Supabase açıkken
tool/update_shots.sh                   # golden'ları yeniden üret + docs/shots'a kopyala
```
Golden değiştiyse görüntüyü **açıp bak**; taşma şeridi, Material varsayılanı, boş geniş alan yok.
iOS/Android derlemesi yok (disk). `build/` bırakma.

## Klasörler

```
lib/
  app/        kabuk (shell.dart), yönlendirici (router.dart), menü, breakpoints  ← ORTAK
  config/     brand.dart (marka adı YALNIZ burada), env.dart (--dart-define)     ← ORTAK
  core/       biçimleyici, kimlik, paylaşım                                       ← ORTAK
  data/       repositories.dart (arayüzler), supabase/, fixture/, outbox, cache  ← ORTAK
  domain/     models.dart (RPC biçimli modeller), enums.dart                      ← ORTAK
  l10n/       parts/<özellik>.<dil>.arb (KAYNAK), app_*.arb ve gen/ (ÜRETİLİR), errors.dart
  state/      providers.dart                                                      ← ORTAK
  theme/      belirteçler, yazı                                                    ← ORTAK
  ui/         tasarım sistemi + signature/ imza bileşenleri                        ← ORTAK
  features/<özellik>/   ekranlar — HER AJAN YALNIZ KENDİ KLASÖRÜNDE
test/ unit/ widget/ golden/ integration/ fixtures_json/   (dosya adı özellik önekli)
```

**Çakışmasız çalışma kuralı:** her ajan yalnız `lib/features/<özellik>/`, `lib/l10n/parts/<özellik>.*.arb`
ve `test/**/<özellik>_*_test.dart` dosyalarını yazar. ORTAK dosyalara dokunmak gerekiyorsa değişiklik
**yalnız ekleme** olsun (yeni yöntem/rota/sağlayıcı dosyanın ilgili bölümünün sonuna), var olan imzayı
değiştirme; raporda "ortak dosyada şu satırları ekledim" diye yaz. Biçimlendirme farkı yaratmamak için
yalnız kendi eklediğin satırları biçimle (`dart format` dosyanın tamamını değiştirmiyorsa sorun yok).

## Yeni depo yöntemi

1. `lib/data/repositories.dart` — ilgili arayüze yöntemi ekle (RPC adını izleyen ad, dönüş tipi
   `domain/models.dart` modeli). Canlı veri `Stream`, tek seferlik `Future`.
2. `lib/data/supabase/supabase_backend.dart` — uygula: her ağ çağrısı `_call(() => …)` içinden
   (zaman aşımı + hata kodu + bağlantı durumu). Canlı liste için `_live(on: konu, fetch, decode)`,
   önbellekli liste için `_fresh(cacheKey, fetch, decode)`. Yazmadan sonra `_touch('<konu>')`.
   Yeni Realtime tablosu gerekiyorsa `_subscribeRealtime`'a `onPostgresChanges` ekle.
3. `lib/data/fixture/fixture_backend.dart` — sabit veri uygulaması (testler ve demo bunu kullanır).
   Veri `fixture_data.dart`'ta RPC JSON biçiminde.
4. Model gerekiyorsa `domain/models.dart` — `fromJson` gerçek yanıt adlarıyla; gerçek yanıtı
   `test/fixtures_json/`'a koyup `test/unit/rpc_shapes_test.dart` benzeri bir test yaz.
5. Sağlayıcı: `lib/state/providers.dart` sonuna (`FutureProvider`/`StreamProvider[.family]`).
6. Yeni hata kodu: `lib/l10n/errors.dart` `describeError` (TEK YER) + `parts/errors.*.arb`.

## Yeni ekran / rota

1. `lib/features/<özellik>/<ad>_screen.dart`.
2. Rota: `lib/app/router.dart` — ilgili dalın `routes:` listesine (ör. tedarikçi kataloğu için
   `/mis-productos` dalına `GoRoute(path: 'nuevo')`, `GoRoute(path: ':id')`). Ana/detay gerekiyorsa
   mevcut `ShellRoute` + `MasterDetail` kalıbını kopyala (bkz. `features/orders`).
   Oturum isteyen yeni kök yol → `protectedPrefixes`.
3. Gezinme ögesi gerekiyorsa `app/shell.dart` → `Section` enum'unun SONUNA ekle (dal sırası
   `StatefulShellRoute` indeksidir; araya ekleme dalları kaydırır) ve `sectionsFor(role)`.
4. Ekran üç düzende tasarlanır (`LayoutSize.compact/medium/expanded`); masaüstü telefonun gerilmiş
   hali olmaz. Bileşenler `lib/ui/` (TButton, TField, TSelect, TSegmented, TCard, StatusLabel, …) —
   Material varsayılan bileşeni (ElevatedButton, Card, Chip, Switch) kullanma.
5. Golden: `test/golden/<özellik>_golden_test.dart`, `pumpApp(tester, form: Device.x, location: …,
   auth: AuthStart.…)` (bkz. `test/helpers.dart`), dosya adı `goldens/app-<ekran>-<boyut>.png`.

## Çeviri (ARB) — parça dosyaları

* Kaynak: `lib/l10n/parts/<özellik>.{es,tr,en}.arb` (es şablon; `@anahtar` açıklama/yer tutucu
  yalnız es dosyasında). `app_*.arb` **üretilir**, elle düzenleme.
* Anahtar adı özellik önekli: `catalogEditTitle`, `supplierQuoteSend`… (`core` öneksiz eski anahtarlar).
* Yeni özellik → yeni parça dosyası; başka özelliğin parçasına yazma. Birleştirme betiği aynı anahtar
  iki parçadaysa ya da üç dilde anahtar kümesi farklıysa hata verir.
* `dart run tool/l10n_merge.dart` → `flutter gen-l10n` (test/run zaten üretir).
* Koda gömülü arayüz metni yok; marka adı ARB'de yok (`test/unit/l10n_test.dart` denetler).
* İspanyolca Venezuela iş dili, **usted**; sayı/tarih `context.fmt` (`1.234,56`, `5 dic 2026`).

## Test kalıpları

* Birim: saf mantık, `FixtureBackend(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore())`.
* Widget: `pumpApp` + `settle`; platform geçersiz kılındığı için `try { … } finally { resetPlatform(); }`.
  Metin bulucu: RichText içindeyse `find.textContaining(…, findRichText: true)`.
* Bütünleşme (`test/integration/`, `@Tags(['integration'])`): gerçek yerel Supabase; yalnız kendi
  açtığın benzersiz kullanıcılarla yaz (demo verisine ve herkese açık panolara yazma),
  `supabase db reset` çalıştırma. HTTP için `HttpOverrides.global = null`.

## Bağlantı noktaları (sonraki ajanlar)

* **Tedarikçi kataloğu**: `features/supplier/` (şimdilik `SupplierHomeScreen`), dal `/mis-productos`.
  Ürün yazma `products`/`product_images`/`price_tiers` tablolarına doğrudan (RLS: kendi şirketi);
  görsel yükleme `catalog/<company_id>/…` + `-thumb` (≤1280 / ≤360 px) — depoya `CatalogAdminRepository`
  gibi yeni bir arayüz ekleyin (mevcutları değiştirmeyin).
* **Tedarikçi teklif/talep**: `start_conversation_from_rfq`, `send_quote` → `MessagingRepository`'e
  ekleme; `features/rfqs` tedarikçi kipinde "Cotizar" düğmesi.
* **Sipariş ilerletme (tedarikçi)**: `advance_order`, `confirm_payment`; `features/orders` içinde
  `isBuyer == false` dalı boş bırakıldı.
* Rol: `ref.watch(contextProvider).value?.role`; oturum: `authRepositoryProvider`.
