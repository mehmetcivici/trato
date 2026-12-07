# Uygulama — tedarikçi paneli (6 Ara 2026)

## Ne var
- **Ürünlerim** `/mis-productos` (`features/supplier/my_products_screen.dart`): telefonda kart listesi, tablette yoğun tablo (düzenleme pencerede/alt sayfada), masaüstünde tablo + sağda düzenleme bölmesi (seçim yokken katalog özeti). Arama (aksan duyarsız, GTİP dahil), durum süzgeci (sayılı), satırdan hızlı durum değişimi (Borrador/Publicado/Pausado), sağ tık / uzun basma menüsü, klavye (↑/↓, ⌘/Ctrl+F, Esc). Eksik fiyat / paketleme / dil uyarıları. Yeni ürün, fotoğraf, metin → web paneli bağlantısı.
- **Koşul düzenleyici** (`terms_editor.dart`, kurallar `product_rules.dart`): MOQ, termin, en çok 10 fiyat kademesi (artan miktar, azalan fiyat, ilk kademe = MOQ), kademe indirimi %, kaydedilmemiş değişiklik uyarısı (seçim değişince / kapatınca), çevrimdışı hata + "Reintentar".
- **Vitrin** `/proveedores/:slug` (`storefront_screen.dart`, oturumsuz açılır): rozet, hakkında (dil yedeği notu), kuruluş / liman / ürün sayısı / en kısa termin, aktif ürünler, değerlendirmeler. "Contactar": alıcı → konuşma, oturumsuz → `/entrar?de=…`, tedarikçide gizli. Ürün kartı / ürün sayfasındaki tedarikçi adı buraya götürür.
- **Şirket profili** `/cuenta/empresa` (`company_profile_screen.dart`, tedarikçi + alıcı): salt okunur vitrin alanları, "herkese açık değil" vergi bilgileri, doğrulama durumu + isteği. Düzenleme web panelinde.
- Bildirimler: doğrulama sonucu bildirimi artık `/cuenta/empresa`'ya gider (`notifications_screen.dart` `companyProfileRoute`).

## Veri
`CatalogAdminRepository` (`lib/data/catalog_admin_repository.dart`; Supabase: `supabase/supabase_catalog_admin.dart`, sabit veri: `fixture/fixture_catalog_admin.dart`):
`products` (+ `product_images`, `price_tiers`) okuma/güncelleme (RLS: kendi şirketi), `price_tiers` upsert + silme, `companies` + `company_private`, RPC `request_verification`, görünüm `supplier_directory`, `supplier_reviews`; vitrin ürünleri RPC `list_products(p_supplier)`, iletişim RPC `start_conversation`.

## Testler (bu koşu)
- Birim `supplier_rules_test` 10 · widget `supplier_widget_test` 4 + `notifications_widget_test` 1 yeni · golden `supplier_golden_test` 6 (+ `screens_golden_test` supplier ×3) · bütünleşme `supplier_integration_test` 1.
- Tüm paket `flutter test --timeout 120s` → `+262 ~24` (0 başarısız). Bütünleşme `--tags integration --dart-define=INTEGRATION=true` → `+24` (0 başarısız).
- Ekranlar: `docs/shots/app-supplier-{products-phone,products-tablet,products-desktop,storefront-phone,storefront-desktop,company-phone}.png`.

## Bulunan / düzeltilen hatalar
- **Widget testi askıda kalıyordu** (test hatası): `watchMyProducts().first` FakeAsync içinde beklenince `first` aboneliği iptal ediyor, sabit verinin `onCancel` geleceği kök bölgede tamamlanıyor; test gövdesi FakeAsync mikro görev döngüsünün dışına çıkıyor ve sonraki ilk `tap` sonsuza dek bekliyordu (%0 CPU, `--timeout` da kesmedi). Çözüm: `tester.runAsync`.
- Telefon testi yanlış kapsayıcıyı arıyordu (en yakın `Column` durum düğmesini içermiyor) → `TCard`. Vitrin testi adının iddia ettiğini yapmıyordu → ürün sayfasından tedarikçi adına tıklama + oturumsuz "Contactar" → giriş eklendi.
- Ürün: tabloda fiyatsız üründe "sin precios · Sin precios" tekrarı; vitrinde "~~1,5 h" çift tilde ve rozetteki üç bilginin tabloda tekrarı (kaldırıldı, `supplierFactResponse` anahtarı silindi); web paneli notunda `info_outline_sharp` glifi düz gri daire çiziyordu → `AppIcons.note` (`info_outlined`, `ui/icons.dart`'a ekleme).
- Ürün: başka şirketin ürününü güncelleme (RLS 0 satır) `update().select().maybeSingle()` → PostgREST 406 → `unknown`; artık `product_not_found` (bütünleşme testi yakaladı).

## Bilinen eksikler
- Kademe kaydı tek işlem değil (upsert + silme); arada kopma eski kademeyi bırakabilir — `save_product` RPC'si önerilir (web de aynı).
- `AppIcons.info` hesap ekranında da kullanılıyor; aynı bozuk glif orada da çizilir (hesap ajanının alanı, dokunulmadı).
- Tablette az ürünle tablo altı boş kalıyor (veri miktarı; özet kartı yalnız masaüstünde).
- Yeni ürün, fotoğraf, metin ve şirket profili düzenleme yalnız web panelinde.
