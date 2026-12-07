# BRIEF uygunluk denetimi (salt okunur)

Tarih: 6 Ara 2026, ~21:30–22:00 (+03). Kaynak: `docs/BRIEF.md` (181 satır). Yöntem: migration'lar, `web/src`,
`app/lib` dosya okuma + grep; `http://localhost:3100` üretim derlemesine GET. Derleme/test çalıştırılmadı.

**Önemli uyarılar**
- Denetim sırasında dosyalar başka ajanlarca değişiyordu (ör. `web/src/data/supabase/supplier.ts` 21:32'de
  doğrudan tablo yazımından `save_product`/`resolve_duty` RPC'lerine geçti). Bu rapor o anın görüntüsüdür.
- 3100'deki üretim derlemesi (`.next/BUILD_ID` 21:20) bu değişikliklerden ESKİDİR; sunucudan okunan davranış
  kaynak koddaki son hali yansıtmayabilir.
- Hücre etiketleri: **VAR** (kod açılıp görüldü, kanıt yanında), **KISMİ** (eksik yanı yazılı), **YOK**,
  **KD** (kapsam dışı / o katmanı ilgilendirmez), **?** (bu denetimde kodu açılmadı — VAR sayılmadı).

## 1. Gereksinim dökümü + izlenebilirlik matrisi

### 1.1 Ürün, hesaplar (§1)

| # | Gereksinim | Arka uç | Web | Flutter |
|---|---|---|---|---|
| R1 | Tek koridor TR→VE; varış limanı yalnız VE (destination) | VAR `ports.role`, `list_products` 014:228 invalid_port | VAR `source.ts:121` ports+role, hesaplayıcı liman listesi | VAR `product_screen.dart:490` yalnız `!isOrigin` |
| R2 | Hesap türleri buyer/supplier/admin; onboarding yalnız buyer/supplier | VAR `complete_onboarding` 006:30 | VAR `/registro/completar` → `source.ts:107` | VAR `/registro/empresa` → `supabase_backend.dart:491` |
| R3 | Kullanıcı başına tek şirket | VAR `schema.sql:96` `owner_id unique` | KD | KD |
| R4 | Admin: doğrulama kuyruğu ve kararı | VAR `admin_set_verification` 015:43, `admin_overview` 015:108, `admin_verification_queue` 015:84 | VAR `/[lang]/admin` + `account.ts:158,217` | YOK (admin ekranı/RPC çağrısı yok) |
| R5 | Şirket doğrulama isteği | VAR `request_verification` 015:12 | VAR `account.ts:212`, `supplier.ts` (empresa formu) | VAR `supabase_catalog_admin.dart` `requestVerification` (yalnız tedarikçi profil ekranı) |

### 1.2 İmza özellik 1 — Puesto en Venezuela

| # | Gereksinim | Arka uç | Web | Flutter |
|---|---|---|---|---|
| R6 | Her ürün kartında FOB + MOQ için indirilmiş birim maliyet | VAR `list_products.landed_unit_usd` 014:292 | VAR `product-card.tsx` → `PriceTag` | VAR `ui/signature/product_card.dart` → `PriceTag` |
| R7 | Varış limanı seçimi (La Guaira/Puerto Cabello/Maracaibo) | VAR `p_dest_port` (list/estimate/detail) | VAR `port-select.tsx` (çerez) + hesaplayıcı `landed-calculator.tsx:89` | VAR ayar `settingsProvider.destPort` + hesaplayıcı `TSegmented` `product_screen.dart:513` |
| R8 | Kalemler: navlun (m³) + sigorta + vergi (GTİP faslı) + hizmet bedeli + IVA | VAR `private.landed_calc` 005:19, `private.duty_resolve` 012:49 (hs öneki→fasıl→%15) | VAR `landed-cost.tsx` döküm | VAR `landed_cost_breakdown.dart` |
| R9 | USD + BCV kuruyla Bs. | VAR `total_ves/per_unit_ves` 012:182 | VAR `landed-cost.tsx:109,121` | VAR `landed_cost_breakdown.dart:10` (Bs. satırı) |
| R10 | "Tahmini" her yerde yazılı | KD | VAR `dict/es/common.ts:60,68`, `market.ts:84` | VAR `app_es.arb` `estimated`, `bdNote` |
| R11 | Hesap tek yerde (`estimate_landed_cost`); istemci formül kopyalamaz | VAR | KISMİ: `data/fixtures/landed.ts` formülü kopyalıyor (FCL eşiği %85, arka uç %100 → farklı sonuç) ve herkese açık `/design` sayfası (`app/design/page.tsx:14` `estimate`) üretimde bunu kullanıyor; m³ navlunu istemcide bölünüyor `container-card.tsx:44` | KISMİ: `data/fixture/landed_cost.dart` kopya (SUPABASE_URL yoksa demo kipinde devrede); `models.dart:744` `usdPerCbm`, `containers_screen.dart:287` m³×$/m³ istemcide |
| R12 | Hesaplayıcı girdileri: miktar + liman; MOQ altı davranışı | VAR `below_moq` alanı | VAR (MOQ altı → MOQ ile hesap + uyarı, `landed-calculator.tsx:51`) | VAR (stepper `min: moq`, MOQ altına inilemiyor `product_screen.dart:164,504`) — davranış farkı bkz. §3 |

### 1.3 İmza özellik 2 — Contenedor compartido

| # | Gereksinim | Arka uç | Web | Flutter |
|---|---|---|---|---|
| R13 | Açık konteynerler: rota, doluluk, son yükleme, ETD/ETA, katılımcı | VAR `container_board` 014:315 (dilimler, `days_to_cutoff`) | VAR `/contenedores`, `container-card.tsx:70` | VAR `/contenedores[/:code]`, `container_card.dart:88` |
| R14 | Alıcı m³ ayırtır; kapasite satır kilidiyle | VAR `reserve_container_slot` 007:354 (`for update` :370) | VAR `reserve-slot.tsx:95` | VAR `containers_screen.dart:153` |
| R15 | Ayırma **siparişe bağlı** (p_order) | VAR 007:378 | VAR `orders/container-panel.tsx` (`bindContainerAction`) | YOK: depo `reserveSlot(orderId)`/`releaseOrderSlot` var, hiçbir ekran çağırmıyor |
| R16 | Pay iptali (`cancel_container_slot`) | VAR 007:409 | VAR pay bazında `reserve-slot.tsx:42`, siparişten `container-panel.tsx:57` | KISMİ: `cancelMySlots` konteynerdeki TÜM paylarını (siparişe bağlılar dahil) iptal eder `supabase_backend.dart:614` |
| R17 | Navlun m³ payına göre bölünür (gösterim) | VAR `freight_per_cbm_usd` 008:51 | KISMİ: görünüm alanı yerine istemcide `freight_usd/capacity_cbm` (`container-card.tsx:44` usd0 yuvarlama, sayfa :198 usd) | KISMİ: istemcide `freightUsd/capacityCbm` |
| R18 | Realtime `shared_containers` | VAR 009:54 | YOK: abonelik yok (yalnız sayfa yenileme) | VAR `supabase_backend.dart:326` |

### 1.4 İmza özellik 3 — Çevirili mesajlaşma

| # | Gereksinim | Arka uç | Web | Flutter |
|---|---|---|---|---|
| R19 | Her mesaj karşı dilde saklanır (`messages.translations`) | VAR şema + `messages_translations_sync` 014:96 | VAR `POST /api/translate` `app/api/translate/route.ts` (service role yazar) | KD (web ucunu kullanır) |
| R20 | Gönderim sonrası çeviri istenir | KD | VAR `thread-view.tsx:35` | VAR `supabase_backend.dart:750` |
| R21 | Orijinal bir dokunuşla | KD | VAR `chat-bubble.tsx:114-125` | VAR `chat_bubble.dart:79-82,149` (+ "yeniden dene") |
| R22 | 503 → orijinal gösterilir, sahte çeviri yok | KD | VAR route 503 `translation_unavailable` | VAR `supabase_backend.dart:852-857` |
| R23 | Talep (RFQ) çevirisi `{rfq_id}` | KD | VAR `translate-trigger.tsx:11` (oluşturma + detay) | KISMİ: yalnız mevcut çeviriyi gösterir `rfqs_screen.dart:187`; uygulamada açılan talep için çeviri hiç istenmez |
| R24 | Sohbet ekleri (`chat` kovası, `p_attachment_path/meta`) | VAR `send_message` 006:196 + `chat_insert` politikası | YOK: `thread-view.tsx:393` hep `null` | YOK: yükleme yok |

### 1.5 İmza özellik 4 — Sohbet içi teklif → sipariş

| # | Gereksinim | Arka uç | Web | Flutter |
|---|---|---|---|---|
| R25 | Tedarikçi sohbetten teklif: kalemler, incoterm, liman, termin, geçerlilik, ödeme şartı, not, navlun, rfq | VAR `send_quote` 007:7 | VAR `/mensajes/[id]/cotizar`, `quote-form.tsx` | VAR `/mensajes/:id/cotizar`, `quote_form_model.dart:357` |
| R26 | Kabul → sipariş + olay + sistem mesajı + bildirim; ret → null | VAR 007:120-165 + `quotes_notify` tetikleyici | VAR `source.ts:352` | VAR `supabase_backend.dart:830` |
| R27 | Kabul düğmesi kartın içinde | KD | VAR `quote-card.tsx:150` (`actions`) | VAR `quote_card.dart:14,49` |
| R28 | Geri çekme (yalnız `sent`) | VAR 007:167 | VAR `withdraw-quote.tsx`, `orders.ts:158` | VAR `messages_screen.dart:455` |
| R29 | Sipariş çizelgesi iki tarafa açık | VAR RLS + `order_events` | VAR `/pedidos/[id]` | VAR `/pedidos/:id` |
| R30 | Sipariş geçişleri (rol bazlı; ödeme durumları yalnız ödeme RPC'leriyle) | VAR `advance_order` 007:227-236 | VAR `order-actions.tsx` + `flow.ts` | VAR `order_actions.dart:27-100` |
| R31 | Proforma belgesi (`docs` kovası) zorunlu; yükleme bilgisi (gemi + BL) | VAR ek yolu denetimi 007:241 | VAR `order-actions.tsx:100,108` | VAR `order_actions.dart:441-442` |

### 1.6 İmza özellik 5 — Solicitudes

| # | Gereksinim | Arka uç | Web | Flutter |
|---|---|---|---|---|
| R32 | Alıcı talep yazar | VAR `rfqs_insert` 004:152 | VAR `/solicitudes/nueva` (kategori, birim, liman, hedef fiyat, tarih) | KISMİ: form var ama kategori ve `needed_by` alanı yok `rfqs_screen.dart:361-369` |
| R33 | Tedarikçi talebe teklif (`start_conversation_from_rfq` + `kind='rfq'`) | VAR 013:111 (yalnız açık talep) | VAR `orders.ts:163-170` | VAR `supabase_backend.dart:920-944` |
| R34 | Soğuk mesaj yasağı | VAR `start_conversation` 013:88 `require_company('buyer')` | VAR "Contactar" tedarikçiye gizli `producto/[slug]/page.tsx:100` | KISMİ: "Contactar" her role görünür `product_screen.dart:705`; sunucu reddeder (hata mesajı) |
| R35 | `rfq_board`: alıcı kimliği yok, eyalet + doğrulanmış | VAR 008:29-44 | VAR okur | VAR okur |
| R36 | Alıcının kendi talepleri + gelen teklifler | KD | VAR `components/orders/my-rfqs.tsx`, `/solicitudes/[id]` | YOK: `myRfqsProvider` (`providers.dart:418`) hiçbir ekranda kullanılmıyor |

### 1.7 İmza özellik 6 — Ödeme kaydı

| # | Gereksinim | Arka uç | Web | Flutter |
|---|---|---|---|---|
| R37 | Yöntemler Zelle/USDT/havale/nakit USD | VAR `payment_method` enum + `reference_data` | VAR | VAR |
| R38 | Alıcı dekont yükler + `report_payment` | VAR 007:266 | VAR `order-actions.tsx:149,402` | VAR `doc_picker.dart`, `order_actions.dart:573` |
| R39 | Tedarikçi onaylar (`confirm_payment`) | VAR 007:311 | VAR `orders.ts:346` | VAR `order_actions.dart:198` |
| R40 | `payments` canlı (ek ödeme) | VAR `20261206000002:450` | VAR `order-live.tsx:30` | YOK: `payments` aboneliği yok (`supabase_backend.dart:323-370`) |

### 1.8 İmza özellik 7 — Düşük bant

| # | Gereksinim | Arka uç | Web | Flutter |
|---|---|---|---|---|
| R41 | Web: sunucu tarafı render | KD | VAR (App Router sunucu bileşenleri; JS'siz hesaplayıcı ilk değeri) | KD |
| R42 | Web: küçük JS | KD | KISMİ: `/es` anonim 11 parça, **~255 KB gzip JS** (en büyük 72 + 69 + 46 KB); RSC yükünde tüm sözlükler | KD |
| R43 | `data_saver` → küçük görsel | VAR `profiles.data_saver` | VAR `product-image.tsx:45` | VAR `product_screen.dart:765` (galeri; listeler zaten küçük) |
| R44 | Uygulama: mesaj çevrimdışı kuyruğu, `client_id` tekil | VAR `send_message` idempotent | VAR (ek) `chat/outbox.ts` | VAR `data/outbox.dart`, `supabase_backend.dart:732-778` |
| R45 | Uygulama: listeler önbellekten açılır | KD | KD | VAR `json_cache.dart`, `_fresh/_live` `supabase_backend.dart:210-307` |

### 1.9 İmza özellik 8–9 — WhatsApp, güven

| # | Gereksinim | Arka uç | Web | Flutter |
|---|---|---|---|---|
| R46 | Ürün `wa.me` paylaşımı | KD | VAR `producto/[slug]/page.tsx:257` | VAR `core/share.dart:8`, `product_screen.dart:100` |
| R47 | Teklif `wa.me` paylaşımı | KD | YOK | YOK |
| R48 | Konteyner `wa.me` paylaşımı | KD | YOK | VAR `containers_screen.dart:334` |
| R49 | Doğrulanmış tedarikçi rozeti | VAR `companies.verification` | VAR `supplier-badge.tsx` | VAR `supplier_badge.dart` |
| R50 | Ortalama yanıt süresi | VAR `recalc_response_minutes` 003:183 | VAR `supplier-badge.tsx` | VAR `supplier_badge.dart:122` |
| R51 | Değerlendirme yalnız teslim edilmiş siparişten | VAR `submit_review` 007:449 | VAR form + vitrin `supplier_reviews` | VAR form `order_actions.dart:659` + `storefront_screen.dart` |

### 1.10 Mimari ve sözleşme (§2)

| # | Gereksinim | Arka uç | Web | Flutter |
|---|---|---|---|---|
| R52 | İş kuralı DB'de; adı geçen tablolara doğrudan yazma kapalı | VAR: messages/quotes/orders/payments/slots/reviews için yazma politikası yok (004) | KISMİ: ürün kaydı artık `save_product` (`supplier.ts:163`, 21:32'den beri); `setProductStatus` hâlâ doğrudan `products` + istemcide `no_price` denetimi `supplier.ts:196-201` | KISMİ: `updateProductTerms` doğrudan `products`+`price_tiers` yazar, tek işlem değil, `save_product` doğrulamalarını atlar `supabase_catalog_admin.dart:44-69` |
| R53 | Çok dilli jsonb, sıra kullanıcı→es→en→tr | VAR `public.l10n` 002:21 | VAR `i18n/l10n.ts:7` | VAR `models.dart:49-50` |
| R54 | RPC sözleşmesi (16 işlev) | VAR (bkz. §2) | VAR 16/16 çağrılıyor | VAR 16/16 çağrılıyor |
| R55 | Görünümler `supplier_directory`, `rfq_board`, `container_board` | VAR 008, 014:315 | VAR | VAR |
| R56 | Kovalar catalog/company/chat/docs | VAR 009 | KISMİ: chat kullanılmıyor | KISMİ: yalnız docs; catalog/company/chat yükleme yok |
| R57 | Yükleme öncesi iki boyut `ad.jpg` ≤1280 + `ad-thumb.jpg` ≤360 | KD | VAR `supplier/image-resize.ts:14-15` | YOK (katalog görsel yükleme yok; belge ≤1600 px ayrı kural) |
| R58 | Realtime 6 tablo | VAR 009:54 (+payments) | KISMİ: shared_containers yok; `thread-view.tsx:160` `quotes` UPDATE aboneliği yayında olmayan tabloya (ölü) | VAR 6/6 (`supabase_backend.dart:323-370`) |
| R59 | `POST /api/translate` (Bearer) | KD | VAR route | VAR çağırır |
| R60 | `POST /api/fx/refresh` (CRON_SECRET) | VAR `fx_rates` | VAR `app/api/fx/refresh/route.ts` | KD |
| R61 | Marka adı yalnız `brand.ts` / `brand.dart` | KD | KISMİ `app/design/page.tsx:158` "trato ·" sabit | KISMİ platform dosyaları (raporda kayıtlı sapma) |

### 1.11 Tasarım dili (§3)

| # | Gereksinim | Arka uç | Web | Flutter |
|---|---|---|---|---|
| R62 | Açılış = pazar (arama, kategoriler, konteyner, talepler, ürünler); hero yok | KD | VAR `[lang]/page.tsx` (h1 sr-only, `ctr/prod/rfq` bölümleri) | VAR `market_screen.dart` (kategori çipleri, konteyner :197, talepler :239) |
| R63 | "Yapılmayacaklar" listesi | KD | VAR (iz yok; küçük istisnalar §4) | VAR (iz yok; küçük istisnalar §4) |
| R64 | Tek aile Archivo, wdth ekseni, tabular-nums, mono yok | KD | VAR `fonts.ts`, `globals.css` t-data/t-head/t-brand | VAR `theme/type.dart`, gömülü `assets/fonts/Archivo-Variable.ttf` |
| R65 | Renkler yalnız değişkenlerden | KD | KISMİ `container-bar.tsx:39-40` rgb sabitleri | KISMİ `Colors.white/black` 4 yer; palette dışı belirteçler `lineStrong/signalWash/hover` `tokens.dart:63,73,75` |
| R66 | Köşe 4 px / 2 px | KD | KISMİ `app-shell.tsx:88` 3 px, `proveedores/[slug]/page.tsx:264` ve `notifications/item.tsx:39` 1 px | KISMİ `field.dart:347,439` 3 px, `pressable.dart:132` 6 px |
| R67 | 1 px çizgi; gölge yalnız açılır katmanda | KD | VAR (`shadow-pop` yalnız açılır liste/diyalog/zil); `data-saver-toggle.tsx:45` gölgeyle 1 px halka (P3) | VAR (menü/diyalog/bildirim paneli) |
| R68 | Düğme dikdörtgen, dolu `sea` ya da çizgili | KD | VAR `ui/button.tsx:18-26` | VAR `ui/button.dart` |
| R69 | İmza 1 — çentikli fiyat etiketi "≈ $4,82 puesto en La Guaira" | KD | VAR `price-tag.tsx` + `notch-tag` | VAR `price_tag.dart`, `tag_shape.dart` (`NotchClipper`) |
| R70 | İmza 2 — konteyner çubuğu ~5:1, oluklu sac, alt satır | KD | VAR `container-bar.tsx:45` `aspect-[5/1]` + `corrugated` | VAR `container_bar.dart:22,46` |
| R71 | İmza 3 — rota şeridi (liman kodlu) | KD | VAR `route-strip.tsx` | VAR `route_strip.dart` |
| R72 | İmza 4 — teklif kartı (proforma tablosu) | KD | VAR `quote-card.tsx` | VAR `quote_card.dart` |
| R73 | İmza 5 — sipariş çizelgesi yatay/dikey, şimdiki durak `tag` halkalı | KD | VAR `order-timeline.tsx:49-57` | VAR `order_timeline.dart:44-74` |
| R74 | Görsel yoksa `ground` zemin + ürün adı | KD | VAR `product-image.tsx:32-43` | VAR `product_card.dart` `ProductImage` |
| R75 | Logo tek SVG | KD | VAR `public/brand/logo.svg` | KISMİ widget çizimi (kayıtlı sapma) |
| R76 | Dil es (varsayılan)/tr/en, sözlükten; gömülü metin yok | KD | VAR (taramada gömülü metin yok) | VAR (yalnız `basics.dart:375` 'Ctrl ') |
| R77 | es biçimi 1.234,56 · 5 dic 2026 | KD | VAR `i18n/format.ts:5,41` | VAR `core/format.dart:67` |
| R78 | Koyu tema: uygulamada var, web v1'de yok | KD | VAR (yok) | VAR `tokens.dart:80` |

### 1.12 Platform uyumu

| # | Gereksinim | Arka uç | Web | Flutter |
|---|---|---|---|---|
| R79 | Web mobil alt gezinme (Inicio, Solicitudes, Mensajes, Pedidos, Cuenta), masaüstü üst çubuk | KD | VAR `nav.tsx:45,78`, `app-shell.tsx:30-41` | KD |
| R80 | Web mesajlar masaüstü 2 sütun | KD | VAR `mensajes/layout.tsx:13` | KD |
| R81 | PWA manifest | KD | VAR `/manifest.webmanifest` 200 | KD |
| R82 | Uygulama 3 düzen (<600 / 600–1100 / >1100) | KD | KD | VAR `breakpoints.dart:11-12` |
| R83 | Mesajlarda 3 bölme (liste, sohbet, bağlam) | KD | KD | VAR `messages_screen.dart:337` |
| R84 | ⌘/Ctrl+K, Enter/Shift+Enter, en küçük 900×600, macOS menü | KD | KD | VAR `shell.dart:117-118`, `messages_screen.dart:580`, `MainFlutterWindow.swift:11`, `win32_window.cpp:195`, `menu_bar.dart:34` |
| R85 | Mobil: çek-yenile, dokunma ≥44 dp, çevrimdışı şeridi | KD | KD | KISMİ: `RefreshIndicator` ×9, `OfflineBanner` `shell.dart:111`; `small` düğme dokunmatikte 36 dp (`button.dart:48` + `theme.dart:175`, 11 kullanım) |

### 1.13 Dağılım (yukarıdaki 85 satır)

| Katman | VAR | KISMİ | YOK | KD | ? |
|---|---|---|---|---|---|
| Arka uç | 45 | 0 | 0 | 40 | 0 |
| Web | 66 | 9 | 4 | 6 | 0 |
| Flutter | 57 | 13 | 7 | 8 | 0 |

(Sayım: hücre başındaki etikete göre, awk ile tablodan.)

## 2. RPC sözleşmesi

| RPC | Migration (son tanım) | İmza BRIEF ile | Web çağrısı | Flutter çağrısı |
|---|---|---|---|---|
| complete_onboarding | 006:30 | aynı | `data/supabase/source.ts:107` | `supabase_backend.dart:491` |
| list_products | 014:177 | üst küme: sonda `p_ids uuid[]` (sohbet kartları/favoriler); dönüşe `duty_confidence`, `company_avg_response_minutes` | `source.ts:152` | `:537,543,552` |
| estimate_landed_cost | 012:93 | üst küme: BRIEF alanları + aralık/güven/`container_share` | `source.ts:191` | `:586` |
| start_conversation | 013:82 | aynı (+hız sınırı) | `source.ts:347` | `:790` |
| start_conversation_from_rfq | 013:111 | aynı | `orders.ts:163` | `:922` |
| send_message | 006:196 | aynı | `source.ts:325`, `orders.ts:170` | `:735,929` |
| mark_conversation_read | 006:278 | aynı | `source.ts:342` | `:782` |
| send_quote | 007:7 | aynı | `orders.ts:148` | `:959` |
| respond_quote | 007:120 | aynı | `source.ts:352` | `:830` |
| withdraw_quote | 007:167 | aynı | `orders.ts:158` | `:973` |
| advance_order | 007:210 | aynı (`p_note default ''`) | `orders.ts:320` | `:914,1078` |
| report_payment | 007:266 | aynı | `orders.ts:334` | `:897,1103` |
| confirm_payment | 007:311 | aynı | `orders.ts:346` | `:1119` |
| reserve_container_slot | 007:354 | aynı | `source.ts:219`, `orders.ts:356` | `:605` (UI'da `p_order` hiç dolu değil) |
| cancel_container_slot | 007:409 | aynı | `source.ts:224` | `:619` |
| submit_review | 007:438 | aynı | `orders.ts:351` | `:1127` |

**Çağrılmayan BRIEF RPC'si:** yok (16/16 iki istemcide de çağrılıyor).

**BRIEF'te olmayıp tanımlı/çağrılan RPC'ler**

| RPC | Tanım | Web | Flutter | Not |
|---|---|---|---|---|
| my_context | 013:205 | VAR | VAR | §2.2'ye eklenmeli |
| product_detail | 014:351 | VAR | VAR | §2.2'ye eklenmeli |
| reference_data | 014:410 | — (tablolardan okur) | VAR | web ports/categories/fx'i ayrı sorgular |
| request_verification | 015:12 | VAR | VAR | |
| admin_overview | 015:108 | VAR | — | |
| admin_set_verification | 015:43 | VAR | — | |
| save_product | 20261206000002:94 | VAR (21:32'den beri) | — (Flutter doğrudan yazıyor) | |
| resolve_duty | 20261206000002:458 | VAR | — | |
| run_maintenance, refresh_conversation_stats | 20261206000002:400, 014:117 | — | — | yalnız service_role/pg_cron; doğru |

## 3. Web ↔ Flutter eşliği

| Yetenek | Web | Flutter | Fark |
|---|---|---|---|
| Ürün arama/filtre/sıralama | q, kategori, sıralama (4), sayfalama, liman çerezi | aynı 4 sıralama, kategori çipi, sonsuz kaydırma | tedarikçi süzgeci (`p_supplier`) yalnız vitrinde, iki tarafta da aynı |
| Hesaplayıcı girdileri | serbest metin miktar, MOQ altı → MOQ ile hesaplanır + uyarı | stepper, MOQ altına inilemez, adımlar kademe eşikleri | farklı UX; Flutter'da "sığan ortak konteyner" önerisi var (`product_screen.dart:544`), web'de yok |
| Konteyner payı ayır/iptal | pay bazında iptal; siparişe bağlama | konteynerdeki tüm payları birden iptal; siparişe bağlama yok | **davranış farkı** |
| Konteyner detay rotası | yok (`/contenedores` liste) | `/contenedores/:code` | bildirim hedefi web'de liste, uygulamada detay |
| Talep oluşturma | kategori + `needed_by` + başlık 4–160 | kategori/tarih yok; başlık ≥4 (üst sınır yok) | hedef fiyat ayrıştırma farklı: web `"1.250,00"` → NaN→null; Flutter `"12.50"` → 1250 (`rfqs_screen.dart:350`); talep dili web'de arayüz dili, Flutter'da profil `locale` (`supabase_backend.dart:655`) |
| Talep çevirisi | tetiklenir | tetiklenmez | |
| Alıcının talepleri | var | yok | |
| Sohbet + çeviri | orijinal/çeviri geçişi | aynı + "çeviriyi yeniden iste" | eşit |
| Sohbet eki | yok | yok | sözleşme var, istemci yok |
| Teklif gönder/yanıtla/geri çek | var | var | doğrulamalar eşdeğer (CFR/CIF navlun+varış, geçerlilik ≥ bugün, termin ≥0, ödeme şartı); varsayılan geçerlilik 14 gün iki tarafta |
| Teklif numarası | `#` + id'nin **son** 6 hanesi (`quote-card.tsx:40`) | `COT-` + id'nin **ilk** 6 hanesi (`models.dart:1092`) | **aynı teklif iki istemcide farklı numara** |
| Sipariş çizelgesi + eylemler | var | var | tablo eşit (proforma belgesi zorunlu, gemi+BL zorunlu, iptal gerekçesi zorunlu, puan 1–5) |
| Ödeme bildir/onayla | var + canlı `payments` | var, `payments` canlı değil | |
| Belge/proforma yazdırma | `/pedidos/[id]/imprimir` | yok (yalnız imzalı URL ile belge açma) | |
| Değerlendirme | var | var | eşit |
| Bildirim türleri/hedefleri | 9 tür `describe.ts:38-118` | 9 tür `notifications.dart:99-123` | eşit; `container_closing` hedefi web liste / app detay |
| Hesap: profil, dil, veri tasarrufu | var | var | |
| Şifre değiştirme | yok (kapsamdan çıkarıldı, web-account.md) | var | |
| Favoriler | yok (kod silindi) | var (`/cuenta/favoritos`) | |
| Şirket düzenleme | alıcı `/cuenta`, tedarikçi `/proveedor/empresa` (logo/kapak) | yok (salt okunur profil, `catalog_admin.dart:1`) | |
| Doğrulama isteği | alıcı + tedarikçi | yalnız tedarikçi profil ekranında | |
| Admin kuyruğu | var | yok | |
| Tedarikçi ürün yönetimi | oluştur/düzenle/görsel/sil/durum | yalnız MOQ/termin/kademe + durum; oluşturma/görsel/silme yok | |
| Tedarikçi dizini | `/proveedores` | yok (yalnız `/proveedores/:slug`) | |
| WhatsApp | ürün | ürün + konteyner | teklif ikisinde de yok |
| "Contactar" görünürlüğü | tedarikçiye gizli | herkese görünür | |
| Dil değiştirme | çerez + adres; profilde kaydedince `profiles.locale` | `saveLocale` → `profiles.locale` | web üst çubuk geçişi profile yazmaz |

## 4. Tasarım dili — kod üzerinden bulgular

Genel: web `globals.css` Tailwind paletini/köşe/gölge ölçeğini sıfırlıyor (`--color-*: initial`, `--radius-*: initial`,
`--shadow-*: initial`); Flutter tek `TratoColors`/`Shape` kaynağından okuyor. "Yapılmayacaklar" için aranan izler
(degrade, blur/backdrop/cam, neon/glow, mono, `tracking-*` geniş, "01 —", sayan sayaç, serif, emoji, slogan,
hero) **bulunmadı**. `repeating-linear-gradient` yalnız oluklu sac imzası için. Ana sayfada hero yok (h1 sr-only).

Küçük ihlaller (hepsi P3):
1. `web/src/components/shell/app-shell.tsx:88` — `rounded-[3px]` (4/2 dışı)
2. `web/src/app/[lang]/proveedores/[slug]/page.tsx:264` — `rounded-[1px]`
3. `web/src/components/notifications/item.tsx:39` — `rounded-[1px]`
4. `web/src/components/trade/container-bar.tsx:39-40` — elle `rgb(255 255 255/.13)`, `rgb(19 33 28/.12)`
5. `web/src/components/shell/data-saver-toggle.tsx:45` — `shadow-[0_0_0_1px…]` (gölgeyle çizgi)
6. `web/src/components/shell/lang-switch.tsx:34` — `uppercase` dil kodları (aralıksız; sınırda)
7. `app/lib/ui/field.dart:347,439` — `Radius.circular(Shape.radius - 1)` = 3 px
8. `app/lib/ui/pressable.dart:132` — odak halkası 6 px köşe
9. `app/lib/ui/basics.dart:115`, `ui/signature/container_bar.dart:110`, `ui/dialog.dart:18,78` — `Colors.white/black` (belirteç dışı)
10. `app/lib/theme/tokens.dart:63,73,75` — BRIEF paletinde olmayan `lineStrong #B4BBB5`, `signalWash #FBE9E6`, `hover #F6F8F5` (web'de karşılığı `color-mix` türevleri `globals.css:23-27`)
11. `web/src/app/design/page.tsx:158` — marka adı sabit; `/design` üretimde herkese açık (noindex) ve kopyalanmış formül kullanıyor
12. `order-timeline.tsx:55,85,113` `rounded-full` ve `order_timeline.dart:66,74` `BoxShape.circle` — durak noktası (BRIEF "halka" diyor; ihlal sayılmadı)

İmza ögeleri: beşi de iki istemcide VAR (R69–R73).

## 5. Raporlarla kodun çeliştiği iddialar

| İddia (yer) | Kod |
|---|---|
| "Web: ürün + kademe + görsel tek işlemde kaydedilmiyor; `payments` Realtime'da değil; `resolve_duty` yok" (`STATUS.md:50-51`, `web-supplier.md` Bulgular, `app-orders.md` son bölüm) | Eskimiş: `save_product` ve `resolve_duty` 20261206000002'de tanımlı, web `supplier.ts:163,229` çağırıyor; `payments` yayına eklendi (:450). Ancak Flutter hâlâ atomik değil. |
| "15 migration, 258 pgTAP" (`STATUS.md:23`) | 17 migration; `supabase/tests` planları toplamı 317 (yalnız sayım, koşulmadı) |
| "`companyProfileRoute` … dolacak" (`STATUS.md:39`, `app-account.md` Notlar) | Dolu: `notifications_screen.dart:25` = `/cuenta/empresa`, rota `router.dart:200` |
| "Favoriler ve şifre değiştirme testsiz" (`STATUS.md:53`, `app-account.md`) | `test/unit/favorites_notifier_test.dart`, `account_password_test.dart`, `test/widget/favorites_widget_test.dart`, `account_password_widget_test.dart` var (koşulduğu doğrulanmadı) |
| "macOS seçici yetkisi eklenmedi" (`app-orders.md`) | `macos/Runner/Release.entitlements` ve `DebugProfile.entitlements` içinde `files.user-selected.read-only` var |
| "Flutter: … sipariş görüntüleme" (`STATUS.md:30`) | Eksik söylüyor: tedarikçi/alıcı sipariş eylemleri, teklif formu, talebe yanıt kodda var (`order_actions.dart`, `quote_form_screen.dart`) |
| `web.md:110-114` "tedarikçi ürün sayfası yok; talep satırında tedarikçi eylemi yok; bildirim arayüzü yok"; `web.md:119` "DataSaverToggle `profiles.data_saver` yazmıyor" | Eskimiş: `/proveedor/productos`, `rfq-quote-button.tsx`, `notifications/bell.tsx`, `data-saver-toggle.tsx:38` (`setDataSaverAction`) var |
| `app.md:106,139-142` "dekont seçimi yok, bildirim ekranı yok, tedarikçi ekranları yok" | Eskimiş: `doc_picker.dart`, `notifications_screen.dart`, `my_products_screen.dart` var |
| `app-orders.md` "konteynere bağlama arayüzü ve alıcının taleplerim görünümü yapılmadı" | Doğru — hâlâ yok (R15, R36). STATUS.md bunu "bilinen eksikler"e almamış. |
| `web-account.md` "favoriler, şifre değiştirme web'den çıkarıldı" | Doğru; STATUS.md "Biten" listesinde bu web/Flutter asimetrisi yazmıyor. |
| `app.md:321` "FCL eşiği web sabit verisinde %85" | Hâlâ doğru (`web/src/data/fixtures/landed.ts` başlığı); düzeltilmemiş. |
| `web-account.md` "/admin admin dışına 404" | Doğru (anonim GET `/es/admin` → 404) |

## 6. Önceliklendirilmiş boşluk listesi

**P0 — BRIEF'in çekirdek vaadi eksik/bozuk:** kodda bulunamadı. Dokuz imza özelliğinin çekirdeği en az bir istemcide
uçtan uca kodlu ve arka uç sözleşmesi tam. (Uyarı: Flutter hiçbir platformda derlenmedi/çalıştırılmadı; üretim web
derlemesi son kod değişikliklerinden eski — bunlar uygunluk değil doğrulama boşluğu.)

**P1 — bir istemcide eksik (BRIEF maddesine dayanan)**

| # | Boşluk | Katman | Büyüklük |
|---|---|---|---|
| P1-1 | Siparişe bağlı konteyner payı ayırma/bırakma ekranı yok (§1.2 "siparişinin m³'ünü"); depo hazır | Flutter | M |
| P1-2 | Teklifi WhatsApp ile paylaşma yok (§1.8) | Web + Flutter | S |
| P1-3 | Konteyneri WhatsApp ile paylaşma yok (§1.8) | Web | S |
| P1-4 | Tedarikçi ürün oluşturma, görsel yükleme (iki boyut), silme yok; katalog yalnız webden | Flutter | L |
| P1-5 | Şirket profili düzenleme (alıcı + tedarikçi, logo/kapak) yok | Flutter | M |
| P1-6 | Alıcının kendi talepleri ve gelen teklifler görünümü yok (§1.5); `myRfqsProvider` kullanılmıyor | Flutter | M |
| P1-7 | Uygulamada açılan talep için çeviri (`/api/translate {rfq_id}`) istenmiyor (§1.3) | Flutter | S |
| P1-8 | Admin doğrulama kuyruğu yok | Flutter | M (ya da bilinçli kapsam dışı kararı → BRIEF'e yazılmalı) |
| P1-9 | `shared_containers` Realtime aboneliği yok (§2.2 Realtime listesi) | Web | S |
| P1-10 | `payments` Realtime aboneliği yok (ek ödeme canlı düşmez) | Flutter | S |

**P2 — tutarsızlık**

| # | Boşluk | Katman | Büyüklük |
|---|---|---|---|
| P2-1 | Teklif numarası iki istemcide farklı (`#`son6 vs `COT-`ilk6); şemada numara yok → arka uçta tek kaynak (sütun ya da görünüm) | Arka uç + ikisi | S |
| P2-2 | Flutter `updateProductTerms` doğrudan tablo yazımı, tek işlem değil, `save_product` kurallarını atlıyor; web `setProductStatus` de doğrudan | Flutter, Web | S |
| P2-3 | Landed formül kopyaları: web fixture (%85 FCL, `/design` üretimde kullanıyor), Flutter fixture; $/m³ istemcide hesaplanıyor (`freight_per_cbm_usd` yerine) | Web, Flutter | S |
| P2-4 | Flutter `cancelMySlots` siparişe bağlı payları da iptal ediyor; web pay bazında | Flutter | S |
| P2-5 | Talep formu: Flutter'da kategori/`needed_by` yok; hedef fiyat ayrıştırma iki istemcide farklı ve ikisi de hatalı uç durumlu; talep dili kaynağı farklı | Web + Flutter | S |
| P2-6 | "Contactar" Flutter'da tedarikçiye/anonime de görünüyor (sunucu reddediyor) | Flutter | S |
| P2-7 | Web anasayfa ~255 KB gzip JS (§1.7 "küçük JS"); RSC yükü tüm sözlükleri taşıyor | Web | M |
| P2-8 | Demo şifresi `Trato2026!` üretimde `/es/ingresar` RSC yükünde (dict istemciye gidiyor; yalnız render koşullu) | Web | S |
| P2-9 | Favoriler + şifre değiştirme yalnız Flutter'da (web'den bilinçli çıkarıldı; BRIEF'te yok) — karar belgelenmeli | Web | M |
| P2-10 | Tedarikçi dizini ve sipariş yazdırma/proforma görünümü yalnız web'de | Flutter | M |
| P2-11 | Sohbet ekleri: sözleşme + `chat` kovası var, iki istemci de kullanmıyor | Web + Flutter | M |
| P2-12 | `thread-view.tsx:160` yayında olmayan `quotes` tablosuna abonelik (ölü kod; durum sistem mesajıyla geliyor) | Web | S |
| P2-13 | BRIEF §2.2 güncel değil: `my_context`, `product_detail`, `reference_data`, `request_verification`, `admin_*`, `save_product`, `resolve_duty`, `list_products.p_ids` | Belge | S |
| P2-14 | Web üst çubuk dil geçişi `profiles.locale`'i güncellemiyor (yalnız çerez); Flutter güncelliyor | Web | S |

**P3 — cila**

| # | Boşluk | Katman | Büyüklük |
|---|---|---|---|
| P3-1 | §4'teki 11 küçük tasarım sabiti (3/1/6 px köşe, rgb/Colors sabitleri, palet dışı belirteçler) | Web + Flutter | S |
| P3-2 | `small` düğmeler dokunmatikte 36 dp (<44 dp) | Flutter | S |
| P3-3 | `/design` galerisi üretimde herkese açık, marka adı sabit | Web | S |
| P3-4 | Konteyner bildirim hedefi: web liste, uygulama detay (web'de detay rotası yok) | Web | S |
| P3-5 | Flutter'da "sığan konteyner" önerisi var, web ürün sayfasında yok | Web | S |
| P3-6 | `WEB_BASE_URL` varsayılanı `127.0.0.1:3100` (yayın adresi tanımsız) | Flutter | S |
| P3-7 | STATUS.md ve `web.md`/`app.md` eski iddiaları (§5) güncellenmeli | Belge | S |
