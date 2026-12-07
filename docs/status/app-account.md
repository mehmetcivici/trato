# Uygulama — bildirim, hesap, favori (app-account)

Kapsam yönetici talebiyle daraltıldı (bildirim + hesap + ön plana dönüş tazeleme).

## Doğrulananlar
- `dart run tool/l10n_merge.dart --check` güncel (449 anahtar).
- Birim: 93 test yeşil (`notifications_text_test` her tür × 3 dil, eksik/yanlış yük, rotalar; `account_phone_test`; `account_image_cache_test`).
- Bütünleşme (gerçek yerel Supabase, `account_integration_test.dart`, 3/3 yeşil): yeni alıcı+tedarikçi → `send_quote` RPC → alıcıda `quote_received` Realtime ile düştü, payload'dan `/mensajes/<conv>` rotası, `unread_notifications` 1 → okundu → 0; tümünü okundu; `updateProfile` (ad/telefon/whatsapp) + `locale=tr` + `data_saver` yazıldı ve ayrı istemciyle girişte okundu.

## Sonradan doğrulananlar (lib derlenir hale gelince)
- Widget `notifications_widget_test.dart` 4/4 yeşil (rozet, Realtime düşüş, dokununca okundu, tümünü okundu, masaüstü panel + Esc, dil değişimi). Bu sırada iki hata bulundu ve düzeltildi: `markAll` döngüsel bağımlılık (Riverpod), hesap `_NavRow` color+decoration assert'i.
- Golden üretildi, açılıp bakıldı: `docs/shots/app-notifications-{phone,desktop}.png`, `app-account-{phone,tablet,desktop}.png`.
- Tüm `flutter test` sonda bitirilemedi (diğer ajanların testleri paralel koşuyor, süre aşıldı): yalnız kendi dosyalarım yeşil.

## Doğrulanmayanlar
- Şu kodlar yazıldı, bağlandı, `dart analyze`'dan geçti (benim dosyalarımda) ama testsiz/çalıştırılmadı: favoriler (kart + ürün sayfası + `/cuenta/favoritos` + yan menü), şifre değiştirme, görsel önbellek 150 MB sınırı + temizleme, çevrimdışı şeridi "bağlantı geri geldi" gösterimi, Realtime `closed` → yoklama.
- Derleme yapılmadı. Sistem/push bildirimi YOK: uygulama kapalıyken bildirim gelmez.

