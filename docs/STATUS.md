# Durum — 7 Ara 2026

Ayrıntılı ajan raporları `docs/status/*.md`, bağımsız incelemeler `docs/status/reviews/*.md`,
araştırma `docs/research/*.md` altında. Bu dosya kaldığımız yerin özeti.

## Kararlar (kullanıcı)

Türk tedarikçi → Venezuelalı alıcı · Next.js web + Flutter uygulama · teklif + mesajlaşma +
sipariş takibi (ödeme platform dışı) · çalışma adı "Trato".

**7 Ara 2026:** ortak konteyner özelliği üründen çıkarıldı ("konteyner işi bizimle alakalı değil;
firmalar kendi gönderimlerini kendi sağlayacak"). Platform gönderim düzenlemez. İndirilmiş maliyet
hesaplayıcısı kaldı; navlun yalnız tahmindir ve arayüzde öyle yazar. Aynı gün: ürün fotoğrafları
sunum için stüdyo kalitesine çekiliyor; iyi fotoğrafı bulunamayan ürün başka ürünle değiştirilebilir.

## Yeniden başlatma

```
export PATH="$HOME/flutter/bin:$HOME/.orbstack/bin:$HOME/.local/bin:/opt/homebrew/bin:$PATH"
orb start && cd ~/Desktop/İşlerim/trato && supabase start      # API 59321
cd web && PORT=3100 npm run dev                                 # http://localhost:3100/es
cd app && tool/run_local.sh -d macos                            # masaüstü uygulama
```
Demo (şifre `Trato2026!`, yalnız yerel ve yalnız geliştirme kipinde gösterilir):
comprador@trato.test · proveedor@trato.test · admin@trato.test.
Tümünü doğrula: `tool/check.sh` (db reset + pgTAP + tohum + tipler), sonra `web/` içinde
`npm run build && npx next start -p 3100` ve `node scripts/{e2e,e2e-supplier,e2e-orders,e2e-account,check-guide,check-csp}.mjs`.
E2E betikleri temiz veritabanı bekler (art arda koşmadan önce `tool/check.sh`).

## Canlı kurulum (7 Ara 2026)

- **Site:** https://trato-omega-dun.vercel.app (Vercel, takım `trato5`, proje `trato`, kök klasör `web`).
  Yayın: depo kökünden `npx vercel deploy --prod --scope trato5` (`.vercelignore` kök çapalı olmalı).
- **Veritabanı:** Supabase bulut projesi `trato` (`euplrmghvlqtaorousmq`, us-east-1, La Turca Trade
  organizasyonu). Şema: `supabase db push --include-seed`; katalog: `seed/load.mjs` (bulut adresi +
  `SEED_PASSWORD` ile); ayarlar: `supabase config push` (`config.toml` → `[remotes.production]`).
- **Gizli değerler** yalnız bu makinede `supabase/.env.cloud` içinde (DB şifresi, demo hesap şifresi,
  anahtarlar, CRON_SECRET) ve Vercel ortam değişkenlerinde; depoda yok. Canlıdaki demo hesaplar depodaki
  yerel şifreyle açılmaz.
- **Doğrulama:** `BASE=… EMAIL=… PASSWORD=… node web/scripts/check-live.mjs` (salt-okunur duman testi).
- **Eksikler:** kayıt e-posta onaysız açık (sunum için); çeviri kapalı (`ANTHROPIC_API_KEY` yok); BCV kuru
  kendiliğinden güncellenmiyor (`POST /api/fx/refresh` için zamanlayıcı kurulmadı); Vercel–GitHub bağlantısı
  yok (her yayın elle); özel alan adı yok.

## 7 Ara'da yapılanlar

- **Ortak konteyner kaldırıldı** (migration 20261207000001; web `/contenedores`, sipariş paneli, rehber,
  sözlükler; Flutter ekranı, rotalar, bildirim). Ana sayfa/pazar ekranı yeniden dengelendi; hacim çubuğu
  yalnız teklif formunda "40HC'nin %x'i" için kaldı (`VolumeBar`).
- **Ürün fotoğrafları**: Pixabay + Unsplash resmi API'leri (`seed/pixabay.mjs`, `seed/unsplash.mjs`;
  anahtarlar `seed/.env`, depoya girmez), kontak baskı `seed/sheet.py`, 4:3 kadraj `seed/fit.py`.

