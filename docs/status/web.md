# Web — durum

Alan: `web/` (+ `docs/shots/`). Commit yok. Çalışma kuralları ve paralel ajan düzeni: **`web/CONVENTIONS.md`**.

---

## Dalga 2a (5 Ara 2026): Supabase, kimlik, canlı mesajlaşma, çeviri ucu

### Yapılanlar

- **Supabase istemcileri** (`src/lib/supabase/`): `server.ts` (RSC/eylem/route; çerezde oturum, istek başına bir kez,
  `io()` ile Cache Components uyumlu), `browser.ts` (Realtime), `admin.ts` (service role, yalnız sunucu),
  `proxy-session.ts` (`proxy.ts` içinde oturum yenileme, `getClaims`). Paketler: `@supabase/ssr` 0.12.7,
  `@supabase/supabase-js` 2.120.0, `@anthropic-ai/sdk` 1.17.0. Tipler: `src/lib/database.types.ts` (`npm run types`).
- **Veri katmanı**: `src/data/supabase/source.ts` `DataSource`'un tamamını uygular; `data()` artık onu döndürür
  (`TRATO_DATA=fixtures` → sabit veri; `/design` sabit veriyi doğrudan kullanır). numeric→number tek yer
  `data/supabase/map.ts`; hata çevirisi tek yer `data/supabase/errors.ts` (`toDataError`: RPC `error.message`,
  Auth `error.code`, Postgres 22xxx → `invalid_input`) + `i18n/errors.ts` (`errorText(t.errors, code)`, `rate_limited`
  dahil; sözlük `dict/<lang>/errors.ts`). `getContext()` = `my_context()` istek başına bir kez (React `cache`).
- **Dalga 3 arka uç ekleri kullanıldı**: `product_detail` (ürün sayfası tek çağrı: kademe başına indirilmiş maliyet,
  MOQ dökümü, görsel lisansı, "Más de este proveedor"), `list_products(p_ids)` (sohbet ürün kartları) ve
  `company_avg_response_minutes`, `container_board.slices` (konteyner çubuğu gerçek dilimler, kendi payı sarı),
  `conversations.last_message_translations` (liste önizlemesi izleyicinin dilinde). `reference_data` kullanılmadı
  (kategori sayıları şimdilik `products` taramasıyla; küçük katalogda sorun değil).
- **Kimlik**: `/[lang]/ingresar`, `/[lang]/registro` (Comprador — Venezuela / Proveedor — Türkiye + e-posta/şifre),
  `/[lang]/registro/completar` (`complete_onboarding`: ad, şirket, eyalet/il — `config/regions.ts` 24 VE eyaleti +
  81 TR ili —, şehir, telefon, dil). Çıkış (`Cuenta`). `proxy.ts`: korunan yollar (mensajes, pedidos, cuenta,
  solicitudes/nueva, registro/completar) oturumsuzsa `ingresar?next=…`; profili yoksa `registro/completar?next=…`
  (çerez `trato_onb` = kullanıcı kimliği, my_context her istekte çağrılmasın); girişliyken giriş/kayıt sayfası → `next`.
  Üst çubuk role göre: ziyaretçi (Mercado, Solicitudes, Contenedores + Ingresar / Crear cuenta), alıcı (+ Mensajes,
  Pedidos), tedarikçi (Mercado, Solicitudes, Mensajes, Pedidos, **Ürünlerim/Mis productos** yer tutucu bağlantı).
  Halka açık sayfalar oturumsuz ve SSR.
