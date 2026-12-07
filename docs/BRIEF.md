# Trato — ürün, tasarım ve teknik sözleşme

"Trato" çalışma adıdır (İspanyolca "anlaşma"; *trato hecho* = anlaştık). Ad değişebilir:
marka adı web'de `web/src/config/brand.ts`, uygulamada `app/lib/config/brand.dart`
dışında hiçbir yere yazılmaz.

## 1. Ürün

Türkiye'deki üretici/ihracatçıları (tedarikçi) Venezuela'daki işletmelerle (alıcı)
buluşturan B2B pazar yeri. Tek pazar, tek koridor: Türkiye → Venezuela. Genel amaçlı bir
Alibaba kopyası değil; her özelliğin "Venezuelalı bir ithalatçı için ne işe yarar" sorusuna
cevabı olmalı.

Hesap türleri: **alıcı** (comprador, VE), **tedarikçi** (proveedor, TR), **admin** (doğrulama).
Bir kullanıcının tek şirketi vardır.

### Bizi ayıran özellikler (öncelik sırasıyla)

1. **Puesto en Venezuela (indirilmiş maliyet).** Her üründe FOB fiyatının yanında, seçilen
   Venezuela limanına indirilmiş tahmini birim maliyet: navlun payı (m³ bazlı) + sigorta +
   gümrük vergisi (GTİP faslına göre) + gümrük hizmet bedeli + IVA. USD ve BCV kuruyla Bs.
   Dökümü açık gösterilir, "tahmini" olduğu her yerde yazılır. Hesap tek yerde:
   `estimate_landed_cost` RPC'si. İstemciler formülü kopyalamaz.
2. ~~Contenedor compartido (ortak konteyner)~~ — **7 Ara 2026'da kullanıcı kararıyla üründen
   çıkarıldı.** Platform gönderim düzenlemez; alıcı ve tedarikçi gönderimi kendileri sağlar.
   İndirilmiş maliyetteki navlun, firmaların kendi ayarlayacağı gönderim için *tahmindir* ve
   arayüzde öyle yazılır. Konteyner tabloları, RPC'leri, sayfaları ve bildirimi yoktur.
3. **Çevirili mesajlaşma.** Alıcı İspanyolca, tedarikçi Türkçe yazar; her mesaj karşı tarafın
   dilinde de saklanır (`messages.translations`). Orijinal her zaman bir dokunuşla görülür.
4. **Sohbet içinde yapılandırılmış teklif.** Tedarikçi sohbetten teklif kartı gönderir
   (kalemler, incoterm, liman, termin, geçerlilik, ödeme şartı). Alıcı kabul edince sipariş
   oluşur; durum çizelgesi iki tarafa açıktır.
5. **Teklif talebi panosu (Solicitudes).** Alıcı ihtiyacını yazar, tedarikçiler teklif verir.
   Tedarikçi alıcıya soğuk mesaj atamaz; alıcıya ulaşmanın tek yolu açık bir talebe yanıttır.
6. **Ödeme kaydı.** Ödeme platform dışındadır (Zelle, USDT, havale, nakit USD). Alıcı dekontu
   yükler, tedarikçi onaylar; sipariş buna göre ilerler.
7. **Düşük bant genişliği.** Venezuela'da bağlantı yavaş ve kesintili. Web: sunucu tarafı
   render, küçük JS, `data_saver` açıkken küçük görseller. Uygulama: mesajlar çevrimdışı
   kuyruğa yazılır (`client_id` ile tekil), bağlantı gelince gönderilir; listeler önbellekten açılır.
8. **WhatsApp ile paylaşım.** Ürün ve teklif `wa.me` bağlantısıyla paylaşılır.
9. **Güven.** Doğrulanmış tedarikçi rozeti, ortalama yanıt süresi, yalnız teslim edilmiş
   siparişten gelen değerlendirme.

## 2. Mimari

```
trato/
  supabase/   Postgres şeması, RLS, RPC, pgTAP testleri, tohum verisi (yerel portlar 593xx)
  web/        Next.js (App Router, SSR) + TypeScript + Tailwind 4 — halka açık pazar + paneller
  app/        Flutter — Android, iOS, macOS, Windows (web hedefi YOK; web = Next.js)
  seed/       Tohum içeriği: catalog.json + görseller + CREDITS.md
  docs/       Bu dosya, STATUS.md
```

Tek arka uç: Supabase (Auth, Postgres, Realtime, Storage). İş kuralları veritabanında
(RLS + `security definer` RPC); istemciler kural uygulamaz, yalnız gösterir.

### 2.1 Şema