## 6 Ara'da yapılanlar

- **Yönetici son denetimi yapıldı**: temiz `db reset`, pgTAP, ilk üretim derlemesi, tüm e2e paketleri.
- **Güvenlik incelemesi** (`status/security.md`): kritik yok. Kapatılanlar: çeviri ucunda metin sınırı +
  başarısızlık önbelleği, kullanıcı metinlerine DB uzunluk kısıtları, kimlik alanı değişince doğrulama
  rozetinin düşmesi, SVG yükleme, güvenlik başlıkları + nonce'suz CSP, açık yönlendirme, demo şifresinin
  üretim paketinden çıkarılması, `/design` üretimde 404, Flutter'da çıkışta kalan yerel veri.
- **Arka uç** (migration 20261206000001–4): `save_product` (atomik ürün kaydı), `resolve_duty`, yetim görsel
  temizliği, `payments` + `quotes` Realtime, eşzamanlılık düzeltmeleri (mesajlaşmada deadlock, delinebilen
  hız sınırı, sayaç kayıpları, konteyner/iptal kilit sırası), kiracılar arası 146 olumsuz test,
  `landed_calc` konteyner sınırı sıçraması (FCL + artan LCL), kademe seçimi, FOB'da navlun reddi, ödeme
  tutarı sınırı, tek bildirim, RLS/dizin başarımı, iş saat dilimi America/Caracas.