## Ortak dosyalara eklemeler
repositories.dart (Backend'e 3 arayüz, `account_repositories.dart` yeni), supabase_backend/fixture_backend (yöntemler + `notifications` Realtime tablosu, `_ping(offlineOnFail)`), providers.dart sonu, router.dart (`/notificaciones`, `/cuenta/favoritos`), shell.dart (zil: telefonda `HeaderExtras`, rayda/yan menüde; Favoritos satırı), pane.dart (`HeaderExtras`), app.dart (`AppHost`), market/product (favori işareti), product_card (`cornerAction`), states.dart (OfflineBanner), net_image.dart, icons.dart, env.dart (`APP_VERSION`), models.dart (`Account.whatsapp`).

## Notlar
- Doğrulama bildirimi şirket profili rotasını bekliyor: `companyProfileRoute` (`notifications_screen.dart`) null → `/cuenta`. `docs/status/app-supplier.md` çıkınca rota yazılmalı.
- Sürüm `--dart-define=APP_VERSION` ile (paket eklenmedi).

## 6 Ara 2026
### Güvenlik D4: çevrimdışı kuyruk kullanıcıya bağlandı
- `lib/data/outbox.dart` yeniden yazıldı. Kuyruk artık `outbox.v2.<uid>` anahtarında. `bindTo(owner)` sahip değiştirir, `discard(owner)` siler. Gönderim yalnız `currentOwner()` kuyruğun sahibiyse yapılır. `_generation` sayacı sürmekte olan flush/enqueue'nun yeni kullanıcıya taşmasını engeller. Eski `outbox.v1` okunmadan silinir (sahibi belirsiz).
- `SupabaseBackend`: çıkışta (ağ hatası olsa bile) kuyruk ve `u.<uid>.` önbellekleri silinir. Auth olayında kuyruk yeni kullanıcıya bağlanır. Pano önbellekleri `u.<uid>.containers` / `u.<uid>.rfqs` (oturumsuzda `pub.`) adını aldı; eski `containers.*` / `rfqs.*` silinir. Mesaj listesine yerel mesaj yalnız kuyruk sahibi bakarken eklenir. Oturumsuz `send` → `not_authenticated`. Oturumsuz `refreshContext` RPC'ye gitmez.
- `FixtureBackend` aynı sözleşmeye uyar.
- Testler: `test/unit/outbox_scope_test.dart` (10; `test/fake_supabase.dart` sahte sunucusuyla gerçek SupabaseBackend dâhil), `test/integration/outbox_scope_integration_test.dart` (yerel Supabase'te geçti).

### Favoriler
- `FavoritesNotifier`: işlem sürerken gelen sunucu kümesi artık iyimser değişikliği ezmiyor; bekletilip işlem bitince uygulanıyor. Oturum değişince eski işlemin geri alması yeni kullanıcının kümesine yazmıyor (`_epoch`).
- Favoriler ekranı: geniş pencerede sütun sayısı 1180 dp'lik içerik genişliğine göre hesaplanıyor (eskiden kartlar 186 dp'ye iniyordu). Alt başlıktaki sayı görünür kartlardan geliyor.
- Testler: `test/unit/favorites_notifier_test.dart` (6), `test/widget/favorites_widget_test.dart` (4).

### Şifre değiştirme
- Aynı şifre `weak_password` ("en az 6 karakter") olarak gösteriliyordu → yeni `same_password` kodu + `errSamePassword` (es/tr/en; errors parçası, merge 639 anahtar).
- Enter ile çift gönderim engellendi (`_busy`). Alan değişince eski hata siliniyor.
- Testler: `test/unit/account_password_test.dart` (8), `test/widget/account_password_widget_test.dart` (6).

### Golden turu (tedarikçi dışı)
- Düzeltildi + golden yenilendi: market telefon (açık/koyu) favori düğmesi yer tutucu adın üstündeydi (`ProductImage.reserveTopRight`). Sipariş masaüstü (alıcı/tedarikçi) yatay çizelgede çizgi kırıntısı (`order_timeline.dart`). Konteyner tablet ve teklif formu masaüstünde "İstanbul (Amba…" kesiliyordu (`route_strip.dart` ölçerek paylaştırıyor; teklif formunda limanlar <720 dp'de alt alta). Konteyner masaüstünde rota/çubuk 640'ta, kutular daha genişti (`ContentWidth 680`, `barMaxWidth: infinity`).
- Düzeltilmedi (not): kayıt formu "Mínimo 6 caracteres" ve `errWeakPassword` 6 karakter diyor, şifre değiştirme 8 istiyor. `docs/shots` güncellenmedi.

### Ortak dosyalara dokunuşlar
outbox.dart, supabase_backend.dart, fixture_backend.dart, providers.dart (FavoritesNotifier), errors.dart + errors parça ARB'leri, route_strip.dart, order_timeline.dart, product_card.dart, containers_screen.dart (detay genişliği), quote_form_screen.dart (liman yerleşimi), account_forms.dart, favorites_screen.dart.

### Doğrulama
- Tüm paket (bir kez): `20:28 +306 ~25 -9: Some tests failed.` 9 başarısızlığın hepsi koşu sırasında başka ajanın yazdığı yeni dosyalarda: core_time_test (3), containers_reserve_test (1, 10 dk zaman aşımı), quotes_double_submit_test (1, zaman aşımı), rfqs_form_test (4, zaman aşımı / `await`'siz `tap`). Benim test dosyalarımın hepsi geçti.
- Bütünleşme (D4 + backend + account): `00:03 +13: All tests passed!`
- `dart analyze`: 6 sorun, hiçbiri benim dosyalarımda değil: rfqs_screen.dart 2 uyarı, test/tool/tz_probe.dart 4 info (başka ajan).
- Yapılmadı: mevcut şifre doğrulaması yok (Supabase varsayılanı). `reauthentication_needed` → `unknown`. Tedarikçi klasörü taranmadı.