Kaynak: `supabase/migrations/20261205000001_schema.sql`. Tablo/sütun adlarını oradan oku.
Çok dilli alanlar jsonb `{"es","tr","en"}`; gösterimde sıra: kullanıcı dili → es → en → tr.

### 2.2 RPC sözleşmesi

Yazma işlemleri RPC ile yapılır; aşağıda adı geçen tablolara doğrudan insert/update kapalıdır.

| RPC | Kim | Ne yapar |
|---|---|---|
| `complete_onboarding(p_role, p_full_name, p_company_name, p_region, p_city, p_phone, p_locale) → uuid` | yeni kullanıcı | profil + şirket oluşturur (rol yalnız buyer/supplier). `profiles` satırı yoksa istemci kayıt tamamlama ekranına yollar |
| `list_products(p_dest_port default 'VELAG', p_query, p_category, p_supplier, p_sort, p_limit, p_offset) → setof` | herkes | ürün kartları: başlık, ilk görsel, şirket (ad, slug, doğrulama), MOQ, birim, MOQ'daki FOB fiyatı, en iyi kademe fiyatı, termin ve **MOQ için indirilmiş birim maliyet (USD)**; `p_sort`: `relevance`, `newest`, `price_asc`, `landed_asc` |
| `estimate_landed_cost(p_product, p_qty, p_dest_port) → jsonb` | herkes | `{qty, unit_price_usd, goods_usd, cartons, cbm, basis('lcl'/'fcl'), containers, freight_usd, insurance_usd, cif_usd, duty_pct, duty_usd, customs_fee_usd, iva_pct, iva_usd, total_usd, per_unit_usd, fx_rate, fx_at, total_ves, per_unit_ves, transit_days, origin_port, dest_port, fcl_containers, lcl_cbm, freight_fcl_usd, freight_lcl_usd}`. Navlun kuralı: tam konteynerler FCL + artan hacim için min(LCL payı, bir konteyner daha); `basis` tam konteyner yoksa `lcl`, varsa `fcl`; `containers` kapladığı 40HC yeri (numeric). Miktar eşiğin altındaysa en düşük eşikli kademe fiyatı uygulanır |
| `start_conversation(p_supplier_company) → uuid` | alıcı | varsa mevcut konuşmayı döndürür |
| `start_conversation_from_rfq(p_rfq) → uuid` | tedarikçi | yalnız açık talep için |
| `send_message(p_conversation, p_body, p_lang, p_client_id, p_kind default 'text', p_product, p_rfq, p_attachment_path, p_attachment_meta) → messages` | katılımcı | `client_id` aynıysa mevcut satırı döndürür (tekrar gönderim güvenli) |
| `mark_conversation_read(p_conversation)` | katılımcı | okunmamış sayacını sıfırlar |
| `send_quote(p_conversation, p_quote jsonb, p_items jsonb) → uuid` | tedarikçi | teklif + kalemler + `kind='quote'` mesajı. `p_quote`: `{incoterm, origin_port, dest_port, lead_time_days, valid_until, payment_terms, notes, freight_usd, rfq_id}`; `p_items`: `[{product_id, description, qty, unit, unit_price_usd, cbm}]`. FOB/EXW'de `freight_usd` > 0 reddedilir (`invalid_input`, details `freight_usd`) |
| `respond_quote(p_quote, p_accept) → uuid` | alıcı | kabul: sipariş + olay + sistem mesajı + bildirim, sipariş id döner; ret: null |
| `withdraw_quote(p_quote)` | tedarikçi | yalnız `sent` iken |
| `advance_order(p_order, p_status, p_note, p_attachment_path, p_vessel, p_bl_number)` | role göre | geçişler: tedarikçi `confirmed→proforma_sent`, `payment_confirmed→in_production→ready_to_ship→shipped→in_customs`; alıcı `shipped/in_customs→delivered`; iki taraf `shipped` öncesi `cancelled` |
| `report_payment(p_order, p_method, p_amount_usd, p_reference, p_proof_path) → uuid` | alıcı | `proforma_sent` ise durumu `payment_reported` yapar; tutar kalan bakiyenin %10 fazlasını aşamaz (`invalid_input`, details `amount_usd`) |
| `confirm_payment(p_payment)` | tedarikçi | `paid_usd` güncellenir, durum `payment_confirmed` |
| `submit_review(p_order, p_rating, p_comment)` | alıcı | yalnız `delivered` |
| `save_product(p_id, p_product jsonb, p_tiers jsonb, p_images jsonb) → jsonb` | tedarikçi | ürün + fiyat kademeleri + görseller tek işlemde; `p_id` null ise oluşturur. Kademe ve görsel listeleri tam küme olarak eşitlenir (ilk görsel kapak). Döner: `{id, slug, status, removed_paths}`; hata `invalid_input` (`details` = alan), kademesiz yayında `no_price` |
| `resolve_duty(p_hs_code, p_category default null) → jsonb` | herkes | GTİP için uygulanacak vergi oranı ve dayanağı (önek → fasıl → varsayılan); `estimate_landed_cost` ile aynı kaynak |

