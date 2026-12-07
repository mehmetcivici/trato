# web — görsel ve erişilebilirlik kalite turu

Tarih: 6 Ara 2026 · Sunucu: paylaşılan dev (http://localhost:3101) · Araç: `web/scripts/shots.mjs` (puppeteer-core, gerçek Chrome).

## Nasıl bakıldı

- `shots.mjs` genişletildi: `AUDIT=1` (yatay taşma, kutudan taşan metin, mobilde 44 px altı dokunma hedefi,
  h1 sayısı / atlanan başlık düzeyi, etiketsiz alan/düğme, alt'sız görsel, yinelenen id, AA kontrast,
  alt gezinmenin sayfa sonunu örtmesi), `LANGS=es,tr`, `DPR`, `CHUNK` (uzun sayfayı okunur parçalara böler),
  sayfa başına hata yakalama, tembel görsel beklemesine 8 sn sınır, `protocolTimeout`.
- **es**: 35 ekran × 390 / 768 / 1440 (ziyaretçi 16, alıcı 11, tedarikçi 7, admin 2) — önce ve düzeltme sonrası iki tur.
- **tr**: 28 ekran × 390 / 1440 (768'de tr bakılmadı).
- Ayrıca: zil paneli (es 390/1440, tr 390), klavye akışı (giriş → ürün → hesaplayıcı → zil Esc → "Contactar" Enter →
  sohbette Enter ile gönderim). Akış çalıştı; Esc paneli kapatıp odağı zile döndürüyor. Bu sırada yerel veritabanına
  bir test mesajı yazıldı ("QA teclado: prueba de envío con Enter", Tarsus sohbeti).
- Görüntülerin çoğu okundu (pazar, ürün, vitrin, konteynerler, talepler, mesajlar liste+sohbet+teklif kartı, siparişler
  liste+ayrıntı, bildirimler, hesap, yeni talep, giriş, rehber, krediler, 404, tedarikçi ürünler/şirket/teklif formu,
  admin). Tüm genişlik×dil birleşimleri tek tek açılmadı; açılmayanlar yalnız otomatik denetimden geçti.
- Hata durumu (`error.tsx`) canlı tetiklenemedi; yalnız kod üzerinden düzeltildi.

## Düzeltilenler (önem sırasıyla)

| # | Ekran | Sorun | Dosya |
|---|---|---|---|
| 1 | Konteynerler, pazar konteyner kartı, sipariş koşulları | Rota şeridinde uzun liman adında orta kısım (`34 días`) 32 px'e sıkışıp `VEPBL` ile üst üste biniyordu | `components/trade/route-strip.tsx` |
| 2 | Sipariş ayrıntısı (mobil), teklif formu, şirket profili | Alt sabit eylem çubuğu sayfa sonunda alt bilginin son satırlarını örtüyordu; çubuk `bottom-14` iOS güvenli alanını hesaba katmıyordu | `app/globals.css` (`body:has([data-dock]) > footer`), `components/orders/order-actions.tsx`, `components/orders/quote-form.tsx`, `components/supplier/company-form.tsx`, `app/[lang]/pedidos/[id]/page.tsx` (gereksiz `pb-40` kalktı) |
| 3 | Ürün kartları (dar sütun: "Más de este proveedor", vitrin) | `/und · FOB TRMER` kart kenarında kesiliyordu; sarı etikette liman kodu "VEL…" diye kırpılıyordu | `components/trade/price-tag.tsx` (satır kırılır, kod kesilmez) |
| 4 | Teklif formu | Hidrasyon uyuşmazlığı: modül düzeyindeki kalem sayacı sunucuda istekler arasında artıyor → `label for`/`id` farklı | `components/orders/quote-form.tsx` (ilk kalem anahtarı sabit `r0`) |
| 5 | Tüm metin girdileri, arama kutuları, sohbet yazma alanı, hesaplayıcı | Klavye odağı yalnız 1 px kenarlık rengi değişimiydi (`focus:outline-none` + v4'te `outline-2` stilsiz) | `app/globals.css` (`field-focus`, `field-focus-within`), `components/ui/form.tsx`, `components/chat/thread-view.tsx`, `components/shell/app-shell.tsx`, `app/[lang]/page.tsx`, `app/[lang]/proveedor/productos/page.tsx` |
| 6 | Ürün kartı | Kart başlık bağlantısı odakta yalnız 1 px kenarlık → 2 px `sea` dış çizgi | `components/trade/product-card.tsx` |
| 7 | Tüm ekranlar (mobil) | 44 px altı dokunma hedefleri: logo, liman seçici, dil bağlantıları, zil, kategori/filtre çipleri, sayfalama, düğmeler (sm 32, md 40), girdiler (40), alt bilgi bağlantıları (14), kırıntı yolu, geri bağlantıları, rehber sekmeleri/içindekiler, veri tasarrufu anahtarı, "Liberar", "Ver traducción/original", kalem silme, ek kapatma, zil paneli eylemleri, tedarikçi alt gezinmesi, dil sekmeleri | `components/ui/button.tsx`, `components/ui/form.tsx`, `components/shell/{app-shell,logo,port-select,lang-switch,site-footer,data-saver-toggle}.tsx`, `components/notifications/{bell,list}.tsx`, `components/guide/guide-nav.tsx`, `components/trade/{chat-bubble,reserve-slot}.tsx`, `components/orders/{quote-form,order-actions,my-rfqs}.tsx`, `components/supplier/{bits,lang-tabs,company-form}.tsx`, `components/chat/thread-view.tsx`, `app/[lang]/{page,pedidos/page,solicitudes/page,admin/page,notificaciones/page,proveedores/page,proveedor/productos/page,cuenta/page}.tsx`, ayrıntı sayfalarındaki geri/kırıntı bağlantıları. Masaüstü (lg+) ölçüleri değişmedi; yerleşimi bozmamak için bazı satır içi bağlantılarda `-my/py` ile yalnız tıklama alanı büyütüldü |
| 8 | Mobil üst çubuk | 44 px denetimler 48 px çubuğa sığmıyordu → çubuk 56 px (alt gezinmeyle aynı); sohbet başlığı `top-14`, zil paneli `top-[60px]` | `components/shell/app-shell.tsx`, `app/[lang]/mensajes/[id]/page.tsx`, `components/notifications/bell.tsx` |
| 9 | Mobil girdiler | Yazı 14–15 px → iOS Safari odakta sayfayı yakınlaştırıyor; mobilde 16 px, masaüstünde eski ölçü | `components/ui/form.tsx`, arama kutuları, sohbet alanı |
| 10 | Mesajlar (masaüstü) | Sohbet açıkken iki h1 (yan sütun "Mensajes" + karşı taraf adı) → yan sütun h2; masaüstü boş durumda görünmez h1 | `components/chat/conversations.tsx`, `app/[lang]/mensajes/{layout,page}.tsx` |
| 11 | 404, ürün/vitrin/talep/sipariş/sohbet bulunamadı, hata sınırı | Sayfada h1 yoktu (başlık `<p>`) → `EmptyState`/`ErrorState`'e `titleAs` eklendi, bu durumlarda h1; 404/hata kutusu 1440'ta tam genişlikti → `max-w-2xl` | `components/ui/states.tsx`, `app/[lang]/{not-found,error}.tsx`, ilgili ayrıntı sayfaları |
| 12 | Talepler panosu | h1 → h3 atlaması → pano satırı başlığı h2 | `components/trade/rfq-row.tsx` |
| 13 | Bildirimler (sayfa + zil) | Başlık tek satırda kesiliyordu ("Pedido TRT-26-000007: …" — yeni durum görünmüyordu) → en çok iki satır | `components/notifications/item.tsx` |
| 14 | Kısa sayfalar (404, giriş, mesaj listesi) | Alt bilginin altında boş zemin şeridi → gövde sütun düzeni, alt bilgi ekran altında | `app/[lang]/layout.tsx`, `components/shell/app-shell.tsx` |
| 15 | Talepler (masaüstü) | Kategori çipleri sağ kenarda "Empac…" diye kesik → lg'de satır kırılır | `app/[lang]/solicitudes/page.tsx` |
| 16 | Pazar "Solicitudes recientes" | Satır başına düşen yetim "· Sin cotizaciones" ayıracı | `components/trade/rfq-row.tsx` |
| 17 | Sohbet balonu | Adı duruma göre değişen düğmede `aria-pressed` (ad + basılı durumu çelişiyordu) | `components/trade/chat-bubble.tsx` |
| 18 | Teklif formu (mobil) | Kalem ürün seçicisi tarayıcı varsayılan oklu yerel `select` idi → ortak `Select` | `components/orders/quote-form.tsx` |
| 19 | Bildirimler (tr) | "{n} okunmamış" sayacı `toLowerCase()` ile küçültülüyordu (Türkçe İ/I yerel duyarsız) → `toLocaleLowerCase(lang)` | `components/notifications/list.tsx` |
| 20 | Admin kuyruğu (mobil) | "Nota de verificación" etiketi satır içi kaldığı için 22 px satır aralığıyla iki satır | `components/admin/queue.tsx` |

Kontrast: iki turda da es ve tr'de AA altı metin bulunmadı. Yatay taşma: hiçbir ekranda yok (önce de yoktu).

## Doğrulama

```
BASE=http://localhost:3101 OUT=… AUDIT=1 DPR=1 CHUNK=1800 node scripts/shots.mjs <35 ekran> 390,768,1440
  → düzeltme sonrası: taşma 0, kontrast 0, h1≠1 yalnız yok, atlanan başlık yok
npm run typecheck   → ✓ Types generated successfully (tsc hatasız)
npm run lint        → ✖ 2 problems (0 errors, 2 warnings)  (uyarılar scripts/check-guide.mjs'te, bana ait değil)
npm test            → tests 212 · pass 212 · fail 0
```

Önce/sonra kanıtı: `docs/shots/web-qa-*-once.png` / `-sonra.png` (6 çift: konteyner rota şeridi, sipariş alt çubuğu,
bildirim başlıkları, ürün kartı fiyat satırı, 404, mobil üst çubuk).

## Bırakılanlar ve nedeni

- **Dil bağlantıları 40×42 px** (çerçeve dahil 44): 44'e çıkarmak üst çubuğu 390 px'te taşırıyordu.
- **Liste içi metin bağlantıları** (kart içindeki tedarikçi adı 16 px, sipariş numarası, "Ver contenedores",
  "Abrir conversación", krediler sayfasındaki kaynak bağlantıları): satır içi bağlantı; ürün/talep başlıklarında asıl
  hedef zaten tüm kart. Büyütmek yoğun listeyi seyreltir.
- **Rota şeridinde uzun liman adı** dar kartta "İstanbul (A…" diye kısalıyor (artık üst üste binmiyor); kodlar tam.
- **Mobil sohbet sayfasında alt bilgi** yazma alanının altında görünüyor (sayfa akışı); tam ekran sohbet düzeni ayrı iş.
- **404'te dev katmanı "1 Issue"**: `Route "/[lang]/[...rest]": Could not validate \`instant\`…` — yalnız dev, `notFound()`
  çağıran tümünü-yakala rotası; düzeltmesi `next.config.ts`/Next tarafında, dokunmadım.
- **`components/notifications/bell.tsx`'te `console.log("DBG …")` satırları**: başka ajanın Realtime hata ayıklaması
  olabilir; silmedim. Bitmişse kaldırılmalı.
- **Ürün kartında sarı etiket iki satıra inince** dar kartta tam genişliğe yayılıyor (kesilmekten iyi, ama ağır).

## Başka ajanın alanında görülenler (düzeltilmedi)

- `components/supplier/product-form.tsx` (tedarikçi ürün formu): mobil kaydet çubuğu `data-dock` almadı → ürün formu
  sayfasında alt bilginin son satırları çubuğun altında kalabilir. Çözüm: o kök ögeye `data-dock` eklemek
  (globals.css kuralı hazır).
- Veri/metin: ürün özelliğinde "Inducción: Sí / Evet / Yes" (özellik değeri çevrilmemiş, tohum verisi);
  konuşma listesinde sistem mesajları önizlemesiz yalnız "Aviso" yazıyor (`last_message_preview` boş).
- Veritabanı test kirliliği: aynı teklif onlarca kez ("Nueva cotización…", "Cotización retirada…" art arda) —
  tasarım sorunu sayılmadı.
