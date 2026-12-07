# Arka uç (supabase/, seed/load.mjs, tool/) — 5 Ara 2026

## Durum

`tool/check.sh` yeşil: oran tohumunu üret → `supabase db reset` → `supabase test db`
(**6 dosya, 199 pgTAP testi, PASS**) → yükleyici örnek katalogla iki kez (ikinci çalıştırmada satır
sayıları değişmiyor) → reset + gerçek `seed/catalog.json` → tipler. Supabase yerelde çalışır durumda
ve **gerçek katalogla yüklü** (15 şirket, 48 ürün, 8 talep, 6 konuşma, 6 teklif, 4 sipariş, 3 konteyner).

## İkinci dalga (araştırma verisi, hız sınırı, zamanlayıcı, my_context)

Migration'lar `…12_research_rates`, `…13_rate_limits_cron_context`; tohum `supabase/seed_rates.sql`
(**üretilir**: `node tool/gen-reference-seed.mjs`, girdi `docs/research/duty_rates.json`,
`freight.json` + betikteki alt kalem listesi). Var olan RPC imzaları değişmedi; yalnız alan eklendi.

**Vergi çözümü** (`private.duty_resolve`, tek yer): ürün `hs_code`'una **en uzun önek** eşleşmesi
(`duty_rates_hs`, 4/6 hane) → `'hs'`; yoksa fasıl (hs_code ilk 2 hane, yoksa kategori `hs_chapter`)
→ `'chapter'`; yoksa %15, aralık 0–40, güven `'none'` → `'default'`. Aralık: fasılda p10–p90,
önekte kaynakta geçen aralık (ör. 1905 → 20–40). Tercihli anlaşma ve muafiyetler hesaba
**katılmaz**. IVA tabanı = CIF + vergi + Tasa por Determinación del Régimen Aduanero (%1, CIF) —
formül zaten böyleydi, değişmedi.

**Yeni tablo/sütunlar**: `duty_rates_hs(hs_prefix pk, ad_valorem_pct, range_low, range_high,
confidence, source, note jsonb, updated_at)` (herkes okur, admin yazar); `duty_rates` +
`range_low, range_high, confidence, source`; `freight_rates` + `usd_low, usd_high, as_of (metin,
'2026-11'), confidence, source` — `usd` aralığın ortası (40HC 7.300 $, 20DC 6.525 $; **vekil, güven
low**: Türkiye çıkışlı kaynaklı fiyat bulunamadı). `confidence` ∈ `low|medium|high`.

**`estimate_landed_cost` yeni alanlar**: `duty_basis` ('hs'|'chapter'|'default'), `duty_hs_prefix`,
`duty_range_low`, `duty_range_high`, `duty_confidence` ('low'|'medium'|'high'|'none'),
`total_usd_low`, `total_usd_high`, `per_unit_usd_low`, `per_unit_usd_high` (yalnız vergi oranı
aralığın uçlarına çekilerek; navlun ve diğer kalemler aynı), `freight_confidence`, `freight_as_of`.
`hs_chapter` artık çözülen fasıl; `duty_estimated` = `duty_basis = 'default'`.
**`list_products`** dönüşünün sonuna `duty_confidence text` eklendi (fonksiyon düşürülüp aynı
parametrelerle yeniden oluşturuldu).

