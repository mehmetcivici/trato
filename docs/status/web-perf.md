# Web — düşük bant genişliği performans çalışması (6 Ara 2026)

Alan: `web/` yükleme stratejisi. Commit yok. Üretim derlemesi (`localhost:3100`) yalnız ölçüldü; yeniden derlenmedi.
Düzeltmeler geliştirme sunucusunda (`localhost:3101`) davranış olarak, bayt etkileri `.next` istemci
manifestleri üzerinden statik olarak doğrulandı. **Düzeltmelerin üretimdeki bayt/süre etkisi ölçülmedi** —
yöneticinin derlemesinden sonra `node scripts/perf.mjs` ile tekrar ölçülmeli (aşağıda "Üretimde doğrulanacaklar").

## Ölçüm yöntemi

`web/scripts/perf.mjs` (yeni): gerçek Chrome (puppeteer-core), 390×844 @2x mobil, **400 kbit/s aşağı/yukarı,
400 ms RTT, CPU 4× yavaş**. Her sayfa iki kez: ilk ziyaret (önbellek temiz) + önbellekli ikinci ziyaret.
Bayt = aktarılan (sıkıştırılmış, başlık dahil). "Önyükleme" = `load` sonrası başlayan RSC istekleri (Link prefetch
ve `router.refresh`). Hidrasyon = kabuktaki bir bağlantıya React olay özelliklerinin bağlandığı an. TBT ≈ uzun
görevlerin 50 ms üstü toplamı. `SAVE_DATA=1` → `Save-Data: on` başlığı + `trato_ds=1` çerezi. `DUMP=1` önyükleme
adreslerini döker. Makine yoğundu: süreler gürültülü (ana sayfa LCP iki koşuda 4,4 s / 6,2 s); bayt ve istek
sayıları koşular arasında birebir aynı çıktı.

Yardımcı (scratch, depoda değil): istemci parça dökümü (`*_client-reference-manifest.js` → rota başına giriş JS),
Realtime çerçeve izleyici, kontrollü Realtime testi (servis anahtarıyla bir konuşmaya no-op UPDATE).

## Ölçüm tablosu — ÖNCE (üretim derlemesi, ilk ziyaret, KB aktarılan)

| Sayfa | Toplam | HTML | JS | CSS | Görsel | Yazı tipi | İstek | Önyükleme (n / KB) | LCP ms | CLS | TBT ms | Hidrasyon ms |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `/es` pazar | 763,0 | 38,9 | 222,3 | 12,1 | 316,0 | 172,9 | 31 | 14 / 28,6 | 4 440 | 0,002 | 42 | 16 491 |
| `/es/producto/chafing-dish-9l` | 684,9 | 35,5 | 227,6 | 12,1 | 236,1 | 172,9 | 22 | 12 / 26,2 | 12 736 | 0,017 | 48 | 14 716 |
| `/es/proveedores/esenyurt-hijyen` | 481,8 | 27,8 | 222,3 | 12,1 | 46,0 | 172,9 | 20 | 15 / 30,2 | 2 740 | 0,005 | 27 | 10 453 |
| `/es/contenedores` | 437,3 | 24,6 | 225,2 | 12,1 | 1,8 | 172,9 | 17 | 9 / 21,7 | 1 756 | 0,002 | 27 | 9 519 |
| `/es/ingresar` | 436,5 | 22,3 | 226,7 | 12,1 | 1,8 | 172,9 | 17 | 17 / 90,7 | 1 724 | 0,003 | 28 | 9 523 |
| `/es/mensajes` (alıcı) | 437,1 | 25,6 | 224,0 | 12,1 | 1,8 | 172,9 | 17 | 20 / 96,7 | 1 788 | 0,003 | 28 | 9 582 |
| `/es/pedidos` (alıcı) | 452,3 | 39,5 | 225,3 | 12,1 | 1,8 | 172,9 | 18 | 15 / 32,7 | 1 980 | 0,001 | 31 | 9 795 |

İkinci ziyaret: yalnız HTML iner (23–40 KB; HTML `no-store`, statikler `immutable`), ama önyüklemeler her ziyarette
yeniden iner (12–25 istek / 25–97 KB). **`/es/pedidos` ikinci ziyaret: 99 istek / 587,8 KB önyükleme+yenileme**
(aşağıda Realtime fırtınası) ve CLS 0,334 (alt bilgi kayması).

