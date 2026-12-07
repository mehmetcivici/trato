# app — platform yapılandırması (macOS, iOS, Android, Windows)

Tarih: 2026-12-06. Yalnız macOS derlendi ve çalıştırıldı; iOS/Android/Windows değişiklikleri derlenmedi.

## Ad ve paket kimliği — tek yer

`app/tool/brand.xcconfig`:

```
APP_DISPLAY_NAME = Trato
APP_BUNDLE_ID = app.trato.client
```

Okuyanlar: macOS `Runner/Configs/{Debug,Release}.xcconfig` (#include → `AppInfo.xcconfig` PRODUCT_NAME /
PRODUCT_BUNDLE_IDENTIFIER, test hedefi dahil), iOS `Flutter/{Debug,Release}.xcconfig` (#include → Info.plist
`CFBundleDisplayName`/`CFBundleName`, pbxproj `PRODUCT_BUNDLE_IDENTIFIER = $(APP_BUNDLE_ID)`), Android
`app/build.gradle.kts` (satırları okur → `applicationId`, `manifestPlaceholders["appLabel"]`), Windows
`windows/CMakeLists.txt` (satırı okur → `APP_DISPLAY_NAME` tanımı → `main.cpp` pencere başlığı, `Runner.rc`).
Dart tarafı ayrı: `lib/config/brand.dart` (oradaki "ad değişirse şunlar da güncellenir" yorumu artık eski;
güncel liste bu dosya). Eski kimlik `com.trato.trato` (flutter create varsayılanı) kaldırıldı.
Sabit kalanlar (mağaza kimliği değil): Android `namespace = app.trato.client` (Kotlin paketi), iOS test hedefi
`app.trato.client.RunnerTests`, Windows ikili adı `trato.exe`.

## Platform başına

| | durum | bu turda değişen |
|---|---|---|
| macOS | derlendi + açıldı | `files.user-selected.read-only` (iki entitlements; file_picker belge seçimi için — yalnız okuma), `LSApplicationCategoryType = business`, `ITSAppUsesNonExemptEncryption = false`, ad/kimlik brand.xcconfig'ten, telif "© 2026 Trato". Önceden vardı: `network.client` (Debug+Release), pencere en küçük 900×600 / ilk 1280×800, macOS 12.0 (eklentiler ≤10.15 istiyor) |
| iOS | derlenmedi | ad/kimlik brand.xcconfig'ten, `ITSAppUsesNonExemptEncryption = false`, **yalnız Debug** ATS istisnası: derleme aşaması "Debug local http (ATS)" → `ios/scripts/debug_local_http.sh` derlenmiş Info.plist'e `NSAllowsLocalNetworking` ekler (Release/Profile'a dokunmaz; betik sahte plist üzerinde Debug/Release için sınandı). En düşük iOS 15.0 (file_picker 14.0 istiyor) |
| Android | derlenmedi | `applicationId`/`android:label` brand.xcconfig'ten, `MainActivity` → `app/trato/client`, uyarlanır simge (`mipmap-anydpi-v26`, Android 13 temalı simge için monochrome). Önceden vardı: ana manifestte `INTERNET`, cleartext yalnız `src/debug` manifestinde, minSdk `flutter.minSdkVersion` = 24 (eklentiler en çok 24 istiyor) |
| Windows | derlenmedi | pencere başlığı + Runner.rc (CompanyName/FileDescription/ProductName/telif) brand.xcconfig'ten CMake ile. Önceden vardı: en küçük 900×600 (WM_GETMINMAXINFO, DPI ölçekli), ilk 1280×800. CMake okuma kodu bu makinede cmake olmadığı için sınanamadı |

**İzinler / kullanım metinleri.** Uygulama dosyayı yalnız `FilePicker.pickFile(type: custom)` ile seçiyor
(sipariş belgeleri). Android'de SAF (`ACTION_OPEN_DOCUMENT`) → depolama/medya izni gerekmez, eklenmedi (Android 13+
fotoğraf seçici davranışı doğal). iOS'ta belge seçici + PHPicker süreç dışı çalışır; file_picker_darwin
`PHPhotoLibrary`/kamera/MPMedia API'si kullanmıyor (kaynakta arandı) → `NSPhotoLibraryUsageDescription` vb.
**gerekmiyor**, eklenmedi. İleride kamera ya da fotoğraf kitaplığına doğrudan erişim eklenirse İspanyolca metin
şart (örn. "Trato usa sus fotos solo para adjuntar imágenes de productos o documentos de pedidos.").