**Katalogda 'hs' eşleşmesi alan 16 ürün** (48'den): harina-de-trigo-50kg 110100→1101 %20 ·
aceite-de-oliva-5l 150920→1509 %10 · espagueti-500g 190219→1902 **%40** · crema-manos-100ml
330499→3304 %18 · champu-400ml 330510→3305 %18 · caja-plastica-apilable-60l 392310,
bolsas-polietileno-camiseta 392321, preforma-pet-28g 392330 →3923 %18 · recipientes-plasticos-set
392410, cubo-basura-pedal-30l 392490 →3924 %18 · vajilla-porcelana-24p 691110→6911 %20 ·
olla-industrial-40l, chafing-dish-9l, gastronorm-gn11-65 732393→7323 %18 · pastillas-freno-delanteras
870830, amortiguador-delantero 870880 →8708 %18 (low). 31 ürün fasıl oranı alır; **1 ürün varsayılan**
(toallitas-humedas-80, 560392: fasıl 56 araştırmada yok).

**`duty_rates_hs` içeriği (34 önek, yalnız araştırma md'sinde açıkça geçenler)**: 040390 40 · 0902 30 ·
1006 40 · 1101 20 · 1507 20 (low) · 1509 10 · 1512 20 (low) · 1701 40 · 1806 24 · 1902 40 ·
1905 20 (20–40) · 190531 40 · 2103 20 (20–40, low) · 2202 20 (20–40, low) · 220210 40 · 2523 4 ·
3303–3307 18 · 3923/3924/3926 18 · 5407 26 · 6911 20 · 7005 10 · 7010 30 (low) · 7013 18 · 7318 16 ·
7323 18 · 8703 20 (20–40, low) · 8704 20 (low) · 8708 18 (low). Yalnız aralık verilip tek oran
verilmeyenler (0406, 4011, 4818–4820, 5208, 6907, 9018, 0713, 3402) alınmadı.

**Hız sınırı** (kullanıcı başına, `private.rate_events` + kayan pencere; kilitsiz, sınırda iki
eşzamanlı istek birlikte geçebilir): `send_message` 30/dk (tetikleyici; aynı `client_id` tekrarı
sayılmaz), yeni konuşma (`start_conversation` + `start_conversation_from_rfq` ortak) 20/saat — mevcut
konuşmayı döndürmek sayılmaz, `send_quote` 30/saat, `rfqs` insert 10/gün (tetikleyici). Aşımda
**`rate_limited` (P0001)**, `details` = eylem (`send_message|start_conversation|send_quote|rfq_insert`),
`hint` = pencere saniye. Service role (auth.uid() yok) sınırsız.

**Zamanlayıcı**: `pg_cron` yerel imajda var; `cron.job` `trato-maintenance` `*/10 * * * *` →
`select public.run_maintenance()`. `run_maintenance` artık: süresi geçen teklif/talep → `expired`,
kesim günü geçmiş açık konteyner → `closed`, kesime ≤3 gün kalan konteynerdeki alıcıya konteyner
başına **bir kez** `container_closing`, 2 günden eski hız olaylarını siler. Dönüş
`{quotes_expired, rfqs_expired, containers_closed, container_notices, rate_events_purged}`;
ikinci çalıştırma sıfır döner (test edildi). İlk zamanlanmış çalışma doğrulandı: `cron.job_run_details` 16:50 UTC `succeeded`.

**`my_context() → jsonb`** (anon + authenticated; her açılışta):
```
{ "email": "comprador@trato.test" | null,
  "profile": { profiles satırının tüm sütunları } | null,   // null → kayıt tamamlama ekranı
  "company": { companies satırının tüm sütunları } | null,  // admin'de null
  "unread_messages": 3,          // kendi tarafındaki buyer_unread/supplier_unread toplamı
  "unread_notifications": 5 }    // read_at null bildirimler
```
Oturum yoksa `{email:null, profile:null, company:null, unread_messages:0, unread_notifications:0}`.

**Yeni testler**: `05_research_rates` (30: tohum, 190219 > 1902 > fasıl 19 > kategori faslı >
varsayılan, elle hesaplı aralık uçları %30/%33/%36, navlun güveni, list_products = estimate, yazma
yetkisi), `06_limits_context` (23: my_context 4 durum + sayaçlar, dört hız sınırı, tekrar gönderimin
sınırda da çalışması, bakımın idempotentliği, cron işi).

**Görseller**: `seed/images` 124 ürün + 22 kategori dosyası var; ancak `catalog.json` ürünlerinde
`images: []` ve tedarikçilerde `logo: null` — içerik ajanı yolları yazınca yükleyici yükler.
Kategori görselleri yüklendi (11/12; `repuestos-automotrices.jpg` yok → uyarı, yükleme sürdü).
Örnek katalog bilerek bir var + bir yok görsel içerir; yükleyici eksik olanı atlayıp devam ediyor
(check.sh çıktısında doğrulandı).

## Dalga 4 (doğrulama isteği, admin kuyruğu/özeti, bildirim yükleri)

Migration `20261205000015_verification_admin.sql`, `supabase migration up --local` ile canlıya
uygulandı (reset yok). `supabase test db`: **8 dosya, 258 test, PASS** (üç kez art arda).
Tipler yeniden üretildi. `tool/check.sh` çalıştırılmadı.

### Yeni sütunlar
- `companies.verification_requested_at timestamptz` (istemci yazamaz).
- `company_private.verification_request_note text` — şirketin istek notu (sahip okur; yazma yalnız
  RPC). `company_private.verification_note` = **admin notu**.

### `request_verification(p_note text default null) → void`
Şirket sahibi (tedarikçi ya da alıcı). `none`/`rejected` → `pending`, `verification_requested_at = now()`,
not `verification_request_note`'a. Hatalar: `not_onboarded` (42501), `already_requested` (P0001;
`details` = mevcut durum, pending/verified iken), `missing_company_details` (P0001; `company_private`
`legal_name` ve `tax_id` dolu değil — sahibi bunları `company_private` tablosuna doğrudan yazabilir),
`body_too_long` (22023, not > 2000).

### `admin_set_verification` (imza aynı)
Artık şirket sahibine `verification_result` bildirimi üretir.

### Görünüm `admin_verification_queue` (yalnız admin)
Definer + `security_barrier`, satırlar yalnız `is_admin()` iken döner (admin olmayana 0 satır; anon'a
yetki yok). Tüm şirketler; kuyruk için `?verification=eq.pending&order=verification_requested_at`.
Sütunlar: `id, kind, name, slug, country, region, city, about, logo_path, website, founded_year,
employees_range, export_since, certifications, main_port, verification, verified_at,
verification_requested_at, created_at, legal_name, tax_id, address, verification_request_note,
admin_note, product_count, active_product_count, owner_email, owner_name, owner_phone`.

### `admin_overview() → jsonb` (yalnız admin; değilse `not_admin`)
```
{ "companies": { "total", "by_kind": {supplier, buyer},
                 "by_verification": {none, pending, verified, rejected},
                 "supplier_by_verification": {…}, "buyer_by_verification": {…} },
  "active_products": n, "open_rfqs": n (open ve süresi geçmemiş),
  "orders": { "total": n, "<durum>": n, … }   // yalnız var olan durumlar anahtar olur
  "open_containers": n, "generated_at": ts }
```

### Bildirim yükleri (`notifications.payload`)
Tek yerde tamamlanır: `notifications` BEFORE INSERT tetikleyicisi (`private.notifications_enrich`),
yükte `order_id` / `quote_id` / `container_id` varsa eksik kimlikleri ekler; üretenin yazdığı anahtar
korunur. `counterparty_*` bildirimin **alıcısına göre** karşı şirkettir. Dalga 4 öncesi oluşmuş
satırlar geriye dönük doldurulmadı (eski satırlarda yalnız "üretilen" sütunu vardır).

| kind | alıcı | yükteki anahtarlar |
|---|---|---|
| `quote_received` | alıcı | quote_id, conversation_id, supplier_company_id, supplier_name, total_usd, rfq_id(null), quote_status, rfq_title, counterparty_company_id, counterparty_name |
| `rfq_quote` | alıcı | `quote_received` ile aynı; `rfq_id` ve `rfq_title` dolu |
| `quote_accepted` | tedarikçi | quote_id, conversation_id, buyer_company_id, total_usd, order_id, order_number, number, status (sipariş), paid_usd, quote_status, rfq_id, rfq_title, counterparty_company_id, counterparty_name |
| `quote_declined` | tedarikçi | quote_id, conversation_id, buyer_company_id, total_usd, order_id(null), quote_status, rfq_id, rfq_title, counterparty_* |
| `order_status` | işlemi yapmayan taraf (sistemse iki taraf) | order_id, order_number, number, status (yeni), previous_status, conversation_id, quote_id, total_usd, paid_usd, counterparty_* |
| `payment_reported` | tedarikçi | payment_id, order_id, order_number, number, amount_usd, method, conversation_id, quote_id, status, total_usd, paid_usd, counterparty_* |
| `payment_confirmed` | alıcı | payment_id, order_id, order_number, number, amount_usd, conversation_id, quote_id, status, total_usd, paid_usd, counterparty_* |
| `container_closing` | paylı alıcılar (konteyner başına bir kez) | container_id, container_code, code, origin_port, dest_port, cutoff_date, days_to_cutoff, my_reserved_cbm |
| `verification_result` | şirket sahibi | company_id, company_name, status (`verified`/`rejected`/`pending`/`none`), note (admin notu, null olabilir) |

Hedef önerisi: `conversation_id` → sohbet; `order_id` → sipariş; `container_id` → konteyner;
`verification_result` → hesap/doğrulama sayfası. `number` eski anahtardır; yeni kod `order_number` kullansın.

### Testler (`08_wave4`, 26)
İstek kuralları (şirketsiz, unvan/vergi no eksik, tekrar, rejected sonrası yeniden), istek tarihinin
istemciden yazılamaması, kuyruğun admin dışına kapalı olması (0 satır / anon 42501), kuyruk
alanları, admin_overview yetkisi ve alanları, sonuç bildirimi; uçtan uca teklif → sipariş → ödeme →
bakım akışında her bildirim türünün yük alanları ve alıcıya göre karşı şirket.
Ayrıca `07_wave3`'teki dilim sırası testi tek işlemde aynı `now()` yüzünden kararsızdı; fikstür
düzeltildi (görünümde değişiklik yok: gerçekte paylar farklı zamanlarda oluşur, eşitlikte `id` sırası).

## Dalga 3 (web istemcisi ekleri, görsel lisansı ve boyutu, referans verisi)

Migration `20261205000014_wave3.sql` canlı veritabanına `supabase migration up --local` ile uygulandı
(**reset yok, veri korundu**). Yükleyici reset'siz yeniden çalıştırıldı (görseller üzerine yazıldı).
`supabase test db`: **7 dosya, 232 test, PASS**. Tipler yeniden üretildi. **`tool/check.sh` bu turda
çalıştırılmadı** (reset yaptığı için).

### `list_products` — yeni parametre ve sütun
İmza: `list_products(p_dest_port text default 'VELAG', p_query text default null, p_category text default null, p_supplier text default null, p_sort text default 'relevance', p_limit int default 24, p_offset int default 0, p_ids uuid[] default null)`.
- `p_ids` verilirse yalnız o ürünler (sohbetteki ürün kartları). Bu modda durum süzgeci kalkar,
  görünürlüğü RLS belirler (anon/başkası taslağı yine görmez; sahibi kendi taslağını görür).
  Diğer süzgeçler ve sıralama aynen uygulanır.
- Dönüşün sonuna `company_avg_response_minutes int` eklendi (sütun sırası: …, `total_count`,
  `duty_confidence`, `company_avg_response_minutes`).
- Eski çağrılar (adlandırılmış parametrelerle) aynen çalışır.

### `product_detail(p_slug text, p_dest_port text default 'VELAG') → jsonb | null`
security invoker, anon çağırabilir. Bulunamaz/görünmezse `null`. Biçim:
```
{
  "product":  { products satırı, "search" hariç },
  "category": { id, slug, name, hs_chapter, parent: {id, slug, name} | null },
  "images":   [ { id, path, thumb_path, sort, credit: {title, author, license, license_url, source_url} | null } ],  // sort sırasıyla
  "tiers":    [ { min_qty, unit_price_usd, landed_unit_usd, landed_unit_usd_low, landed_unit_usd_high, freight_included } ],  // min_qty artan; her kademe kendi min_qty'sinde
  "company":  { supplier_directory satırı (id, name, slug, region, city, about, logo_path, …, avg_response_minutes, rating_avg, rating_count, product_count, category_slugs, min_lead_time_days) },
  "landed":   estimate_landed_cost(ürün, MOQ, p_dest_port) tam dökümü | null (kademe yoksa),
  "more_from_supplier": [ en fazla 6 list_products satırı (en yeni önce, ürünün kendisi hariç) ]
}
```
`thumb_path` = `path`'in uzantısından önce `-thumb` (ör. `…/espagueti-500g-1-thumb.jpg`).
Gerçek veride espagueti için yanıt ~7,5 KB, ~20 ms (yerel).

### `container_board.slices jsonb`
`[{"cbm": 4.2, "mine": false}, …]` — oluşturulma sırasıyla, iptal edilen paylar hariç, alıcı kimliği
yok; `mine` geçerli kullanıcının şirketinin payıysa true (anon'da hep false). Sütun görünümün sonuna eklendi.

### `conversations.last_message_translations jsonb not null default '{}'`
Son mesajın `translations` alanı. Mesaj eklenince tetikleyici yazar; mesajın `translations` alanı
sonradan güncellenirse (çeviri ucu, service role) ve o mesaj konuşmanın son mesajıysa konuşmaya
eşitlenir (eski mesajların çevirisi önizlemeyi değiştirmez). Mevcut konuşmalar dolduruldu.
Realtime `conversations` yayınında olduğu için güncelleme istemciye düşer.

### Görsel lisansı
- `product_images.credit jsonb` ve `categories.image_credit jsonb`:
  `{title, author, license, license_url, source_url}` (null olabilir).
- Yükleyici `seed/credits.json`'dan (`file` alanı = katalogdaki görsel yolu) doldurur. Şu an 65 ürün
  görseli + 12 kategori görselinin hepsinde credit var; lisanslar: CC BY-SA 4.0 (24), CC BY-SA 3.0 (11),
  CC0 (11), Public domain (9), CC0 1.0 (3), CC BY 2.5 (2), CC BY-SA 2.0 (2), CC BY 2.0, CC BY-SA 2.5,
  CC BY-SA 3.0 de. Arayüz CC BY / BY-SA olanlarda `author` + `license` (+ `license_url`) göstermeli.

### Görsel boyutu
Yükleyici yüklemeden önce `sips` ile yeniden sıkıştırır (geçici klasörde; `seed/images` değişmez,
klasör sonunda silinir; sips yoksa özgün dosya). Tam boy: uzun kenar ≤1280, hedef ≤180 KB (JPEG
kalitesi 82→35 kademeli düşer; yetmezse kenar %80'e iner). Küçük: ≤360 px, ≤25 KB (kendi `-thumb`
dosyasından; yoksa ana görselden üretilir). Zaten küçükse yeniden kodlanmaz.

| | dosya | önce ort. / en büyük | sonra ort. / en büyük (depoda) |
|---|---|---|---|
| tam boy | 77 | 305 KB / 624 KB | **145 KB / 179 KB** |
| küçük | 77 | 27 KB / 58 KB | **20 KB / 24 KB** |

Hedefi aşan dosya yok. (catalog.json artık 42 üründe 65 görsel ve 12 kategori görseli içeriyor; tedarikçi logoları hâlâ yok.)

### `reference_data() → jsonb`
security invoker, anon çağırabilir. Biçim:
```
{
  "ports": [ ports satırları (code, name, country, role, lat, lng, sort) — role, sort sırasıyla ],
  "categories": [ { id, slug, name, hs_chapter, image_path, image_credit, sort, product_count,
                    children: [ aynı alanlar (children hariç) ] } ],   // yalnız kök kategoriler; ağaç 2 düzey
  "fx": { base, quote, rate, source, fetched_at } | null,
  "constants": { usable_cbm: {"20DC": 28, "40HC": 68}, landed_container_type: "40HC", default_dest_port: "VELAG",
                 insurance_pct: 0.5, customs_fee_pct: 1, iva_pct: 16, default_duty_pct: 15, default_duty_range: [0, 40],
                 locales, units, employees_ranges, order_statuses, payment_methods, incoterms,
                 rate_limits: {send_message_per_minute: 30, start_conversation_per_hour: 20, send_quote_per_hour: 30, rfq_per_day: 10} },
  "generated_at": timestamptz
}
```
`product_count` = kategorideki aktif ürün sayısı. Gerçek veride yanıt ~8,5 KB.

### Testler (`07_wave3`, 33)
p_ids süzgeci ve RLS, `company_avg_response_minutes`, eski çağrının aynı kalması; product_detail
(null durumları, görsel sırası/thumb/lisans, kademe maliyeti = estimate(min_qty), landed = MOQ
dökümü, vitrin, 6 ürün ve kendisinin hariç olması); slices (sıra, mine, iptal hariç, kimlik yok);
önizleme çevirisinin eşitlenmesi (yeni mesaj, eski mesaj, son mesaj); reference_data (limanlar,
ağaç, ürün sayısı, kur, sabitler).

Not: `04_concurrency` testi dblink ile gerçek (commit edilen) bir `LOCK-TEST` konteyneri ve iki test
kullanıcısı oluşturup test sonunda siler; canlı veritabanında birkaç yüz milisaniye görünebilir.

## Yerel bağlantı

| | |
|---|---|
| API | `http://127.0.0.1:59321` (REST `/rest/v1`, Auth `/auth/v1`, Storage `/storage/v1`, Realtime `/realtime/v1`) |
| DB | `postgresql://postgres:postgres@127.0.0.1:59322/postgres` |
| anon (JWT) | `eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0` |
| publishable | `sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH` |
| service role | dosyaya yazılmadı: `supabase status -o json` → `SERVICE_ROLE_KEY` (JWT) ya da `SECRET_KEY` (`sb_secret_…`). Yalnız sunucuda (web API uçları, yükleyici). |

Anahtarlar Supabase CLI'nin yerel demo anahtarlarıdır; `supabase status -o env` ile her zaman okunabilir.
Demo hesaplar (şifre `Trato2026!`): `comprador@trato.test` (b1), `proveedor@trato.test` (s1),
`admin@trato.test` (seed.sql); katalogdaki diğer şirketler kendi `@trato.test` e-postalarıyla.

## Yapılanlar

**config.toml**: studio, inbucket (local_smtp), analytics(+vector), edge_runtime, s3 protokolü,
storage vector, pooler kapalı; realtime açık. Auth: e-posta kaydı açık, onay kapalı,
`site_url = http://127.0.0.1:3100`, yönlendirme: `http://127.0.0.1:3100`, `http://localhost:3100`,
`io.trato.app://login-callback` (uygulama ajanı farklı şema kullanıyorsa söylesin).

**Migration'lar** (`supabase/migrations/`, şema dosyası değiştirilmedi):

| dosya | içerik |
|---|---|
| `…02_helpers` | eklentileri `extensions` şemasına taşıma, `private` şeması, `l10n`, `current_company_id/kind`, `current_account_role`, `is_admin`, RLS yardımcıları, `order_number_seq` |
| `…03_triggers` | `updated_at`, `products.search` (es+tr+en başlık A, açıklama B, hs_code C; unaccent + `simple`), teklif toplamları, `rfqs.quote_count`, `TRT-YY-000001`, `reserved_cbm`, puan ortalaması, `avg_response_minutes`, konuşma son mesaj/okunmamış, bildirimler |
| `…04_rls` | 24 tabloda RLS + tablo/sütun yetkileri (aşağıda) |
| `…05_landed_cost` | `private.landed_calc` (formül tek yer), `estimate_landed_cost`, `list_products` |
| `…06_rpc_accounts_messaging` | `complete_onboarding`, `admin_set_verification`, `start_conversation`, `start_conversation_from_rfq`, `send_message`, `mark_conversation_read` |
| `…07_rpc_trade` | `send_quote`, `respond_quote`, `withdraw_quote`, `advance_order`, `report_payment`, `confirm_payment`, `reserve_container_slot`, `cancel_container_slot`, `submit_review`, `run_maintenance`, `refresh_conversation_stats` |
| `…08_views` | `supplier_directory`, `rfq_board`, `container_board`, `supplier_reviews` |
| `…09_storage_realtime` | kovalar `catalog`, `company` (açık), `chat`, `docs` (özel) + politikalar; realtime yayını |
| `…10_grants` | tüm işlevlerden EXECUTE alınır, hedefli verilir |
| `…11_indexes` | şemada eksik FK/sorgu indeksleri |

**Erişim özeti**
- Herkes (anon dahil): referans tablolar, tedarikçi şirketleri, aktif ürün + görsel + kademe,
  `shared_containers`, 4 görünüm, `list_products`, `estimate_landed_cost`.
- Alıcı şirketi: sahibi, admin, ortak konuşması olan tedarikçi. `company_private`: sahibi + admin.
- Konuşma/mesaj/teklif/kalem/sipariş/olay/ödeme: yalnız iki taraf (admin dahil değil).
  Konteyner payı: sahibi + admin. Bildirim: sahibi (okundu işareti ve silme).
- Profil: kendisi, admin ve konuşma karşı tarafı (sohbette ad/WhatsApp için).
- İstemci doğrudan yazabilir: `products`, `product_images`, `price_tiers` (kendi şirketi),
  `rfqs` (alıcı; `quote_count`, `translations`, `expires_at` hariç), `favorites`, `profiles`
  (ad/telefon/whatsapp/dil/data_saver), `companies` (vitrin alanları; doğrulama/puan/tür hariç),
  `company_private` (vergi no/unvan/adres), `notifications.read_at`. Admin: referans tablolar ve
  `shared_containers` ekleme/güncelleme. Diğer her şey yalnız RPC.

**Tohum** (`supabase/seed.sql` + üretilen `supabase/seed_rates.sql`): 7 liman (koordinatlı), 24
navlun oranı ve 42 fasıl + 34 GTİP öneki (ikinci dalga: araştırma verisinden, yukarıya bakın; `note`
es/tr/en "tahmini"), BCV kuru, demo admin. **BCV kuru çekildi**: `ve.dolarapi.com/v1/dolares/oficial` →
935,4819 Bs/USD (fechaActualizacion 2026-12-04).

**Yükleyici** (`seed/load.mjs`, `seed/package.json`, `seed/catalog.sample.json`):
`node seed/load.mjs [--sample | --file x.json]`. Kullanıcılar admin API ile; kayıt tamamlama,
konuşma açma, talepler (alıcı oturumuyla tablo insert'i), tüm teklif/sipariş/ödeme/konteyner
akışı **ilgili kullanıcı olarak RPC ile** kurulur. Geçmişe tarihli katalog mesajları service role
ile sabit `client_id`'yle eklenir; senaryodan sonra sipariş olayları/ödemeler geçmişe yayılır ve
`refresh_conversation_stats` sayaçları yeniden hesaplar. Senaryo (gerçek katalogla doğrulandı):
- s1→b1 **bekleyen** teklif (b1'in açık talebine yanıt, `rfq_quote`)
- s2→b1 **reddedilmiş** teklif
- s1→b1 kabul → `TRT-26-000003` **shipped** (proforma, Zelle ödeme bildirildi + onaylandı, üretim, yükleme; gemi + B/L)
- s1→b2 → `TRT-26-000001` **delivered** + 5★ · s2→b1 → `TRT-26-000002` **delivered** + 4★
- s1→b1 → `TRT-26-000004` **proforma_sent**, MER-LAG-0001'de payı var
- Konteynerler: MER-LAG-0001 17/68 m³ (%25, 20 gün), IST-PBL-0002 41,5/68 (%61, 12 gün),
  MER-LAG-0003 63,2/68 (%92,9, **kesime 3 gün**); b1'in üçünde de payı var.
- comprador@: 3 konuşma, 5 teklif, 3 sipariş, 3 konteyner payı. proveedor@: 3 konuşma, 3 sipariş, puan 5,00.

**Testler** (`supabase/tests/`):
- `01_rls` (38): A↔B konuşma/mesaj/teklif/sipariş/olay/ödeme/şirket/özel bilgi yalıtımı; doğrudan
  mesaj/sipariş insert/update reddi; doğrulama sütunu yazılamaz; anon alıcı şirketi, `company_private`,
  konuşma, `rfqs` göremez; taslak ürün gizli; tedarikçi `start_conversation` kullanamaz, konuşmayı
  doğrudan açamaz, kapalı talepten açamaz, açık talepten açar ve ancak o zaman alıcıyı görür; admin.
- `02_rpc` (62): kayıt tekrarı/rol; `send_message` tekrarında tek satır; okunmamış sayacı; teklif
  toplamı/m³; kabul → tam sipariş (numara biçimi, taraflar, olay, sistem mesajı, bildirim); süresi
  geçmiş teklif; geri çekme; tüm geçersiz geçişler; ödeme bildir/onayla; değerlendirme kuralları;
  admin konteyner açar; kapasite taşması, kapalı konteyner, iptal.
- `03_landed_cost` (39): elle hesaplı LCL (qty 250 → 2115,93 $, 8,4637 $/adet, 211.593 Bs) ve FCL
  (qty 7000 → 2×40HC, 58.681,71 $); paketlemesiz (navlun null, `freight_included:false`); %15
  varsayılan; `list_products` = `estimate_landed_cost` (MOQ); arama.
- `04_concurrency` (7): dblink ile iki gerçek oturum; ikincisi konteyner satır kilidinde bekler
  (lock timeout), kilit bırakılınca `container_full`, kalan 4 m³ ayrılır, doluluk tam 10/10.

Ek elle doğrulama (supabase-js betiği, kalıcı değil): depolama — tedarikçi kendi `catalog/<company_id>/`
klasörüne yükler, başkasınınkine ve alıcı katalog kovasına yükleyemez; `chat/<conv>/` ve
`docs/<order>/` yalnız taraflar; anon açık katalog URL'si 200, özel kova erişimi yok. Realtime —
alıcı kendi konuşmasındaki `messages` INSERT olayını aldı, ilişkisiz alıcı almadı.

## RPC hata kodları

`error.message` makine kodudur (istemci çevirir). SQLSTATE: `42501` yetki (PostgREST 401/403),
`22023` geçersiz girdi (400), `P0001` iş kuralı (400), `P0002` bulunamadı (404). Bazılarında
`error.details` ek bilgi taşır (ör. `container_full` → kalan m³, `invalid_transition` → `durum->hedef`).

| kod | SQLSTATE | nerede |
|---|---|---|
| `not_authenticated` | 42501 | tüm yazma RPC'leri |
| `not_onboarded` | 42501 | profili/şirketi olmayan kullanıcı |
| `not_buyer` / `not_supplier` | 42501 | rol uyuşmazlığı |
| `not_participant` | 42501 | konuşma/teklif/sipariş/ödeme/pay tarafı değil (yokluk da bu kodla döner) |
| `not_admin` | 42501 | `admin_set_verification` |
| `product_not_owned` | 42501 | `send_quote` başka şirketin ürünü |
| `already_onboarded` | P0001 | farklı rolle ikinci kayıt |
| `invalid_transition` | P0001 | teklif/sipariş/pay durum geçişi |
| `quote_expired` | P0001 | `respond_quote` |
| `rfq_closed` | P0001 | `start_conversation_from_rfq`, `send_quote` |
| `container_full`, `container_closed` | P0001 | ayırtma / iptal |
| `order_already_booked` | P0001 | sipariş zaten bir konteynerde |
| `order_not_payable` | P0001 | `report_payment`/`confirm_payment` uygun olmayan durum |
| `payment_already_confirmed` | P0001 | `confirm_payment` |
| `order_not_delivered`, `already_reviewed` | P0001 | `submit_review` |
| `no_price` | P0001 | `estimate_landed_cost` (kademesi olmayan ürün) |
| `invalid_role`, `invalid_locale`, `invalid_company_name` | 22023 | `complete_onboarding`, `send_message` |
| `empty_message`, `body_too_long`, `invalid_kind`, `invalid_attachment` | 22023 | `send_message` (+ `advance_order`/`report_payment` ek yolu) |
| `empty_quote`, `invalid_item`, `invalid_valid_until`, `invalid_input` | 22023 | `send_quote` (+ `respond_quote`, `report_payment`) |
| `invalid_port`, `invalid_qty`, `invalid_sort` | 22023 | maliyet / liste / teklif |
| `invalid_amount`, `invalid_cbm`, `invalid_rating` | 22023 | ödeme / ayırtma / değerlendirme |
| `product_not_found`, `rfq_not_found`, `supplier_not_found`, `container_not_found`, `company_not_found` | P0002 | |
| `already_requested`, `missing_company_details` | P0001 | `request_verification` |
| `rate_limited` | P0001 | `send_message`, `start_conversation(_from_rfq)`, `send_quote`, `rfqs` insert; `details` = eylem, `hint` = pencere (sn) |

Bozuk biçimli girdi (geçersiz uuid/tarih metni, bilinmeyen enum değeri) Postgres'in kendi kodunu
verir (`22P02` vb.).

Sistem mesajları: `kind='system'`, `body=''`, `system_event` ∈ `quote_accepted`, `quote_declined`,
`quote_withdrawn`, `order_status:<durum>`; `quote_id` dolu. Bildirim `kind`'ları: `quote_received`,
`rfq_quote` (talebe bağlı teklif), `quote_accepted`, `quote_declined`, `order_status`,
`payment_reported`, `payment_confirmed`, `container_closing` (yalnız `run_maintenance` üretir).

## Sözleşmeden sapmalar ve eklemeler

İmzalar BRIEF §2.2 ile aynı (ad ve sıra). Netleştirmeler:
- `complete_onboarding(p_role text, p_full_name text, p_company_name text, p_region text default null, p_city text default null, p_phone text default null, p_locale text default 'es') → uuid` — şirket id'si döner; aynı rolle tekrar çağrı aynı id'yi döndürür. Telefon `whatsapp`'a da yazılır. Tedarikçi `main_port` varsayılanı TRMER, alıcı VELAG.
- `list_products(p_dest_port text default 'VELAG', p_query text default null, p_category text default null, p_supplier text default null, p_sort text default 'relevance', p_limit int default 24, p_offset int default 0)` → `table(id, slug, title, image_path, category_id, category_slug, company_id, company_name, company_slug, company_verification, company_region, moq, unit, fob_port, lead_time_days, sample_available, price_moq_usd, price_best_usd, landed_unit_usd, freight_included, dest_port, transit_days, created_at, rank, total_count)`. `p_category`/`p_supplier` **slug ya da uuid** (metin); kategori alt kategorileri kapsar. `p_limit` 1–100. `landed_asc` sıralamasında navlunu bilinmeyenler sona. Arama önek eşleşmeli (`espag` → espagueti), aksan/Türkçe harf duyarsız.
- `estimate_landed_cost(p_product uuid, p_qty numeric default null, p_dest_port text default 'VELAG')` — `p_qty` null → MOQ. Sözleşmedeki alanlara ek: `freight_included`, `container_share` (cbm/usable), `customs_fee_pct`, `hs_chapter`, `duty_estimated` (fasıl tabloda yoksa true), `below_moq`, `moq`, `unit`, `product_id`, `container_type:'40HC'`, `estimate:true`. `containers` = ceil(cbm/68) (LCL'de 1). Kalemler 2 haneye yuvarlanır ve toplam, yuvarlanmış kalemlerin toplamıdır (döküm toplamı tutar); birim USD 4 hane. Navlun oranı yoksa da `freight_usd:null`.
- `list_products` ve `estimate_landed_cost` **security invoker** (diğer RPC'ler definer): yalnız herkese açık tabloları okurlar; ürün görünürlüğünü RLS belirler. Definer olsaydı taslak ürünler sızabilirdi.
- `send_message`: `p_client_id` null ise üretilir. Ek yolu `<conversation_id>/…` olmalı.
- Dönüşü belirtilmeyenler `void`: `mark_conversation_read`, `withdraw_quote`, `advance_order`, `confirm_payment`, `cancel_container_slot`, `submit_review`.
- `report_payment`: `proforma_sent`'te durumu `payment_reported` yapar; `payment_reported…ready_to_ship` arasında ek (kısmi) ödeme kaydı da kabul eder, durumu değiştirmez. `paid_usd` yalnız onaylı ödemelerin toplamı.
- `advance_order(…, 'cancelled')` siparişin konteyner payını da iptal eder.
- `start_conversation_from_rfq` mesaj eklemez; tedarikçi ilk mesajı `p_kind='rfq', p_rfq` ile atabilir. `send_quote` `rfq_id` verilirse talebin açık ve aynı alıcıya ait olmasını ister; kabul edilen teklif talebi `awarded` yapar.
- `quotes.total_usd` = Σ round(qty × fiyat, 2) + `freight_usd`.
- Okunmamış sayacı: sistem mesajı yalnız işlemi yapmayan tarafın sayacını artırır.

**Ek RPC/görünümler** (sözleşmede yok):
- `admin_set_verification(p_company uuid, p_status verification_status, p_note text default null)` — admin.
- `run_maintenance() → jsonb` — yalnız service_role; pg_cron ile 10 dakikada bir (ikinci dalgaya bakın).
- `my_context() → jsonb` — ikinci dalgaya bakın.
- `refresh_conversation_stats(p_conversation uuid default null) → int` — yalnız service_role (yükleyici).
- `public.current_company_kind()`; görünüm `supplier_reviews (id, supplier_company_id, rating, comment, created_at, buyer_region)` — `reviews` tablosu yalnız taraflara açık, halka açık yüz bu görünüm.
- Görünüm sütunları: `rfq_board` ek `category_slug, category_name, buyer_region, buyer_verified, is_mine, quoted_by_me`; `container_board` ek `origin_name, dest_name, freight_per_cbm_usd, transit_days, days_to_cutoff, available_cbm, fill_pct, participants, my_reserved_cbm`; `supplier_directory` ek `product_count, category_slugs, min_lead_time_days`.
- Depolama kovaları: `catalog`/`company` ≤8 MB görsel (jpeg/png/webp; company'de svg), `chat` ≤25 MB (görsel, pdf, xlsx/xls, docx, txt), `docs` ≤25 MB (görsel, pdf). Kategori görselleri `catalog/categories/…` (yükleyici service role ile).
- Tipler: `supabase/types/database.types.ts` (CLI çıktısı, biçimlendirilmemiş).

## Şemada bulunan eksikler (yeni migration ile çözüldü / not)

1. `pg_trgm`, `unaccent` `public`'e kurulmuştu (PostgREST'te açık işlevler) → `extensions`'a taşındı.
2. `product_images.product_id`, `quote_items.quote_id`, `quotes.rfq_id`, `messages.quote_id`, `rfqs.buyer_company_id`, `reviews.supplier_company_id`, `container_slots.(buyer_company_id|order_id)` indekssizdi → `…11_indexes`.
3. `reviews` alıcı kimliği taşıyor; halka açık okunursa alıcı sızar → tablo kapalı, `supplier_reviews` görünümü.
4. `notifications.kind` yorumundaki listeye `quote_declined` eklendi.
5. Bir siparişin birden çok konteyner payı DB kısıtıyla değil RPC ile engelleniyor (`order_already_booked`).

## Güvenlik okuması (kendi SQL'im)

- Tüm definer işlevler `search_path=''`, tam nitelikli adlar; girişte `auth.uid()` + şirket + rol/taraf denetimi (`private.require_*`). Yok/yetkisiz ayrımı yapılmaz (`not_participant`).
- `revoke execute … from public, anon, authenticated` + hedefli grant; ayrıca `alter default privileges` ile **postgres'in yeni oluşturduğu işlevler varsayılan olarak kimseye açık değil** — sonraki migration'lar kendi `grant execute`'unu yazmalı.
- `private` şeması API'de açık değil; RLS'te kullanılan yardımcılar yalnız geçerli kullanıcının kendi ilişkisini döndürür.
- Definer görünümler (`rfq_board`, `container_board`, `supplier_reviews`) `security_barrier`, alıcı id/adı içermez; `supplier_directory` `security_invoker`.
- Bilinçli açıklıklar: konuşma karşı tarafı profil telefonunu/WhatsApp'ını görür; açık talebin başlık/ayrıntı metni herkese açıktır (alıcı kendi adını yazarsa görünür).
- Hız sınırı kilitsiz sayaçla: sınır anında eşzamanlı birkaç istek geçebilir.

## Docker imajı

Yeni çekilen: `public.ecr.aws/supabase/realtime:v2.140.3` — **619 MB**. Tip üretimi postgres-meta
imajı çekmeden çalıştı. İkinci dalgada yeni imaj çekilmedi (pg_cron postgres imajında). Disk: başta 5,6 GB, şimdi ~4,2 GB boş (imaj + DB hacmi + `seed/node_modules` 9 MB).

## Eksik / sıradaki

- Katalog görselleri: `seed/images/...` henüz yok (yükleyici 12 kategori görseli için uyarı verdi; ürünlerde `images: []`). Görseller gelince `node seed/load.mjs` tekrar çalıştırılabilir (reset gerekmez).
- Gümrük: Decreto 5.198 (Ocak 2026) metni bulunamadığı için oranlara işlenmedi; muafiyet kararnameleri ve TR–VE tercihli anlaşma hesapta yok (bilinçli).
- Navlun Türkiye çıkışlı kaynaklı değil (vekil aralık, güven low); `per_unit_usd_low/high` yalnız vergi aralığını yansıtır, navlun aralığını değil.
- `catalog.json` ürün/logolarında görsel yolu yok (dosyalar `seed/images`'ta duruyor).
- Alıcı `about` metinleri katalogda düz metin → `{es}` olarak yüklendi (tr/en yok).
- Mesaj ve talep çevirileri web `/api/translate` (service role) ile yazılır; DB tarafında çeviri yok.

## 6 Ara 2026 — dayanıklılık

Düşman gözüyle iki tur: (A) eşzamanlılık — gerçek paralel psql oturumlarıyla, (B) kiracılar arası erişim — pgTAP.
Düzeltmeler yalnız `supabase/migrations/20261206000003_concurrency_hardening.sql` içinde (yeniden
çalıştırılabilir; imzalar ve hata kodları aynı). `supabase migration up --local` ile uygulandı.

**Yeniden üretilen ve düzeltilen açıklar** (önce `concurrency/run.sh` 11 FAIL → düzeltmeden sonra 25/25 OK):

| # | Yer | Yeniden üretme | Etki | Düzeltme |
|---|---|---|---|---|
| K1 | `messages_after_insert` (tüm mesaj yazan RPC'ler) | aynı konuşmaya 4 alıcı + 4 tedarikçi mesajı aynı anda → 6/8 `deadlock detected` | iki taraf aynı anda yazınca / sistem mesajı ile kullanıcı mesajı çakışınca mesaj 40P01 ile düşer | FK denetiminin KEY SHARE'i ile çakışan `FOR UPDATE` → `FOR NO KEY UPDATE` |
| K2 | `private.rate_limit` | 9 olay dolu, 10 paralel `rfqs` insert → 10'u da geçti (günlük 10 sınırı → 19) | hız sınırı paralel isteklerle aşılır | kullanıcı+eylem başına `pg_advisory_xact_lock` |
| K3a | `company_rating` tetikleyicisi | iki alıcı aynı tedarikçiye aynı anda değerlendirme → `rating_count=1`, gerçek 2 | puan/sayı kalıcı olarak yanlış | üst satırı ayrı deyimle kilitle, sonra say |
| K3b | `rfq_quote_count` tetikleyicisi | iki tedarikçi aynı talebe aynı anda teklif → `quote_count=1`, gerçek 2 | panodaki teklif sayısı yanlış | aynı |
| K4a | `cancel_container_slot` ↔ `advance_order(cancelled)` | üçüncü oturum konteyneri tutarken ikisi kuyruğa → deadlock | iptal 40P01 ile düşer | tek kilit sırası: sipariş → konteyner → pay |
| K4b | `reserve_container_slot(p_order)` ↔ `advance_order(cancelled)` | aynı düzenek → deadlock | 40P01 | `reserve` önce kendi siparişini kilitler |
| K4c | `cancel_container_slot` | aynı pay 6 paralel iptal → 6'sı da başarılı | çift "başarı" (veri bozulmuyordu) | pay kilit altında yeniden okunur → 1 başarılı, 5 `invalid_transition` |
| K5a | `complete_onboarding` aynı kullanıcı | 6 paralel çağrı → 5'i ham 23505 | çift tıklamada kayıt hatası | `insert … on conflict do nothing` + profil satırı kilidi |
| K5b | `complete_onboarding` aynı şirket adı | 6 kullanıcı aynı anda → 5'i `companies_slug_key` 23505 | kayıt olamama | slug çakışmasında rastgele ekle 5 kez yeniden dene |
| Y1 | `product_images_write`, `companies_update` RLS | eski politikayla (geri alınan işlemde) `proveedor@` başka tedarikçinin `<id>/…` dosyasını ürün görseli ve logo olarak bağladı | başka şirketin görselini sahiplenme (save_product/web bunu engelliyordu, PostgREST engellemiyordu) | `with check`: yol `<kendi company_id>/…`, `..` yok |

**Güvenli çıkanlar** (paralel sınandı): `reserve_container_slot` fazla satış yok (8×3 m³ / 10 → 3 başarılı, 9 m³);
`respond_quote` 6 paralel kabul → 1 sipariş; kabul ↔ `withdraw_quote` → tek kazanan, tutarlı; `advance_order` aynı
geçiş 6× → 1 olay; `report_payment` 4× → durum bir kez; `confirm_payment` aynı ödeme 6× → 1 onay, `paid_usd` şişmez;
`submit_review` 6× → 1; `start_conversation` / `start_conversation_from_rfq` 6× → tek sohbet, aynı id.
`reserved_cbm` için ayırtma ↔ sipariş iptali araya girmesinde kayıp güncelleme yeniden üretilemedi (değer doğru kaldı);
K4 düzeltmesiyle zaten tüm pay yazımları önce konteyneri kilitliyor.

**Testler**
- `supabase/tests/concurrency/run.sh` (+ `setup.psql`, `cleanup.psql`): 17 senaryo, 25 denetim; ayrı psql
  bağlantıları, danışma kilidiyle eşzamanlı başlatma, `pg_stat_activity` ile sıralı araya girme. Kendi verisi
  (`@conc.test`, `CONC-` konteynerler, `c0ffee00-…` kimlikler) başta ve sonda (trap) silinir; çıkış 0 = güvenli.
  Sonuç: `SONUÇ: 25 geçti, 0 kaldı`, exit 0. Sonrası sayım: kullanıcı 0, şirket 0, konteyner 0, rate_events 0.
- `supabase/tests/11_adversarial.test.sql` (146): A↔B alıcı (talep, kalem, ödeme, pay, değerlendirme, favori,
  profil, bildirim okuma/güncelleme/silme, özel bilgi, doğrudan yazmalar) ve T↔S tedarikçi (taslak ürün/kademe,
  ürün/kademe/görsel insert-update-delete-taşıma, sipariş/teklif/ödeme RPC'leri), anon (tablolar, RPC, depo,
  panolar), depolama kovaları, her kimlik parametreli RPC'nin başkasının kimliğiyle çağrısı, tek oturum durum kuralları.
- `supabase test db`: `Files=11, Tests=463, Result: PASS`.

**Bilinen / yapılmadı**: `send_quote` talebi kilitsiz okur (aynı anda ödüllendirilen talebe teklif düşebilir — sıralı
durumda da mümkün olduğu için açık sayılmadı). `report_payment` için idempotans anahtarı yok (çift tıklama iki ödeme
kaydı; sözleşme gereği kısmi ödemeye izin var). Realtime abonelik yalıtımı pgTAP ile sınanmadı.

## 7 Ara 2026 — ortak konteyner kaldırıldı

Ürün kararı: gönderimi platform düzenlemez, firmalar kendileri ayarlar. Tek migration
`20261207000001_remove_shared_containers.sql` (yeniden çalıştırılabilir; eski migration'lara dokunulmadı).
- **Düşenler**: `shared_containers`, `container_slots` (politikaları, dizinleri, `container_slots_reserved`
  tetikleyicisiyle), `container_board`, `reserve_container_slot`, `cancel_container_slot`,
  `private.container_reserved`, `orders.container_id` (+ FK, `orders_container`), tipler `container_status`,
  `slot_status`, Realtime'dan `shared_containers`, `notifications_container_closing` dizini.
- **`container_closing`**: `notifications.kind` serbest metin (enum/check yok) → satırlar silindi, üretim kalktı.
- **Sözleşme farkları** (imzalar aynı): `advance_order` iptalde artık pay/konteyner işlemez;
  `admin_overview` → `open_containers` yok; `run_maintenance` → `containers_closed`, `container_notices` yok;
  `notifications_enrich` → `container_id` dalı (`container_code`, `code`, `origin_port`, `dest_port`,
  `cutoff_date`, `days_to_cutoff`, `my_reserved_cbm`) yok. `reference_data`, `my_context` değişmedi.
- **Kalan**: indirilmiş maliyet tahmini (`estimate_landed_cost`, `landed_calc`, `freight_rates.container_type`,
  FCL/LCL), teklif incoterm/navlun/limanlar, sipariş `vessel`/`bl_number`, `shipped`/`in_customs`.
- **Testler**: `04_concurrency.test.sql` (yalnız konteyner) silindi; 02/06/07/08/11/12'den konteyner testleri
  çıktı (−49); yeni `13_no_containers.test.sql` (27). `supabase test db`: `Files=12, Tests=530, Result: PASS`.
  `concurrency/run.sh`: 5 konteyner senaryosu çıktı, 1 eklendi (eşzamanlı alıcı↔tedarikçi iptali) →
  13 senaryo, `SONUÇ: 18 geçti, 0 kaldı`, exit 0.
- **Tohum**: `load.mjs` konteyner/pay kurmaz; özet `shared_containers`/`container_slots` içermez.
  Gerçek katalog: 15 şirket, 48 ürün, 8 talep, 6 konuşma, 6 teklif, 4 sipariş, 3 ödeme, 2 değerlendirme.
- Tipler yeniden üretildi (`supabase/types/database.types.ts`, web kopyası `npm run types`).