Veri tasarrufu açık (`SAVE_DATA=1`): yalnız ürün sayfası değişiyor — görsel 236,1 → 110,3 KB, LCP 12 736 → 4 420 ms
(galeri küçük sürüme düşüyor). Diğer sayfalar baytça aynı (zaten küçük resim kullanıyorlar).

Sunucu: üretimde TTFB 2–7 ms (statik kabuk), akışın bitişi 14–73 ms (yerel Supabase; curl ×3). Yerelde darboğaz
sunucu değil, hat. Uzak veritabanında sıralı turlar önem kazanır (aşağıda).

İstemci JS dökümü (gzip, `.next` manifestinden): ortak çalışma zamanı 130,5 KB (React + Next), kabuk 11,8 KB,
**supabase-js + realtime + çerez/Buffer 67,8 KB (`04-…js`) kök düzenin giriş paketinde — anonim sayfalar dahil her
sayfada**, sayfa paketleri 0,4–10 KB. Polyfill parçası `noModule` (modern tarayıcı indirmiyor).

## En büyük darboğazlar (bulgu → kanıt)

1. **Realtime yetkisiz olay fırtınası (oturumlu her sayfa).** `phx_join` çerçevelerinde `access_token` yok: oturum
   çerezden eşzamansız okunurken kanal katılıyor, realtime-js belirteci katılım sürerken gelen kanala sonradan
   itmiyor → abonelik `anon` rolünde kalıyor. Sunucu `conversations/notifications/orders` tablolarındaki **herkesin**
   her değişikliği için `errors:["Error 401: Unauthorized"]` taşıyan boş olay yolluyor; `LiveSync`, zil ve
   `OrderLive` her birinde `router.refresh()` yapıyor → tam RSC (26–41 KB) + görünür tüm bağlantıların yeniden
   önyüklemesi (35–97 KB). Kontrollü test (üretim, `/es/mensajes`, 20 s): başkasının konuşmasına 1 no-op UPDATE +
   kendi konuşmasına 1 → **3 yetkisiz olay, 3 tam yenileme, 57 RSC isteği** (bir başka ajanın değişikliği dahil).
   Gerçek kullanımda her kullanıcı, sistemdeki her mesajda sayfasını yeniden indirir. Ayrıca sohbet ekranında boş
   `record` ile hayalet mesaj riski vardı.
2. **supabase-js her sayfanın kritik yolunda: 67,8 KB gzip** (anonim ziyaretçi Realtime kullanmadığı halde).
   Hidrasyon tüm giriş parçalarını bekliyor; 400 kbit/s'de ≈1,4 s.
3. **Yazı tipi: 172,9 KB, iki dosya da yüksek öncelikli ön yükleme** (`latin` 90 KB + `latin-ext` 86 KB). JS async
   (düşük öncelik) olduğu için ön yüklemeler hidrasyonu geciktiriyor; hidrasyon ≈ (JS+font+CSS) / hat hızı
   (≈430 KB / 50 KB/s ≈ 9 s, ölçülen 9,5 s).
4. **Gereksiz önyükleme:** alt bilgideki "Fotoğraf lisansları" bağlantısı tamamen statik `/creditos` sayfasını
   **59,7 KB** önyüklüyor (alt bilgi görünen her kısa sayfada: giriş, mesajlar…); dil bağlantıları `/tr/…` ve
   `/en/…` sayfalarını önyüklüyor (2 × ≈6 KB, her sayfada). Veri tasarrufunda da önyükleme kısılmıyordu.
5. **Görseller:** ana sayfa ilk ziyarette 16/22 görsel, 316 KB. Chrome yavaş bağlantıda tembel yükleme eşiğini
   ~2500 px'e çıkardığı için `loading="lazy"` ilk ekranın çok altını da indiriyor; ayrıca `eager={i < 4}` mobilde
   ekran dışı 2 görseli (olla, gastronorm) yüksek öncelikle ön yüklüyor. Ürün sayfası galerisi 1280 px / 151 KB
   görseli 356 px'lik alana veriyor (LCP 12,7 s); depoda ara boy yok (yalnız 360 px küçük + 1280 px tam).

Ek bulgular: Supabase Storage tohum görselleri `cache-control: max-age=3600` (tedarikçi yüklemeleri zaten 1 yıl);
`/brand/logo.svg` ve `public/` dosyaları `max-age=0` (her ziyarette koşullu istek, 400 ms RTT); ana sayfada
`listPorts` istek başına 3–4 kez ve `getDestPort` ana sorgulardan önce sırayla bekleniyordu.