- **Web**: dil turu (es/tr/en 1217 anahtar), görsel + erişilebilirlik turu (35 ekran × 3 genişlik), hız
  düzeltmeleri (Realtime belirteçli bağlantı, tembel supabase-js, yazı tipi, önyükleme kısma), 33 kod
  inceleme bulgusu (1000 satır sınırı, ortak sayı ayrıştırma, form değerlerinin korunması, ağ hatası
  koruması, kur eşiği, 404'ler, `global-error`), WhatsApp ile teklif/konteyner paylaşımı, canlı konteyner
  doluluğu, `COT-` teklif numarası, birim testleri 53 → 299.
- **Flutter**: tedarikçi testleri tamamlandı, 28 kod inceleme bulgusu (yerel ayara duyarlı sayı
  ayrıştırma, çift gönderim, yerel saat, kuyruk kalıcılığı), favoriler/şifre değiştirme testleri,
  platform yapılandırması (ad + paket kimliği `app/tool/brand.xcconfig`), **macOS'ta ilk kez derlendi ve
  çalıştı** (`docs/shots/app-macos-1.png`).
- **Araştırma**: Decreto 5.198 doğrulandı ama ekleri okunamadı → oranlar değişmedi; IVA %16 geçerli;
  Türkiye–Venezuela TDA yürürlükte (tercih hesaba katılmıyor). Pazar/karar notu: `research/pazar-ve-kararlar.md`.
- **Tohum**: 48 üründen 47'si görselli (`mesa-trabajo-inox` görselsiz).

## Yarım kalan / sıradaki işler

1. **Flutter eşlik eksikleri** (`reviews/brief-conformance.md` P1): uygulamadan ürün oluşturma + görsel
   yükleme, şirket profili düzenleme, alıcının "taleplerim ve gelen teklifler" görünümü, uygulamada
   açılan talebin çevirisi, admin kuyruğu, teklifi WhatsApp ile paylaşma.
2. **Flutter metin + erişilebilirlik bulguları uygulanmadı** (`reviews/app-l10n.md`, `reviews/app-a11y.md`):
   web ile terim birliği, miktar kutusu düğme etiketleri, AA altı gri/kırmızı/yeşil metin tonları, canlı
   bölgeler, 44 dp altı hedefler. Metin değişikliği golden'ları yeniler.
3. iOS / Android / Windows hiç derlenmedi (yapılandırma hazır; ilk derlemede Gradle/CMake ad okuma ve iOS
   debug http aşaması doğrulanmalı).
4. Çeviri gerçek API ile sınanmadı (`ANTHROPIC_API_KEY` yok).
5. Web ilk yükleme yavaş ağda hâlâ ağır (400 kbit/s benzetimi, `node scripts/perf.mjs`): pazar 756 KB /
   15,5 sn (önce 763 KB / 16,5 sn), giriş 298 KB / 6,5 sn (önce 437 KB / 9,5 sn); ikinci ziyaret ~40 KB
   (siparişlerde önce 588 KB). Kalan yük: ana sayfa görselleri 364 KB, yazı tipi 174 KB. Tam (nonce'lu) CSP yok.
6. Yetim görsel temizliği yalnız `storage.objects` satırını siliyor; dosya baytı için Storage API işi gerek.
7. `supabase/config.toml` en az şifre 8 yapıldı; `supabase stop && supabase start` ile yürürlüğe girer.
8. `git commit` hiç yapılmadı.

## Kullanıcıdan beklenen kararlar

Öneriler ve kaynaklar `research/pazar-ve-kararlar.md` içinde; teknik ayrıntı `reviews/sql-logic.md`
"ürün kararı gerekli" bölümünde.

- Ücret/komisyon modeli · kalıcı marka adı ("Trato" başka kullanımlarla çakışıyor) · buluta taşıma.
- Ödeme: peşinat oranı ve "ödeme onaylandı" eşiği (şu an 0,01 USD yeter) · ödeme sonrası iptal/iade.
- Güven: doğrulama ölçütü · sahte hesaplarla değerlendirme üretimine karşı önlem · alıcı telefonunun
  tedarikçiye ne zaman görüneceği (şu an teklifle yanıt veren herkese).
- Hesap: e-posta onayı (yerelde kapalı) · teklif/ödeme geçmişi olan hesabın silinmesi.
- Sigorta matrahı (şu an %0,5 × mal+navlun) · navlun vekil değeri (40HC 7.300 USD; gerçek teklif gerekli) ·
  LCL asgari navlun · 20DC kullanımı (yalnız tahmin için).

## Ortam notları

- Disk çok dar. 6 Ara'da yük testi + derlemelerle 1,1 GB'a düştü. Yer açmak için: `web/.next-dev`,
  `app/build/macos`, Postgres'te `vacuum full` + `checkpoint` (supabase_admin). 50 bin+ satırlık yük testi yapma.
- Tarayıcı testlerinde `localhost` kullan; e2e betiklerinde tarayıcı önbelleği kapalı (üretim derlemesinde
  önbellekten gelen RSC önyüklemelerini puppeteer "bitmedi" sayıyor, `networkidle0` gelmiyor).
- `db reset` şirket kimliklerini yeniden üretir; `web/.next` içindeki önbellek eski kimlikli görsel
  adreslerini saklar (görseller 400 döner). Sıfırlamadan sonra `rm -rf web/.next` ve yeniden derle.
- `e2e-account` konteyner bildirimi için `run_maintenance`'i kendisi çağırır (saatlik cron'u beklemez).
- `"use server"` dosyalarından yalnız async fonksiyon dışa aktarılır.
- Widget testinde akışı `.first` ile okumak sonraki `tap`'i askıda bırakır → `tester.runAsync`.
- Çok ajanla çalışırken: paylaşılan dev sunucusu `NEXT_DIST_DIR=.next-dev PORT=3101`, üretim 3100;
  ajanlara `db reset`/`build` yasak, migration `supabase migration up --local`.