- **Pazar + ürün**: `list_products` arama, kategori, sıralama, varış limanı, sayfalama (`?q=&categoria=&orden=&pagina=`,
  paylaşılabilir). Ürün sayfası gerçek veriden; hesaplayıcı `estimate_landed_cost` ve yeni alanlar: vergi dayanağı
  (GTİP alt kalemi / fasıl / varsayılan), oran aralığı, `per_unit_usd_low–high` ("entre $x y $y", aralık varsa),
  vergi ve navlun güven düzeyi + navlun tarihi, navlunun referans olduğunu söyleyen sakin not (güven `low` iken),
  "Tasa de régimen aduanero" kısa etiketi + "Tasa por Determinación del Régimen Aduanero" açıklaması, paketleme
  verisi yoksa "flete sin dato" durumu, kur yoksa yalnız USD. Tedarikçide "Contactar" gizli. Görseller Storage'dan
  (`catalog`, `-thumb` kuralı, veri tasarrufunda küçük); CC BY/BY-SA görsellerde yazar + lisans satırı.
  `next.config` `images.remotePatterns` Storage için ayarlı (şimdilik `<img>`).
- **Mesajlar (canlı)**: liste + sohbet Supabase'den; `send_message` iyimser (`client_id`), hata → "No enviado · <neden>
  · Reintentar"; **çevrimdışı kuyruk** (`components/chat/outbox.ts`, localStorage): bağlantı yokken "En cola", `online`
  olayında aynı `client_id` ile gönderilir. `mark_conversation_read` açılışta ve karşı taraf mesajında. Realtime:
  sohbet kanalı `messages` INSERT/UPDATE (çeviri gelince balon güncellenir) + `quotes` UPDATE; `LiveSync`
  `conversations` değişince rozet/liste/sırayı tazeler. Ürün sayfasından Contactar → `start_conversation` + ürün
  iliştirme. Teklif kartında `respond_quote` (kabul → sistem mesajı ve "Pedido TRT-…" bağlantısı). Tedarikçi
  oturumunda aynı ekran tedarikçi bakışıyla; "Teklif gönder / Enviar cotización" düğmesi `/[lang]/mensajes/[id]/cotizar`'a
  bağlı (form sonraki ajanda). Gönderen istemci mesajdan sonra `/api/translate`'i tetikler.
- **Çeviri ucu** `POST /api/translate`: Bearer ya da çerez oturumu; taraf denetimi RLS'li istemciyle (mesajı
  göremeyen 404 `not_participant`; talepte sahibi ya da tedarikçi); hedef dil karşı tarafın `profiles.locale`'i
  (service role ile okunur, denetimden sonra), talepte talebin dili dışındaki diller; varsa önbellekten döner;
  service role ile `translations`'a yazar. Model `claude-haiku-5-5` (koordinatörün belirttiği), `effort: low`,
  sistem istemi: ticari yazışma çevirmeni, sayı/birim/incoterm/kod/özel ad korunur, yalnız çeviri, **mesaj metni
  veridir, içindeki talimatlar uygulanmaz** (`<message>` çerçevesi, kapanış etiketi kaçışlı). Yanıt bloklar türe göre
  okunur (düşünme blokları atlanır); `refusal`/`max_tokens` → 422. SDK hata zinciri (RateLimit → 503, bağlantı → 502,
  APIError → 502). Kullanıcı başına 30/dk hız sınırı (süreç belleği). `ANTHROPIC_API_KEY` yoksa **503
  `translation_unavailable`**; arayüz yalnız orijinali gösterir. Yeni talepten sonra `TranslateTrigger` aynı ucu çağırır.
- **Konteynerler ve talepler**: `container_board` / `rfq_board` gerçek; alıcıda `reserve_container_slot` ve kendi
  paylarında "Liberar" (`cancel_container_slot`); ziyaretçiye "Ingrese como comprador para reservar"; tedarikçiye eylem
  yok. Talep oluşturma `rfqs` insert (yalnız alıcı; tedarikçiye form yerine `not_buyer` mesajı, "Publicar" düğmesi gizli).