## Yapılan düzeltmeler

| # | Dosya | Değişiklik | Kanıt (öncesi → sonrası) |
|---|---|---|---|
| 1 | `web/src/lib/supabase/browser.ts` | Tekil istemci: `channel().subscribe()` oturum belirteci `realtime.setAuth`'a verildikten sonra çalışır (kanal bu arada kaldırıldıysa katılmaz); `postgres_changes` geri çağrılarına `errors` taşıyan (yetkisiz) olay ulaşmaz. Tüm Realtime kullanıcıları (sohbet dahil) tek yerden düzelir. | Dev, Realtime çerçeveleri: `phx_join` artık `access_token: JWT(role=authenticated)` taşıyor. Kontrollü test: başkasının konuşmasına UPDATE → **olay yok**; kendi konuşmasına → 1 yetkili olay (`record` dolu), 1 yenileme. Üretim (önce) aynı testte 3 yetkisiz olay + 57 RSC isteği. `/es/pedidos` ve `/es/mensajes/<id>` dev'de doğrulandı. |
| 2 | `web/src/lib/supabase/browser-lazy.ts` (yeni) + `components/shell/live-sync.tsx`, `components/notifications/bell.tsx`, `components/orders/order-live.tsx` | Kabuktaki/ sipariş sayfasındaki Realtime bileşenleri istemciyi `import()` ile tembel yükler (`withBrowserClient`). Zildeki elle `setAuth` ve iki `console.log("DBG …")` kaldırıldı (artık merkezde). | Üretim (önce): `/es`, `/es/ingresar` anonim → `04-…js` 257 KB ham (GoTrueClient/RealtimeClient) iniyor. Dev (sonra): anonim `/es`, `/es/ingresar`, `/es/contenedores` → supabase içeren JS **yok**, WebSocket yok; oturumlu `/es/pedidos`, `/es/mensajes` → ayrı parça hidrasyondan sonra iner, WebSocket açılır, üç kanal (`trato-notifications`, `trato-conversations`, `orders-list`) belirteçle katılır, zil düğmesi görünür. Beklenen: her sayfanın kritik yolundan **−67,8 KB gzip**. |
| 3 | `web/src/app/fonts.ts` | `subsets: ["latin"]` — yalnız latin ön yüklenir; `latin-ext`/`vietnamese` @font-face kuralları unicode-range ile CSS'te kalır (next/font belgesi: `subsets` yalnız ön yükleneni seçer). Görünüm aynı. | Dev `Link` başlığı: 2 font → 1 font ön yüklemesi. `/es/ingresar` artık latin-ext'i hiç indirmiyor (−85,8 KB). `/es`, ürün, tedarikçi, konteyner, mesajlar, siparişler sayfaları Türkçe adlar ("İstanbul", "A.Ş.", "Ltd. Şti.") yüzünden latin-ext'i yine indiriyor ama **ilk boyamadan sonra, ön yükleme önceliği olmadan** (kritik yoldan çıktı). |
| 4 | `components/shell/site-footer.tsx` (1 öznitelik), `components/shell/lang-switch.tsx` (1 öznitelik) | `/creditos` bağlantısı ve dil bağlantılarına `prefetch={false}`. | Üretim döküm: `/es/creditos` önyüklemesi 59,7 KB, `/tr/…` + `/en/…` 11,5–13,3 KB. Beklenen: giriş sayfasında önyükleme 90,7 → ≈19 KB, mesajlarda 96,7 → ≈24 KB, ana sayfada 28,6 → ≈17 KB. **Önyükleme yalnız üretimde çalıştığı için dev'de doğrulanamadı.** |
| 5 | `web/src/lib/lean-link.tsx` (yeni) + `components/shell/nav.tsx`, `components/trade/product-card.tsx` (yalnız içe aktarma satırı) | `next/link` sarmalayıcısı: `trato_ds=1` çerezi, `navigator.connection.saveData` ya da `effectiveType` 2g/slow-2g ise (ve `prefetch` verilmemişse) önyükleme kapalı. Sunucu anlık görüntüsü "kapalı değil" → işaretleme değişmez. | Dev: veri tasarrufu çereziyle alt gezinme ve ürün kartı tıklamaları gezinmeyi yapıyor, konsol hatası yok. Önyükleme kısılması **üretimde doğrulanmadı**. |
| 6 | `web/src/lib/public-data.ts` (`listPortsCached`, `'use cache'` + `cacheLife("hours")`), `web/src/lib/request.ts` | `getDestPort()` limanları istekler arası önbellekten okur (sabit veri kipinde eskisi gibi veri katmanı). Ana sayfada ana sorgulardan önceki sıralı DB turu kalkar; kabuk + sayfa başına 2 `ports` sorgusu azalır. | Dev: `/es`, ürün sayfası 200; `trato_port=VEPBL` çerezi seçili limanı ve fiyat notunu değiştiriyor. Uzak DB'deki süre kazancı ölçülmedi (yerelde sunucu süresi zaten 14–73 ms). |
| 7 | `web/scripts/perf.mjs` (yeni) | Yukarıdaki ölçüm betiği (kayma kaynağı ve önyükleme adresi dökümü dahil). | — |