Halka açık görünümler: `supplier_directory` (tedarikçi vitrini alanları), `rfq_board` (açık
talepler; alıcı kimliği yok, yalnız eyalet + doğrulanmış mı).

Depolama kovaları: `catalog` (halka açık; `<company_id>/…`), `company` (halka açık; logo/kapak),
`chat` (özel; `<conversation_id>/…`), `docs` (özel; `<order_id>/…`). Görseller yüklenmeden önce
istemcide iki boyuta küçültülür: `ad.jpg` (≤1280 px) ve `ad-thumb.jpg` (≤360 px).

Realtime: `messages`, `conversations`, `notifications`, `orders`, `order_events`, `payments`, `quotes`
(RLS'e tabi `postgres_changes`). İş saat dilimi America/Caracas
(`private.business_today()`): teklif geçerliliği buna göre biter.

### 2.3 Web'in sunduğu uçlar (uygulama da kullanır)

- `POST /api/translate` — gövde `{message_id}` ya da `{rfq_id}`, başlık `Authorization: Bearer <supabase access token>`.
  Claude API ile çevirir, `translations` alanına yazar. `ANTHROPIC_API_KEY` yoksa `503 {error:"translation_unavailable"}`;
  arayüz bu durumda orijinali gösterir, sahte çeviri üretmez.
- `POST /api/fx/refresh` — `CRON_SECRET` ile; BCV resmi kurunu çekip `fx_rates`'e yazar.

### 2.4 Yerel ortam

```
export PATH="$HOME/flutter/bin:$HOME/.orbstack/bin:$HOME/.local/bin:/opt/homebrew/bin:$PATH"
supabase start        # API http://127.0.0.1:59321 · DB 59322
```
Demo hesapları (şifre `Trato2026!`): `comprador@trato.test`, `proveedor@trato.test`, `admin@trato.test`.

## 3. Tasarım dili

Hedef: işini bilen bir ticaret aracı. Açılış sayfası pazarlama sayfası değil, pazarın
kendisidir: arama, kategoriler, son talepler, ürünler. Sayfaya gelen kişi
ilk ekranda fiyat, liman, gün ve m³ görür.

### Yapılmayacaklar (kullanıcı bunları "yapay zekâ işi" diye reddediyor)

Neon/parıltı, degrade lekeler, cam efekti, perspektif ızgara, HUD köşeleri, harf aralıklı
büyük harf mono etiketler, "01 —" numaralı başlıklar, sayan sayaçlar, dev slogan + üç ikonlu
özellik kartı düzeni, emoji ikon, mor-mavi degrade, her şeyi yuvarlak hap yapan köşeler,
"Dünyayı birbirine bağlıyoruz" tipi boş cümleler, editoryal serif "haber sitesi" görünümü,
krem/bakır palet. Hazır UI kiti görünümü (shadcn varsayılanları, Material varsayılanları) da yok.

### Yapılacaklar

- **Yoğun ve somut.** Tablolar, fiyat kademeleri, liman kodları, gün sayıları. Boşluk bilgi
  ayırmak için kullanılır, gösteriş için değil. Metin somut: sıfat yerine rakam.
- **Tek yazı ailesi: Archivo** (değişken; `wdth` ekseni). Başlıklar wdth 100–112, ağırlık
  600–700. Veri/etiket satırları wdth 80–88 (dar), `tabular-nums`. Mono yazı yok.
  Archivo Latin Amerika (Omnibus-Type, Arjantin) çıkışlıdır; ñ, ğ, ş, ı, İ tamdır. Web'de
  kendi sunucumuzdan (next/font), uygulamada pakete gömülü.
- **Renk** (yalnız değişkenlerden kullanılır):
  - `ink` #13211C · `ink-2` #4A5852 · `ink-3` #7C8782
  - `paper` #FFFFFF · `ground` #F2F4F1 · `line` #D9DDD7
  - `sea` #0F5C4D (marka, birincil eylem) · `sea-deep` #0A4238 · `sea-wash` #E3EFEA
  - `tag` #FFD23F (yalnız fiyat etiketi ve "puesto en Venezuela" vurgusu) · `tag-deep` #7A5B00
  - `signal` #D9432F (uyarı, son gün, okunmamış) · `ok` #1F8A4C
  - Koyu tema: uygulamada var, web'de v1'de yok.
- **Biçim.** Köşe yarıçapı 4 px (kart/girdi), 2 px (etiket). 1 px çizgi; gölge yalnız açılır
  katmanlarda. Düğmeler dikdörtgen, dolu `sea` ya da çizgili.
- **İmza ögeleri** (özgünlük buradan gelir, her iki istemcide aynı):
  1. *Fiyat etiketi*: FOB fiyatı sade yazı; indirilmiş maliyet sarı `tag` zeminli, sol
     kenarı çentikli küçük etiket içinde: "≈ $4,82 puesto en La Guaira".
  2. *Hacim çubuğu*: 40HC'nin yandan görünüş oranında (yaklaşık 5:1) dikdörtgen; siparişin
     ya da teklifin m³'ü dolu `sea`, boş kısım oluklu sac çizgili (ince dikey çizgiler).
     Yalnız indirilmiş maliyet dökümünde ve teklif formunda, yükün bir 40HC'de ne kadar yer
     tuttuğunu göstermek için kullanılır (ortak konteyner panosu yoktur).
  3. *Rota şeridi*: `Mersin ──── 24 días ──── La Guaira` tek satır, liman kodlarıyla.
  4. *Teklif kartı*: sohbet içinde proforma gibi duran kalem tablosu; kabul düğmesi kartın içinde.
  5. *Sipariş çizelgesi*: yatay (masaüstü) / dikey (mobil) durak çizgisi; tamamlanan
     duraklar dolu, şimdiki durak `tag` halkalı.
- **Görsel.** Gerçek ürün fotoğrafları (`seed/` altında, lisansı `CREDITS.md`'de). Çizim,
  stok illüstrasyon, yapay görsel yok. Görsel yoksa düz `ground` zemin + ürün adı.
- **Logo.** Küçük harf "trato" (Archivo wdth 112, 700) + solunda çentikli etiket biçimi
  (imza öge 1 ile aynı şekil). Geçici; tek SVG dosyasında dursun.
- **Dil.** Arayüz es (varsayılan), tr, en. Metinler sözlük dosyalarından; koda gömülü metin yok.
  İspanyolca Venezuela kullanımıyla (usted hitabı, "cotización", "solicitud", "contenedor",
  "flete", "nacionalización"). Sayı biçimi es: 1.234,56 · tarih: 5 dic 2026.

### Platform uyumu

- **Web**: 360 px'ten 1440 px'e. Mobilde alt gezinme çubuğu (Inicio, Solicitudes, Mensajes,
  Pedidos, Cuenta), masaüstünde üst çubuk + sol filtre sütunu. Mesajlar masaüstünde iki
  sütun (liste + sohbet), mobilde tek. PWA manifest'i ile kurulabilir.
- **Uygulama**: tek kod, üç düzen. <600 dp alt gezinme; 600–1100 dp gezinme rayı; >1100 dp
  kalıcı yan menü + ana/detay bölmeleri (mesajlarda üç bölme: liste, sohbet, bağlam: ürün/teklif/sipariş).
  Masaüstü: ⌘/Ctrl+K arama, Enter gönder / Shift+Enter satır, sağ tık menüsü, fareyle
  üzerine gelme durumları, en küçük pencere 900×600, macOS menü çubuğu. Mobil: aşağı çek-yenile,
  dokunma hedefi ≥44 dp, çevrimdışı şeridi.

## 4. Ajan kuralları

- Yalnız sana verilen klasörde çalış. Şema dosyasını (`20261205000001_schema.sql`) değiştirme;
  eksik/yanlış bulursan raporunda yaz.
- Disk dar (≈6 GB boş). Ağır adımdan önce `df -h ~` bak. iOS/Android derlemesi yapma.
  Gereksiz derleme çıktısını sil. Yeni Docker imajı çekeceksen boyutunu raporla.
- `flutter analyze` bu makinede Türkçe karakterli yolda çöküyor; `dart analyze` kullan.
- `git commit` yapma; yönetici yapar.
- Dış servislere kullanıcıya/projeye ait kişisel bilgi gönderme; User-Agent genel olsun.
- Bitirince `docs/status/<alan>.md` (backend, web, app, seed) dosyana yaz: ne yapıldı, nasıl doğrulandı
  (komut + sonuç), ne eksik kaldı, sözleşmeden nerede sapıldı ve neden. Doğrulamadığın şeyi
  "çalışıyor" diye yazma.