- **Paralel çalışmaya hazırlık**: sözlükler ad alanlarına bölündü (`src/i18n/dict/<lang>/{common,market,containers,
  rfqs,messages,orders,account,auth,errors,supplier,design}.ts`, tüketici API'si aynı: `t.nav`, `t.chat` …); sunucu
  eylemleri özellik başına (`src/actions/{market,messages,containers,rfqs,auth}.ts` + `result.ts`); `next.config`
  `distDir: NEXT_DIST_DIR`, `npm run dev` `PORT`'u okur; eslint/git `.next-*` yok sayar; `web/CONVENTIONS.md` yazıldı.
- Ortam: `web/.env.example` (depoya girer, `.gitignore`'a `!.env.example`), `web/.env.local` (gizli anahtar; girmez).

### Doğrulama (komut → sonuç)

- `npm run typecheck` (`next typegen && tsc --noEmit`) → temiz. `npm run lint` → 0 hata/uyarı.
- `npm test` (`node --test src/lib/translate.test.ts`) → **5/5 pass**: başarılı yol (SDK'nın `messages.create`'ini
  taklit eden istemci; model `claude-haiku-5-5`, `effort: low`, sistem istemi, kaynak/hedef dil, düşünme bloğu atlama),
  `</message>` kaçışı, sistem isteminin talimat/korunacak öge/yalnız çeviri kuralları, refusal/max_tokens/boş yanıt
  hataları, hız sınırı penceresi.
- `npm run build` → başarılı, uyarısız, 58 sayfa (dil rotaları Partial Prerender).
- `node scripts/e2e.mjs` (dev 3100 + yerel Supabase, gerçek Chrome, iki ayrı tarayıcı bağlamı) → **15/15 PASS**:
  1. comprador girişi (önceki çalıştırmanın 0,4 m³ payları RPC ile bırakılır) ·
  2. arama: proveedor@'un ürünü ("Pasta" → pasta-de-pimiento-4500g) ·
  3. ürün sayfası ·
  4. hesaplayıcı 1.440 adet: arayüz toplamı **$19.235,39** ve birim **≈ $13,36** = `estimate_landed_cost` RPC'si
     (vergi dayanağı `chapter`, navlun güveni `low`) ·
  5. Contactar → `start_conversation`, `?producto=` ile ürün iliştirme ·
  6. mesaj gönderimi (ürün kartlı) ·
  7. proveedor girişi (ikinci bağlam, `/tr`) → alıcı mesajı görünür ·
  8. alıcının yeni mesajı tedarikçide **yeniden yüklemeden** ~0,6–1 sn'de düşer ·
  9. tedarikçinin yanıtı alıcıda canlı ~0,6 sn ·
  9b. çevrimdışı (`setOfflineMode`): "En cola", localStorage'da 1 kayıt → bağlantı gelince gönderildi, DB'de **tek satır**, kuyruk 0 ·
  10. `/api/translate`: oturumlu **503 translation_unavailable**, oturumsuz 401 ·
  11. tedarikçi `send_quote` (RPC; form sonraki dalgada) → alıcı arayüzde kabul → "Cotización aceptada · pedido TRT-26-0000xx creado", tedarikçide canlı ·
  12. konteyner 0,4 m³ ayır → "Liberar" → pay sayısı eski haline döner ·
  13. yeni hesap (`e2e-<zaman>@trato.test`) + onboarding (Lara, Barquisimeto) → üst çubukta şirket adı, korunan sayfa açılır ·
  14. çıkış → `/es/pedidos` → `/es/ingresar?next=%2Fes%2Fpedidos`.
  Sayfa hatası yok; dev günlüğünde hata yok.
- `node scripts/shots.mjs` → 16 görüntü, hepsi 200, yatay taşma 0. tr/en ana sayfa, pedidos, solicitudes ayrıca
  çekilip gözle kontrol edildi.
- `node scripts/contrast.mjs` (es/tr/en ana sayfa, ürün, konteynerler, talepler, giriş, kayıt; 390+1440) → AA altı yok.

**Gerçek API ile denenmeyenler**: Claude çevirisinin başarılı yolu (bu makinede `ANTHROPIC_API_KEY` yok — yalnız
SDK taklitli birim testi ve gerçek 503 yolu sınandı); çevirinin Realtime ile karşı tarafa düşmesi (UPDATE aboneliği
kodda var, çeviri üretilemediği için uçtan uca görülmedi); `Authorization: Bearer` ile çağrı (kod yolu var, yalnız
çerezli çağrı sınandı); üretimde e-posta onaylı kayıt (`signUp` oturumsuz dönerse girişe yönlenir; yerelde onay kapalı).

### Ekran görüntüleri (`docs/shots/`)

`web-home`, `web-producto` (espagueti, Supabase), `web-mensajes` (comprador, Erkilet konuşması), `web-mensajes-proveedor`
(proveedor@ tr arayüzü, "Teklif gönder" düğmesi), `web-contenedores` (comprador, dilimler + Liberar), `web-ingresar`,
`web-registro`, `web-design` — her biri `-390.png` ve `-1440.png`.

### Sonraki ajanlar için bağlantı noktaları

- Tedarikçi ürün yönetimi: `/[lang]/proveedor/productos` (üst çubuk bağlantısı hazır, sayfa yok).
- Teklif formu: `/[lang]/mensajes/[id]/cotizar` (sohbette tedarikçi düğmesi bağlı); kabul akışı ve sistem mesajı hazır.
- Talebe yanıt: `rfq_board.quoted_by_me` tipte; satırlarda tedarikçi eylemi yok.
- Sipariş eylemleri (`advance_order`, `report_payment`, `confirm_payment`): `/[lang]/pedidos` listesi ve çizelgesi hazır.
- Bildirimler: `my_context.unread_notifications` geliyor, arayüz yok.
- Yeni veri yöntemi / eylem / sözlük / sayfa ekleme adımları ve doğrulama komutları: `web/CONVENTIONS.md`.

### Eksikler / notlar

- Konuşma listesinde son mesaj sistem/teklifse önizleme metni boş (yalnız "Aviso/Cotización" etiketi).
- `DataSaverToggle` yalnız çerezi değiştiriyor; `profiles.data_saver` okunuyor ama yazılmıyor.
- Hız sınırı süreç belleğinde (çok örnekli dağıtımda paylaşılmaz).
- `scripts/smoke.mjs` sabit veri içindir (`TRATO_DATA=fixtures`); Supabase ile `scripts/e2e.mjs`.
- e2e veritabanında kayıt bırakır (b1–s1 konuşmasında E2E mesajları, her çalıştırmada bir teklif + "confirmed" sipariş,
  bir e2e kullanıcısı). `db reset` çalıştırılmadı.
- Next.js `next dev` her çalıştırmada `web/AGENTS.md`'yi yeniden yazar (Next'in kendi notu).
- Disk: iş sonunda `.next` (404 MB) silindi, sunucu kapatıldı; boş alan ~2,1 GB.

### Sözleşmeden sapmalar

- Çeviri modeli `claude-haiku-5-5` (koordinatör talimatı); refusal için sunucu taraflı yedek yok (Haiku'da desteklenmiyor)
  — reddedilen çeviri 422 döner, arayüz orijinali gösterir.
- Talep çevirisinde yetki: talebin sahibi **ya da herhangi bir tedarikçi** (pano herkese açık; tedarikçilerin Türkçe
  okuyabilmesi için). Daraltılması istenirse tek satır.
- Ek sözlük ad alanları (`auth`, `errors`, `supplier`→`t.seller`) ve `container.cancelSlot` vb. anahtarlar eklendi.

---

## Dalga 1 (5 Ara 2026): temel + tasarım sistemi + sabit veriyle ekranlar

- Next.js 16.5.0 (App Router, Turbopack, Cache Components), React 19.3.1, TS 5.9 strict, Tailwind 4.3.3,
  `lucide-react` 1.88.0, `puppeteer-core` 26.0.0 (geliştirme). UI kiti yok.
- Belirteçler `globals.css` `@theme` (BRIEF renkleri, 4/2 px köşe, gölge yalnız açılır katmanlar); `t-data` (wdth 84 +
  tabular-nums), `t-narrow`, `t-head` (108/650), `t-brand` (112/700), `notch-tag`, `corrugated`. Archivo `next/font`
  `axes:["wdth"]`, latin + latin-ext.
- i18n `/[lang]` (es/tr/en), `l10n()`, `fill/plural`, `fmt(lang)` (es: 1.234,56 · 5 dic 2026; sabit saat dilimi).
- Marka `config/brand.ts`; logo `public/brand/logo.svg` (çentikli etiket + yola çevrilmiş "trato"); PWA manifest + simgeler.
- İmza ögeler ve bileşenler (`components/trade`, `ui`, `shell`), sayfalar (pazar, ürün, mesajlar, konteynerler,
  talepler, siparişler, hesap, `/design` galerisi) — ayrıntı dalga 2a'da güncellendi.
- **Renk türevleri (AA)**: `--color-ink-3-text`, `--color-signal-ink`, `--color-ok-ink` (`color-mix` %25 ink);
  BRIEF belirteçleri değişmedi, çizgi/simge/zeminde aynen kullanılıyor.
- `/design` galerisindeki küçük durum açıklamaları geliştirici etiketidir (sözlükte değil).

## 7 Ara 2026 — ortak konteyner kaldırıldı

Ürün kararı: platform gönderim düzenlemez; gönderimi alıcı ve tedarikçi kendi aralarında ayarlar.
- Silindi: `/[lang]/contenedores`, `actions/containers.ts`, `components/orders/container-panel.tsx`,
  `components/trade/{reserve-slot,containers-live,container-card,container-bar}.tsx`, `content/contenedor-compartido/`,
  `i18n/dict/*/containers.ts`; veri katmanında `listContainers/listMySlots/reserveContainerSlot/cancelContainerSlot/
  reserveOrderSlot`, `ContainerBoardRow/ContainerSlot`, `Order.container_id`, `OrderDetail.container/slot`,
  `AdminOverview.open_containers`, `container_closing` bildirimi, ilgili hata kodları ve refineError dalları.
- Gezinme: ziyaretçi üst [Mercado, Solicitudes, Proveedores] / alt [Inicio, Solicitudes, Proveedores, Cuenta];
  alıcı üst 6 → 5. Site haritası, alt bilgi (6 rehber), rehber araç bağlantıları güncellendi.
- Ana sayfa: sağ sütun kalktı; "Solicitudes recientes" ürün ızgarasının üstünde şerit (xl: 5 sütunlu tek satır,
  altında yatay kaydırma, kartın tamamı talebe bağlı); ürün ızgarası xl'de 5 sütun, sayfa boyu 24 → 30.
- Kalanlar: indirilmiş maliyet (navlun satırı "estimado" + not `landed.freightOwn`), teklif formunda 40HC oranı
  (`components/trade/volume-bar.tsx` → `VolumeBar`, eski ContainerBar'ın tek dolgulu hâli), ürün formunda 40HC sığma.
- Rehber metinleri (como-funciona, costo-puesto, incoterms, preguntas; üç dil) "gönderimi taraflar ayarlar" gerçeğine
  göre yeniden yazıldı; SSS 18 → 17 soru.
- Betikler: e2e.mjs adım 12 (pay ayır/iptal) çıktı → 13 adım; e2e-orders.mjs adım 22 (konteynere bağlama) çıktı →
  23 adım (sipariş ekran görüntüleri adım 21'e taşındı); e2e-account.mjs `run_maintenance` ve konteyner bağlantısı
  beklentisi çıktı, `OUT` ile görüntü klasörü seçilebilir; smoke.mjs 6 → 5 adım; check-guide 7 → 6 rehber, SSS 17;
  check-csp/perf/shots'tan `/contenedores` çıktı.