Hidrasyon için kaba hesap (ölçüm değil): kritik yoldaki bayt ≈432 KB → ≈278 KB (−67,8 JS, −85,8 font ön yüklemesi);
400 kbit/s'de hafif sayfalarda hidrasyon ≈9,5 s → ≈6,5 s beklenir.

Doğrulama komutları (son durum): `npm run typecheck` → "✓ Types generated successfully", tsc hatasız;
`npm run lint` → "✖ 2 problems (0 errors, 2 warnings)" (uyarılar `scripts/check-guide.mjs`, benim değil);
`npm test` → "ℹ tests 211 · ℹ pass 210 · ℹ fail 0 · ℹ todo 1".

## Üretimde doğrulanacaklar (yönetici derledikten sonra)

```
cd web
node scripts/perf.mjs                       # sayfa × metrik, ilk + ikinci ziyaret
SAVE_DATA=1 node scripts/perf.mjs           # veri tasarrufu
DUMP=1 node scripts/perf.mjs /es/ingresar /es/mensajes@comprador   # önyükleme adresleri: /creditos, /tr, /en olmamalı
```
Beklenen: JS ≈222 → ≈155 KB (anonim sayfalar), giriş sayfasında font 172,9 → ≈88 KB, `/es/pedidos` ikinci ziyarette
önyükleme+yenileme ≈588 KB → ≈20–35 KB (başkalarının DB değişiklikleri artık yenileme tetiklemez), veri tasarrufunda önyükleme sayısı ≈0 (gezinme
ve ürün kartı bağlantıları için). `.next` dökümünde kök düzenin `entryJSFiles` listesinde supabase parçası olmamalı.

## Yöneticinin yapması gerekenler