**Derin bağlantı şeması.** Gerekmiyor: uygulama yalnız e-posta+parola ile giriş/kayıt yapıyor (`emailRedirectTo`,
OAuth, sihirli bağlantı, parola sıfırlama yok; yerelde e-posta onayı kapalı). Arka uç `io.trato.app://login-callback`
adresini izin listesine koymuş; OAuth/sihirli bağlantı eklenince bu şema iOS/macOS `CFBundleURLTypes` ve Android
intent-filter olarak eklenmeli (supabase_flutter app_links ile kendisi yakalar).

**Simge.** Önceki simgeler logodan türetilmiş ama içine "t" harfi eklenmiş bir çeşitti; web PWA simgesiyle
(`web/public/brand/icon.svg`: yeşil zemin + sarı çentikli etiket) aynı değildi. `tool/make_icons.sh` artık doğrudan
bu SVG'den üretir (`tool/icon/render_mark.py` Pillow ile çizer → `make_icons.py` boyutlar): Android mipmap +
uyarlanır vektör, iOS AppIcon (alfasız 1024 dahil), macOS AppIcon (824 px yuvarlatılmış kare, 100 px boşluk;
Xcode `AppIcon.icns` + `Assets.car` üretti), Windows `.ico` (16–256). Eski `tool/icon/render_icon_test.dart` silindi.

## macOS derleme ve çalıştırma

`flutter build macos --debug` + run_local.sh dart-define'ları → `✓ Built build/macos/Build/Products/Debug/Trato.app`,
1 dk 9 sn, tek uyarı Flutter Assemble "Run Script" çıktı bildirmiyor (şablon, zararsız). Türkçe karakterli yol
("İşlerim") sorun çıkarmadı. Derlenen paket: kimlik `app.trato.client`, ad Trato, macOS 12.0, entitlements
sandbox + network.client + network.server (yalnız debug) + files.user-selected.read-only.

`open` ile başlatıldı; 18 sn sonra süreç ayaktaydı, `127.0.0.1:59321`'e (yerel Supabase) açık TCP bağlantısı vardı.
Günlükte çökme, sandbox reddi, ağ hatası yok; yalnız sistem gürültüsü (`com.apple.linkd.autoShortcut` App Intents
kaydı, `libCoreFSCache fopen`) — ad-hoc imzalı uygulamalarda olağan. Pencere görüntüsü: `docs/shots/app-macos-1.png`
(Pazar ekranı, gerçek yerel veri: 3 konteyner, 7 talep, 48 ürün, BCV kuru; sistem dili Türkçe, koyu tema).
Görüntüde ilk ürün kartının görseli boş (yalnız alt metin) — diğer görseller yükleniyor; veri/depoda o ürünün görseli
mi yok, yoksa yükleme mi başarısız, incelenmedi.

## Mağaza yayını için eksikler

- İmzalama: Apple ekip/sertifika (iOS + macOS, Developer ID ya da Mac App Store), Android yükleme anahtarı
  (`build.gradle.kts` release hâlâ debug anahtarıyla imzalıyor), Windows kod imzalama sertifikası (MSIX/installer yok).
- macOS Release entitlements'ta `network.client` + `files.user-selected.read-only` var; Mac App Store dışı dağıtımda
  notarization gerekir.
- Gizlilik: App Store gizlilik etiketi + Play Data safety formu (e-posta, şirket bilgisi, yüklenen belgeler),
  gizlilik politikası URL'si (web/src'de "privacidad" sayfası bulunamadı; iki mağaza da ister). Uygulama bazında `PrivacyInfo.xcprivacy` yok
  (eklentilerinkiler var; UserDefaults kullanımı shared_preferences paketinde beyan edilmiş).
- Simge: geçici logo; marka kesinleşince `web/public/brand/icon.svg` güncellenip `tool/make_icons.sh` çalıştırılır.
  iOS 18 koyu/renkli simge çeşitleri yok.
- Üretim `--dart-define`'ları (SUPABASE_URL https, anahtar, WEB_BASE_URL) ve sürüm numarası.
- iOS/Android/Windows hiç derlenmedi: Gradle'ın brand okuma kodu, CMake okuma kodu ve iOS ATS derleme aşaması
  ilk derlemede doğrulanmalı.

## Disk

`du -sh app/build` = 649 MB (`build/macos` 555 MB). 2,5 GB sınırının altında; temizlik önerisi yok.
Derleme sonrası boş alan 5,0 GB.