**Arka uç / başka alanlar**
- **Sohbet Realtime kanalı hiç kurulamıyor (önceden de):** `thread-view.tsx` `quotes` tablosunu dinliyor ama `quotes`
  `supabase_realtime` yayınında yok → sunucu tüm kanalı "Unable to subscribe to changes with given parameters" ile
  reddediyor (üretim ve dev'de görüldü). Yeni mesajlar şu an yalnız `LiveSync`'in `router.refresh()`'i ile geliyor.
  Çözüm: `quotes`'u yayına ekleyen göç (arka uç) ya da thread-view'den `quotes` dinleyicisini çıkarmak.
- Tohum yükleyici (`seed/load.mjs`): Storage yüklemesinde `cacheControl: "31536000"` (yollar benzersiz; şimdi 3600).
- Ara görsel boyu (≈720 px, `-md.jpg`): yükleme hattı (BRIEF §2.2, tedarikçi görsel yöneticisi + tohum) üçüncü boyu
  üretirse `ProductImage` `srcset="… 360w, …-md 720w, … 1280w"` + `sizes` ile galeride ≈%40–60 daha az bayt
  (390 px @2x için 1280 px gereksiz; ürün sayfası LCP'si). Yerel Supabase'de görsel dönüştürme (`/render/image`) kapalı (404).
- Kalıcı küçük Türkçe yazı tipi alt kümesi: latin-ext (86 KB) yalnız ğ Ğ ş Ş İ için iniyor. `next/font/local` ile latin +
  bu 5 harfi içeren tek dosya (fonttools `pyftsubset`; makinede brotli modülü yok, woff2 yazılamadı) çoğu sayfada
  ≈80 KB kazandırır. Görünüm aynı kalır ama yeni yazı tipi dosyası + üretim doğrulaması ister.

**Sayfa JSX'i (sayfa sahipleri)**
- Ürün sayfası: `generateMetadata` `getProduct(slug)` + `listPorts()` sırayla, sayfa da `getProduct(slug, dest)` →
  istek başına iki `product_detail` RPC'si ve iki sıralı tur. `getDestPort` artık önbellekli; `getProduct`'ı ilk
  `Promise.all`'a almak ve metadata ile paylaşmak (React `cache`) bir turu ve bir RPC'yi kaldırır.
- `listPorts`, `listCategories` (tüm aktif ürünlerin `category_id`'sini her istekte tarıyor), `getFxRate` halka açık
  veriler: `data/supabase/source.ts` bunları `lib/public-data.ts` tarzı çerezsiz `'use cache'` sürümlere devretmeli
  (ortak dosya; "yalnız ekleme" kuralı nedeniyle dokunmadım).
- Ana sayfa `eager={i < 4}`: mobilde (2 sütun) ilk satır 2 kart; diğer 2 eager görsel ekran dışında yüksek öncelikle ön
  yükleniyor. Mobil/masaüstü ayrımı için ya `i < 2` ya da CSS ile sütun sayısına göre karar.
- Kategori çipleri, sayfalama ve konteyner kartı bağlantıları da `@/lib/lean-link`'e geçebilir (yalnız içe aktarma satırı).
- CLS 0,334 (ikinci ziyaret, `/es/pedidos`, `/es/proveedores/…` veri tasarrufu): kaynak `FOOTER`; kısa Suspense iskeleti
  yerine gelen içerik alt bilgiyi itiyor. Ana içerik iskeletlerine gerçekçi `min-h` verilmeli.

**`next.config.ts` önerileri (dokunmadım)**
- `public/` statikleri için `headers()`'a önbellek: `/brand/:path*`, `/icons/:path*` → `Cache-Control: public,
  max-age=604800, stale-while-revalidate=86400` (şimdi `max-age=0`: her ziyarette 400 ms'lik koşullu istek).
- Üretimde ters vekilde brotli: ortak JS+CSS gzip 153,7 KB → brotli-11 131,4 KB (−%15); ana sayfa HTML gzip 29,8 →
  brotli 17,6 KB (tek parça sıkıştırma hesabı; akışta gzip 39 KB çıkıyor).
- `experimental.inlineCss`: **önermiyorum** — CSS 12 KB gz; belge "ilk yükte stiller HTML'de iki kez (style + RSC)"
  diyor ve HTML `no-store`, yani dönen kullanıcı her sayfada tekrar öder. B2B kullanıcıları dönen ziyaretçi.

## Bilinçli bırakılanlar

- `ProductImage` (`components/trade/product-image.tsx`) değiştirilmedi: tek ara boy olmadan `srcset` 390 px @2x'te
  yine 1280'i seçer (kazanç yok); `width/height` öznitelikleri gerçek oranla uyuşmasa da sınıflar `aspect-*` +
  `object-cover` verdiği için CLS yok (ölçülen ≤0,017 ilk ziyarette).
- Kart görsellerinde `fetchPriority="high"`'ı kaldırmak hidrasyonu öne çeker ama LCP'yi geciktirir; sayfa düzeyi `eager`
  kararı düzeltilmeden dokunulmadı.
- 3G (`effectiveType: "3g"`) bağlantıda önyükleme kısılmıyor: düzeltmelerden sonra rota kabuğu önyüklemesi 1–2,6 KB;
  tıklamada anında açılmanın değeri baytından büyük. Yalnız veri tasarrufu ve 2G'de kapalı.
- `Save-Data` dışında ağ ipucuyla (ECT istemci ipucu) otomatik küçük görsel: `Accept-CH` başlığı (next.config) ve
  ürün kararı ister; öneri olarak bırakıldı.
- `thread-view.tsx` (sohbet) hâlâ `browserClient`'ı statik içe aktarıyor → sohbet sayfasının giriş paketinde supabase
  var. Bu sayfada Realtime zaten gerekli; Realtime düzeltmesi (1) merkezde olduğu için ona da uygulanıyor.
- Ön yükleme önbelleği sayfa yeniden yüklenince sıfırlanıyor (Next davranışı); ikinci ziyaretteki önyüklemeler bu yüzden
  tekrar iniyor — düzeltmeler toplamını küçülttü, mekanizmaya dokunulmadı.
