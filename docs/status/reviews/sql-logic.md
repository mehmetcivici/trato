# SQL incelemesi — iş mantığı doğruluğu ve sorgu başarımı (6 Ara 2026)

Kapsam: `supabase/migrations/20261205000001` … `20261206000001` + veritabanının o anki hâli
(`…20261206000002_supplier_atomic` de uygulanmıştı; `run_maintenance`'i yeniden tanımlıyor, aşağıdaki
bulgular onu kapsamaz). Güvenlik (RLS/IDOR) ve eşzamanlılık bu belgenin dışında.

Yöntem: kod okuma + `postgresql://…:59322` üzerinde SELECT/EXPLAIN; RPC'ler `BEGIN … ROLLBACK` içinde
JWT taklidiyle (`set_config('request.jwt.claims', …)`, `supabase/tests` kalıbı) çağrıldı. Başarım için
`BEGIN … ROLLBACK` içinde `session_replication_role = replica` ile geçici yük üretildi: **50.448 ürün**
(+3 kademe), **1.000.000 mesaj** (6 konuşmaya), **300.000 bildirim**. Kalıcı yazma yok; geri alınan
satırları autovacuum temizledi (18:43–18:45 UTC). Hiçbir proje dosyası değiştirilmedi.

Önem: **Kritik** = yanlış para/vergi hesabı · **Yüksek** · **Orta** · **Düşük**.

---

## 0. Doğrulanan ve DOĞRU olanlar (bulgu değil)

- **Formül sırası** (`private.landed_calc`, `…05_landed_cost.sql:19-93`): CIF = mal + navlun + sigorta →
  vergi = CIF × oran → harç = CIF × %1 → IVA = (CIF + vergi + harç) × %16. Araştırma belgesi §2 ("Trato
  formülü… `iva = (cif + duty + fee) × 16%`… hizmet bedeli de tabana girer") ile birebir.
- **Elle hesap** — espagueti-500g, MOQ 4.800, VELAG: mal 4.800×0,58 = 2.784,00 · 240 koli × 0,022 =
  5,28 m³ · navlun 7.300/68×5,28 = 566,82 · sigorta 0,5 %×3.350,82 = 16,75 · CIF 3.367,57 · vergi %40
  (önek 1902) 1.347,03 · harç 33,68 · IVA 16 %×4.748,28 = 759,72 · **toplam 5.508,00 $, 1,1475 $/adet,
  5.152.634,31 Bs** — RPC çıktısı kuruşu kuruşuna aynı.
- Kademe eşiği: tam eşik miktarında üst kademe uygulanıyor (sofa: 119 adet → 225 $, 120 → 210 $).
- Aralık tutarlılığı: `duty_resolve` `least/greatest` ile `range_low ≤ duty_pct ≤ range_high`'ı garanti
  ediyor → `total_usd_low ≤ total_usd ≤ total_usd_high` her zaman.
- Yuvarlama: kalemler 2 hane, toplam = yuvarlanmış kalemlerin toplamı (döküm toplamı tutuyor); birim 4 hane.
- GTİP önceliği: en uzun önek kazanıyor (`order by length(hs_prefix) desc`), sonra fasıl, sonra %15.
- Teklif → sipariş: `orders.total_usd = quotes.total_usd` (8 siparişin 8'inde tutuyor);
  `quotes.total_usd = Σ round(qty×fiyat, 2) + freight_usd`. Süresi geçmiş teklif (`valid_until < current_date`)
  `quote_expired` ile reddediliyor.
- `submit_review`: yalnız alıcı, yalnız `delivered`, sipariş başına bir kez; puan ortalaması
  `round(avg(rating), 2)` tüm değerlendirmeler üzerinden, silmede de yeniden hesaplanıyor.
- Konteyner: `reserved_cbm` = iptal edilmemiş payların toplamı (3 konteynerin 3'ünde eşit);
  `container_board.slices` aynı süzgeçle → Σ slices = `reserved_cbm`. Kapasite denetimi yuvarlamaya
  dayanıklı (kapasite − ayrılan her zaman 0,001'in katı).
- RLS'te tüm `auth.uid()` çağrıları `(select auth.uid())` ile sarılı (pg_policies sorgusuyla doğrulandı).
- Hız sınırı pencereleri kayan (`now() - interval`), takvim günü değil → saat diliminden bağımsız.

---

## 1. Bulgular

### K1 — Kritik · `private.landed_calc` FCL sıçraması: 1 adet fazlası navlunu ikiye katlıyor
`…05_landed_cost.sql:53-61` (`v_containers := greatest(ceil(v_cbm / p_usable_cbm), 1)`; `cbm ≥ usable` ise
`v_containers × rate`). 68 m³'ün 0,001 üstü tam bir 40HC daha sayılıyor; kalan pay LCL olarak orantılanmıyor.

Doğrulama (sofa-3-plazas, 0,95 m³/adet, VELAG):

| adet | m³ | basis | konteyner | navlun $ | toplam $ | $/adet |
|---|---|---|---|---|---|---|
| 71 | 67,45 | lcl | 1 | 7.240,96 | 32.207,55 | **453,63** |
| 72 | 68,40 | fcl | 2 | 14.600,00 | 42.728,90 | **593,46** |
| 143 | 135,85 | fcl | 2 | 14.600,00 | 61.915,29 | 432,97 |
| 144 | 136,80 | fcl | 3 | 21.900,00 | 72.333,93 | 502,32 |

72. sofa toplamı 10.521 $ artırıyor (+%31 birim). Kademe tablosundaki `landed_unit_usd` ve
`landed_asc` sıralaması bu yüzden yanlış sinyal verir (daha çok alan daha pahalı görür).
Düzeltme:
```sql
v_full := floor(v_cbm / p_usable_cbm);
v_rest := v_cbm - v_full * p_usable_cbm;
v_freight := round(v_full * p_rate_usd + least(p_rate_usd / p_usable_cbm * v_rest, p_rate_usd), 2);
v_containers := v_full + case when v_rest > 0 then 1 else 0 end;
v_basis := case when v_full = 0 then 'lcl' when v_rest = 0 then 'fcl' else 'fcl+lcl' end;
```

### Y1 — Yüksek · MOQ'da kademe yoksa EN DÜŞÜK fiyatlı (en büyük miktar) kademeye düşülüyor
`…12_research_rates.sql:132-134` (`estimate_landed_cost`), `…14_wave3.sql:265-267` (`list_products`).
`coalesce(<min_qty ≤ qty>, <min_qty en küçük olan>)`. Şema yorumu "En düşük min_qty = MOQ" diyor ama
hiçbir kısıt yok (`price_tiers` yalnız `min_qty > 0`, `unit_price_usd > 0`).
Doğrulama (ROLLBACK): amortiguador-delantero MOQ 100; 100@19,50 kademesi silinince MOQ fiyatı
**18,00 $** (500 adetlik kademe), `below_moq:false` → %7,7 ucuz gösterim, ve `price_moq_usd` de yanlış.
Düzeltme: fallback'i kaldır (MOQ'da kademe yoksa `no_price`) ya da yazma tarafında zorla:
```sql
-- save_product / price_tiers tetikleyicisi:
if (select min(min_qty) from public.price_tiers where product_id = new.product_id) > (select moq from public.products where id = new.product_id)
then raise exception 'tier_gap' using errcode = '22023'; end if;
```
Ayrıca kademe fiyatlarının miktarla azalmadığı (monoton olmayan) kademeler de engellenmiyor.

### Y2 — Yüksek · Herhangi bir onaylı ödeme siparişi "ödendi" yapıyor
`confirm_payment`, `…07_rpc_trade.sql:337-341`: `payment_reported → payment_confirmed` tutara bakmadan.
Doğrulama (ROLLBACK, 501,05 $ sipariş): 0,01 $ bildirildi + onaylandı → `payment_confirmed`,
`paid_usd 0,01`; ardından tedarikçi `in_production`'a geçebildi. Sipariş çizelgesi iki tarafa
"Pago confirmado" gösteriyor. Düzeltme (asgari):
```sql
status = case when status = 'payment_reported'
                   and (select coalesce(sum(amount_usd),0) from public.payments
                         where order_id = v_order.id and confirmed_at is not null) >= v_order.total_usd * <eşik>
              then 'payment_confirmed' else status end
```
Eşik (%100 mü, peşinat %30 mu) ürün kararı (bkz. Ü3); en azından istemciye `paid_usd < total_usd` uyarısı.

### Y3 — Yüksek · FOB/EXW teklifine navlun ekleniyor
`send_quote` `…07_rpc_trade.sql:53,62` incoterm ile `freight_usd`'yi ilişkilendirmiyor; tetikleyici
`…03_triggers.sql:51,75` her zaman ekliyor. Doğrulama: `{"incoterm":"FOB","freight_usd":500}` + 10×0,105 $
→ `quotes.total_usd = 501,05`, sipariş 501,05. FOB'da navlun alıcının sorumluluğunda; sipariş tutarı
incoterm'le çelişiyor. Şema yorumu da "CFR/CIF ise" diyor (`…01_schema.sql:239`).
```sql
if v_incoterm in ('EXW','FOB') and v_freight <> 0 then
  raise exception 'invalid_input' using errcode = '22023', detail = 'freight_usd';
end if;
```

### Y4 — Yüksek · `list_products` her çağrıda TÜM eşleşen ürünler için maliyet hesaplıyor
`…14_wave3.sql:246-306`: `count(*) over ()` + `calc` CTE'si LIMIT'ten önce her satır için
`landed_calc` (plpgsql) + 3 korelasyonlu alt sorgu (kademe×2, görsel) çalıştırıyor.
50.448 aktif üründe ölçüm: `newest` **1.694 ms**, `landed_asc` **2.148 ms**, `p_query=>'espagueti'`
(1.050 eşleşme) 665 ms; aynı sorgu `landed_calc`/sayım olmadan 35 ms (top-N heapsort).
Düzeltme: (a) `newest`/`relevance`/`price_asc`'te önce sırala+LIMIT, maliyeti yalnız 24 satıra hesapla;
toplamı ayrı `count(*)` (ya da `p_offset = 0` iken) ver; (b) `landed_asc` için `product_landed(product_id,
dest_port, per_unit_usd, freight_included)` önbellek tablosu (ürün/kademe/oran değişince tetikleyiciyle
yenilenir) + `(dest_port, freight_included, per_unit_usd)` dizini.

### Y5 — Yüksek · `messages_select` RLS satır başına işlev çağırıyor
`…04_rls.sql:168-170`: `private.is_conversation_participant(conversation_id)` sarılamaz (satıra bağlı),
her satırda SECURITY DEFINER işlev + alt sorgu.
1 M mesajda (alıcı oturumu): `select * from messages order by created_at desc limit 50` → **42.327 ms**
(Seq Scan, 1.000.105 işlev çağrısı); tek konuşmada `count(*)` (166.727 satır) → **5.013 ms**.
Konuşma süzgeçli sayfa (index + 50 satır) 3,7 ms — yani yalnız süzgeçsiz/sayım sorguları ve Realtime
yayın denetimi etkileniyor. Düzeltme (planlayıcı tek sefer hesaplar):
```sql
create policy messages_select on public.messages for select to authenticated using (
  conversation_id in (select c.id from public.conversations c
                       where (select public.current_company_id()) in (c.buyer_company_id, c.supplier_company_id)));
```
Aynı kalıp: `companies_select … private.is_counterpart_of(id)`, `profiles_select … is_counterpart_profile(id)`,
`rfqs_select … is_counterpart_of(buyer_company_id)` (tablolar küçük; şimdilik Düşük).

### Y6 — Yüksek · Her yanıt mesajında yanıt süresi baştan hesaplanıyor (yazma yolunda)
`messages_after_insert` → `private.recalc_response_minutes` (`…14_wave3.sql:64-77`, işlev
`…03_triggers.sql:183-219`): şirketin son 180 gündeki TÜM mesajları üzerinde iki pencere işlevi + öz
birleşim, karşı taraf yazdıktan sonraki her mesajda eşzamanlı.
Ölçüm (tedarikçi 3 konuşma, ~500 bin mesaj): **805,9 ms** tek çağrı → `send_message` gecikmesi ~0,8 s
ve konuşma satırı `FOR UPDATE` kilidi bu süre boyunca tutuluyor.
Düzeltme: artımlı ortalama (`companies.response_sum_min, response_n` + yalnız bu yanıtın süresi:
karşı tarafın kesintisiz dizisinin ilk mesajı `messages_conversation` diziniyle bulunur) ya da
hesaplamayı `run_maintenance`'e taşıyıp "kirli şirket" kuyruğuyla toplu yapmak.

### Y7 — Yüksek · `quotes.supplier_company_id` / `buyer_company_id` dizinsiz
FK'ler `…01_schema.sql:228-229`; dizin yok (`…11_indexes.sql`'de de yok). `quotes_select` RLS
`current_company_id() in (buyer, supplier)` olduğu için konuşma süzgeçsiz her teklif listesi tam tarama.
EXPLAIN (`enable_seqscan=off` ile bile): `select * from quotes where supplier_company_id=… order by created_at desc limit 20`
→ `Seq Scan on quotes`. (orders aynı RLS'le `BitmapOr` kullanabiliyor çünkü `orders_buyer/supplier` var.)
```sql
create index quotes_supplier on public.quotes (supplier_company_id, created_at desc);
create index quotes_buyer    on public.quotes (buyer_company_id, created_at desc);
```

### O1 — Orta · Fazla ödeme sınırsız
`report_payment` `…07_rpc_trade.sql:287` yalnız `> 0` denetliyor. Doğrulama: 501,05 $ siparişe 99.999 $
bildirildi, onaylandı → `paid_usd 99.999,01`. Düzeltme: `if v_order.paid_usd + <bekleyen> + p_amount_usd >
v_order.total_usd * 1.01 then raise 'invalid_amount'` (ya da en azından istemciye `overpaid` bayrağı).

### O2 — Orta · Ödeme bildirimlerinin yükündeki `status` / `paid_usd` bayat
`private.notifications_enrich` (`…15_verification_admin.sql:178-185`) siparişi BEFORE INSERT anında
okuyor; `payments_notify` ise sipariş güncellenmeden ÖNCE tetikleniyor (`report_payment`'te ödeme
insert'i durum güncellemesinden önce; `confirm_payment`'te `payments` update'i `orders` update'inden önce).
Doğrulama: `payment_confirmed` bildirimi → `status: payment_reported`, `paid_usd: 0.00` (doğrusu
`payment_confirmed`, 0,01); `payment_reported` bildirimi → `status: proforma_sent`.
Düzeltme: `confirm_payment`/`report_payment`'te sipariş güncellemesini ödeme yazımından önce yap
ya da `payments_notify`'ı `orders` güncellemesinden sonra çalışan bir DEFERRABLE kısıt tetikleyicisine çevir.

### O3 — Orta · Tek işlem → aynı kişiye iki bildirim
`report_payment` (proforma_sent'ten): `payment_reported` (`…03_triggers.sql:363`) + `order_status:payment_reported`
(`…03_triggers.sql:338`) → tedarikçiye 2 bildirim. `confirm_payment`: `payment_confirmed` + `order_status:payment_confirmed`
→ alıcıya 2. Doğrulandı (ROLLBACK akışında sayımlar). Düzeltme: `orders_notify`'da
`new.status in ('payment_reported','payment_confirmed')` iken atla (ödeme bildirimi zaten var).

### O4 — Orta · Konteyner payı siparişle ilişkilendirilmiyor (rota ve hacim)
`reserve_container_slot` `…07_rpc_trade.sql:378-401`: `p_order` verildiğinde ne konteynerin
`origin_port/dest_port`'u teklifinkiyle, ne `p_cbm` `quotes.total_cbm` ile karşılaştırılıyor.
Doğrulama: TRMER→VELAG, 1,0 m³'lük TRT-26-000006, **TRIST→VEPBL** konteynerine **0,1 m³** ile
ayrıldı. BRIEF §1.2 "Alıcı siparişinin m³'ünü ayırtır". Düzeltme:
```sql
if v_c.origin_port <> q.origin_port or v_c.dest_port is distinct from coalesce(q.dest_port, v_c.dest_port) then raise 'route_mismatch'; end if;
if p_cbm < q.total_cbm then raise 'invalid_cbm' using detail = q.total_cbm::text; end if;
```

### O5 — Orta · Sipariş iptali kapanmış konteynerdeki payı da serbest bırakıyor
`advance_order` `…07_rpc_trade.sql:255-259` konteyner durumuna bakmıyor; `cancel_container_slot`
ise `status <> 'open'` iken reddediyor (`:427`). Doğrulama: MER-LAG-0001 `closed` yapılıp
TRT-26-000004 iptal edilince `reserved_cbm` 17,000 → 14,480 (kapanmış/yüklenmiş konteynerin doluluğu
geriye dönük düşüyor, diğer alıcıların navlun payı değişebilir). Düzeltme: yalnız `open` konteynerde
payı iptal et; aksi hâlde payı bırak ve olay notu düş (ürün kararı Ü4 ile birlikte).

### O6 — Orta · Depolama politikaları her nesnede `conversations`/`orders` tam taraması
`private.is_conversation_participant_text` `…02_helpers.sql:116`, `is_order_participant_text` `:128`:
`c.id::text = p_conversation` → uuid diziniyle eşleşmiyor (sütun dönüştürülüyor). `chat_read` /
`docs_read` (`…09_storage_realtime.sql:42-51`) her `storage.objects` satırında bunu çağırıyor; bir
klasör listelemesi = nesne sayısı × konuşma sayısı. Düzeltme:
```sql
where p_conversation ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and c.id = p_conversation::uuid
```

### O7 — Orta · Silme yolundaki FK'ler dizinsiz (1 M mesajda ürün/profil silme = tam tarama)
Dizinsiz FK'ler (pg_constraint × pg_index sorgusuyla): `messages.product_id` (SET NULL),
`messages.sender_id` (SET NULL), `messages.rfq_id` (SET NULL), `quote_items.product_id` (SET NULL),
`favorites.product_id` (CASCADE), `orders.container_id`, `orders.conversation_id`, `order_events.actor_id`,
`payments.reported_by/confirmed_by`, `reviews.buyer_company_id`, `rfqs.category_id`, `categories.parent_id`
(+ liman FK'leri; küçük tablo, gerek yok). Tedarikçi ürün silince (`products_delete` istemciye açık)
`UPDATE messages SET product_id = NULL WHERE product_id = $1` 1 M satırı tarar.
```sql
create index messages_product on public.messages (product_id) where product_id is not null;
create index messages_rfq     on public.messages (rfq_id)     where rfq_id is not null;
create index messages_sender  on public.messages (sender_id);
create index quote_items_product on public.quote_items (product_id) where product_id is not null;
create index favorites_product   on public.favorites (product_id);
create index orders_container    on public.orders (container_id) where container_id is not null;
create index orders_conversation on public.orders (conversation_id);
```

### O8 — Orta · Tarih karşılaştırmaları UTC `current_date` ile (iş saati Caracas UTC-4)
DB `TimeZone = UTC`, `cron.timezone = GMT`. `valid_until < current_date` (`…07_rpc_trade.sql:55,137`,
`…13_…:163`), `cutoff_date < current_date` (`…07:374`, `…13:169`), `days_to_cutoff = cutoff_date - current_date`
(`…14_wave3.sql:322`). Sonuç: `valid_until = 6 Ara` olan teklif Caracas'ta **6 Ara 20:00'de** kabul
edilemez olur; konteyner kesim günü 20:00'de kapanır ve `days_to_cutoff` 20:00'den itibaren bir gün
eksik görünür. Düzeltme: tek yardımcı `private.biz_date() returns date as $$ select (now() at time zone
'America/Caracas')::date $$` ve tüm `current_date` yerine o (hangi saat dilimi — Ü8).

### D1 — Düşük · Uç miktarlarda çirkin hata / anlamsız sonuç
`estimate_landed_cost` `…12_…:127-130` yalnız `<= 0` denetliyor. `p_qty = 1e12` → `integer out of range`
(22003), `'NaN'` → `cannot convert NaN to integer`; `p_qty = 0.0001` → mal 0,00 $, **38.700 $/adet**.
Düzeltme: `if v_qty is null or v_qty = 'NaN' or v_qty > 1e9 or v_qty < 0.01 then raise 'invalid_qty'`.

### D2 — Düşük · `reserve_container_slot(…, 0.0004)` → ham CHECK hatası
`…07_rpc_trade.sql:366,400`: `> 0` geçiyor, `round(…,3) = 0` → `container_slots_cbm_check` (23514).
Düzeltme: `if p_cbm is null or round(p_cbm, 3) <= 0 then raise 'invalid_cbm'`.

### D3 — Düşük · `run_maintenance` tekil bildirim denetimi jsonb üstünden tarıyor
`…13_…:179-181` `n.payload ->> 'container_id'`; 300 bin bildirimde EXPLAIN → `Seq Scan on notifications`
(20 ms, istatistik yokken). Büyüdükçe 10 dakikada bir. Düzeltme: `(user_id, kind)` dizini ya da
`create unique index … on notifications (user_id, (payload->>'container_id')) where kind = 'container_closing'`
+ `on conflict do nothing`.

### D4 — Düşük · Yinelenen dizin
`freight_rates_lookup (origin_port, dest_port, container_type, valid_from desc)` (`…11_indexes.sql:10`)
UNIQUE kısıtın diziniyle (`…01_schema.sql:47`) aynı sütunlar; btree geriye taranabildiği için gereksiz.
`drop index public.freight_rates_lookup;`

### D5 — Düşük · `rfqs.needed_by` doğrulanmıyor
`…01_schema.sql:197` + `rfqs_insert/update` politikası: geçmiş tarih ya da `needed_by > expires_at`
kabul; `rfq_board` (`…08_views.sql:44`) `needed_by`'ı süzmüyor.
`alter table rfqs add constraint rfqs_needed_by check (needed_by is null or needed_by >= created_at::date);`

---

## 2. Sipariş durum makinesi (`advance_order` `…07_rpc_trade.sql:227-236` + ödeme RPC'leri)

| mevcut | → hedef | kim | RPC |
|---|---|---|---|
| (teklif kabul) | confirmed | alıcı | `respond_quote` |
| confirmed | proforma_sent | tedarikçi | `advance_order` |
| proforma_sent | payment_reported | alıcı | `report_payment` (ilk ödeme) |
| payment_reported | payment_confirmed | tedarikçi | `confirm_payment` (herhangi bir tutar — Y2) |
| payment_confirmed | in_production | tedarikçi | `advance_order` |
| in_production | ready_to_ship | tedarikçi | `advance_order` |
| ready_to_ship | shipped | tedarikçi | `advance_order` (vessel/B/L isteğe bağlı) |
| shipped | in_customs | tedarikçi | `advance_order` |
| shipped / in_customs | delivered | alıcı | `advance_order` |
| confirmed … ready_to_ship | cancelled | iki taraf da, tek taraflı | `advance_order` |

Ek ödeme (durum değişmeden): `report_payment` yalnız `proforma_sent … ready_to_ship`; `shipped`/`in_customs`'ta
reddedilir. `confirm_payment` `cancelled` dışında her durumda. İptal edilmiş siparişte: ödeme
bildirimi/onayı reddedilir, değerlendirme yapılamaz (`delivered` şartı); onaylı `paid_usd` olduğu gibi kalır,
teklif `accepted`, talep `awarded` kalır. Tedarikçi ödemeyi reddedemez (RPC yok). `delivered`'ı yalnız alıcı yapabilir.

---

## 3. Eksik / gereksiz dizin listesi

Ekle: `quotes(supplier_company_id, created_at desc)`, `quotes(buyer_company_id, created_at desc)` (Y7);
`messages(product_id)`, `messages(rfq_id)`, `messages(sender_id)`, `quote_items(product_id)`,
`favorites(product_id)`, `orders(container_id)`, `orders(conversation_id)` (O7); bildirim tekilliği için
kısmi benzersiz dizin (D3); `landed_asc` için önbellek tablosu dizini (Y4).
Kaldır: `freight_rates_lookup` (D4). `pg_stat_user_indexes`'te 0 tarama: `products_search` (GIN;
48 üründe planlayıcı tam tarama seçiyor — büyüyünce kullanılır, kalsın), `quote_items_pkey`, `freight_rates_pkey`.
Liste görünümleri: `rfq_board` (`rfqs_open` + `quotes_rfq`), sohbet listesi (`conversations_buyer/supplier`
BitmapOr), sipariş listesi (`orders_buyer/supplier`), bildirim listesi (`notifications_user`, 0,04 ms /
300 bin), `my_context` okunmamış sayısı (100 bin okunmamışta 49 ms), `product_detail` (50 bin üründe 39 ms),
`reference_data` (14 ms), `supplier_directory` — uygun dizinleri kullanıyor. `admin_verification_queue`
şirket başına iki korelasyonlu `count(*)` (`products_company` diziniyle) ve `admin_overview` tam sayımlar
admin ekranı için kabul edilebilir.

---

## 4. Ürün kararı gerekli (belgede tanımsız)

- **Ü1 LCL asgari navlun / sabit LCL masrafı yok.** 1 koli (0,022 m³) espagueti navlunu **2,36 $**;
  2 amasadora (1,14 m³) 122,38 $. Gerçekte LCL genelde ≥1 m³ (W/M) + sabit masraf. `freight.json`'da LCL verisi yok.
- **Ü2 20DC hiç kullanılmıyor** (`container_type = '40HC'` sabit). 69 m³ için 40HC+20DC (13.825 $) ya da 40HC+LCL
  daha ucuz; K1 düzeltmesiyle birlikte karar verilmeli.
- **Ü3 Ödeme modeli**: kısmi/peşinat (ör. %30 peşin, %70 B/L karşılığı) hangi eşikte `payment_confirmed`?
  B/L karşılığı ödeme için `shipped`/`in_customs`'ta `report_payment` açılmalı mı? Tedarikçi ödemeyi reddedebilmeli mi?
- **Ü4 İptal**: ödeme onaylandıktan / üretim başladıktan sonra tek taraflı iptal serbest; iade kaydı yok,
  `paid_usd` kalıyor. İptalde talep yeniden `open` olmalı mı? Aynı talebe gelen diğer `sent` teklifler kabul
  edilebilir kalıyor (çoklu kabul) — istenen mi?
- **Ü5 Teklifte MOQ/kademe denetimi**: tedarikçi MOQ altı (10 / MOQ 4.800) ve kademe altı fiyat (0,105 / 0,58)
  teklif verebiliyor — müzakere için serbest mi kalsın?
- **Ü6 Sigorta matrahı**: şimdi %0,5 × (mal + navlun); piyasa uygulaması çoğu zaman %110 × CIF. Araştırma "tahmin" diyor.
- **Ü7 Ortak konteyner navlun bölüşümü**: `freight_per_cbm_usd = freight / capacity` (boş kalan hacmin
  maliyetini kim taşır?); `estimate_landed_cost` ortak konteyner fiyatını hiç kullanmıyor.
- **Ü8 İş saat dilimi**: teklif geçerliliği, kesim günü, "günlük" pencereler Caracas mı UTC mi (O8)?
- **Ü9 Fasıl tabloda yoksa kategori faslına düşülmüyor**: toallitas-humedas (560392, fasıl 56 yok) →
  varsayılan %15 (aralık 0–40); kategorisinin faslı 48 = %14 (2–16). Hangisi tercih?
- **Ü10 Hesap silme**: teklif göndermiş tedarikçi şirketi (`quotes_supplier_company_id_fkey` NO ACTION) ve
  ödeme bildirmiş alıcı kullanıcısı (`payments_reported_by_fkey`) silinemiyor (ROLLBACK'li deneme hatası);
  konuşmalar ise CASCADE. Saklama/anonimleştirme politikası tanımlanmalı.
- **Ü11 Talep sonrası düzenleme**: alıcı teklif aldıktan sonra talebin `qty`/`target_price` alanlarını,
  `expired`/`awarded` talebi `open`'a çekebiliyor (`rfqs_update` WITH CHECK yalnız `open|closed`).

---

## 5. Sayım

Kritik 1 · Yüksek 7 · Orta 8 · Düşük 5 → **21 bulgu** + **11 ürün kararı**.

---

## Düzeltme durumu (6 Ara 2026)

Migration: `supabase/migrations/20261206000004_logic_fixes.sql` · test: `supabase/tests/12_logic_fixes.test.sql`
(89 test; aşağıda tırnak içindeki adlar o dosyadaki test açıklamalarının başıdır). Başarım ölçümleri
`BEGIN … ROLLBACK` içinde **5.000 ürün + 50.000 mesaj** ile (bu belgedeki 50 bin / 1 M yük yeniden üretilmedi).

| Bulgu | Durum | Kanıt / not |
|---|---|---|
| K1 FCL sıçraması | **düzeltildi** | "K1: 72 adet birim 453,6274 (eski 593,4569)", "K1 tekdüzelik: …" (qty 1..300). Kural: tam konteynerler FCL + artan hacim min(LCL payı, bir konteyner daha). `basis`: tam konteyner yoksa `lcl`, varsa `fcl`; `containers` = kapladığı 40HC yeri (eski anlam). Yeni alanlar: `fcl_containers`, `lcl_cbm`, `freight_fcl_usd`, `freight_lcl_usd`. `03_landed_cost` "fcl:" beklentileri (70 m³: navlun 13.600 → 7.000) kasıtlı güncellendi |
| Y1 kademe yedeği | **düzeltildi** | "Y1: en düşük eşiğin altında EN PAHALI kademe", "Y1: list_products ve estimate_landed_cost aynı seçiciyi kullanıyor" (`private.tier_price_for`). `save_product` zaten "ilk kademe = MOQ" + "fiyat azalan" uyguluyordu (000002; test "Y1: save_product …"). Açık kalan: `price_tiers`'a doğrudan INSERT/UPDATE/DELETE yetkisi (RLS `price_tiers_write`) bu kuralı atlatabilir; istemciler kullanmıyor → yetkinin kaldırılması önerilir |
| Y2 0,01 $ ile payment_confirmed | **karar bekliyor** (Ü3) | Değiştirilmedi: ödemeyi onaylayan da üretime geçiren de tedarikçi; eşik ürün kararı |
| Y3 FOB/EXW navlunu | **düzeltildi** | "Y3: FOB + navlun 500 reddedilir", "Y3: EXW + navlun reddedilir" → `invalid_input` (details `freight_usd`). Web (`web/src/actions/quotes.ts:58`) ve Flutter (`app/lib/features/quotes/quote_form_model.dart:280`) zaten yalnız CFR/CIF'te navlun gönderiyor; e2e verisi uyumlu |
| Y4 list_products | **kısmen** | (a) düzeltildi: `landed_asc` dışında önce süz+sırala+LIMIT, maliyet yalnız sayfa satırına; toplam `count(*) over ()` ile işlevsiz temel kümeden ("Y4: …" 6 test). 5 bin üründe newest 9,6 → 8,4 ms, price_asc 15,7 → 16,6 ms, landed_asc ~155 → ~145 ms. Not: PG 17 eski sorguda da landed_calc'ı sıralamadan sonraya erteliyordu (track_functions: iki sürümde de çağrı başına 24 landed_calc) → kazanç küçük, ama artık plan şansına bağlı değil. (b) `landed_asc` önbellek tablosu **yapılmadı** (ayrı iş) |
| Y5 messages_select | **düzeltildi** | `conversation_id in (select private.my_conversation_ids())` → hashed SubPlan. 50 bin mesaj: süzgeçsiz son 50 **2.290 → 7 ms**, tek konuşmada count **2.177 → 5 ms**. companies/profiles/rfqs aynı kalıba alındı. "Y5/O6: … görünürlük eskisiyle aynı" (4 kullanıcı, eski yardımcılarla küme eşitliği) + 11_adversarial yeşil |
| Y6 yanıt süresi | **düzeltildi** | Artımlı: yanıt başına `private.response_samples` satırı (2 dizin araması) + son 200 örneğin ortalaması; `recalc_response_minutes` tam yeniden kurulum olarak kaldı. 50 bin mesajlı konuşmada yanıt insert'i **95,7 → 0,6 ms**. "Y6: tam yeniden hesap artımlı sonuçla aynı"; mevcut 36 şirketin `avg_response_minutes`'ı birebir aynı |
| Y7 quotes dizinleri | **düzeltildi** | `quotes_supplier`, `quotes_buyer`; EXPLAIN Seq Scan → Bitmap Index Scan quotes_supplier |
| O1 fazla ödeme | **düzeltildi** | tutar ≤ (toplam − onaylı) × 1,10, aksi `invalid_input` (details `amount_usd`). "O1: 501,05 $ siparişe 99.999 $ bildirilemez", "O1: … 221,16 üstü reddedilir" |
| O2 bayat bildirim yükü | **düzeltildi** | Sipariş güncellemesi ödeme yazımından önce. "O2: payment_reported bildirimi güncel durumu taşır (eski: proforma_sent)", "O2: … güncel paid_usd taşır (eski: 0)" |
| O3 çift bildirim | **düzeltildi** | `orders_notify` payment_reported/payment_confirmed'da order_status üretmez. "O3: … TEK bildirim" |
| O4 konteyner payı rota/hacim | **düzeltildi** | rota uyuşmazlığı `invalid_port` (details = siparişin limanı), m³ < teklif m³ `invalid_cbm` (details = gereken m³). Kilit sırası korunur; concurrency 25/25 |
| O5 kapanmış konteynerde iptal | **karar bekliyor** (Ü4) | Değiştirilmedi |
| O6 depolama politikaları | **düzeltildi** | chat/docs politikaları `klasör in (select id::text from private.my_*_ids())` (metin eşitliği, anlam aynı); `is_*_participant_text` uuid diziniyle. "Y5/O6: …", "O6: başkasının sohbet klasörüne yükleme hâlâ reddedilir" |
| O7 FK dizinleri | **düzeltildi** | messages(product_id) / (rfq_id) / (sender_id, conversation_id, created_at), quote_items(product_id), favorites(product_id), orders(container_id) / (conversation_id). `UPDATE messages SET product_id = NULL …` Seq Scan → Index Scan messages_product. order_events.actor_id, payments.*_by, reviews.buyer_company_id, rfqs.category_id, categories.parent_id eklenmedi (istenmedi; küçük) |
| O8 saat dilimi | **düzeltildi** | `private.business_today()` (America/Caracas): send_quote, respond_quote, reserve_container_slot, run_maintenance, notifications_enrich, container_board.days_to_cutoff. Hız sınırları ve `freight_rates.valid_from` dokunulmadı. "O8: …" 5 test. 02_rpc:121/176 ve 06_limits:121/125 test tarihleri `current_date - 1` → `private.business_today() - 1` (00–04 UTC arasında kırılmasınlar diye) |
| D1 uç miktar | **düzeltildi** | NaN / ≥ 1e10 → `invalid_qty`; `containers` artık numeric (int taşması yok). Alt sınır (0,0001 adet) eklenmedi: ürün kararı |
| D2 0,0004 m³ | **düzeltildi** | "D2: 0,0004 m³ → invalid_cbm (eski: 23514 ham CHECK hatası)" |
| D3 container_closing taraması | **düzeltildi** | `notifications_container_closing` kısmi dizini (benzersiz değil: mevcut çift kayıt olabilir) |
| D4 yinelenen dizin | **düzeltildi** | `freight_rates_lookup` kaldırıldı |
| D5 rfqs.needed_by | **yapılmadı** | `rfqs` doğrudan tablo yazımı (RPC değil); CHECK eklemek istemcilere ham 23514 döndürür — önce istemci doğrulaması gerekli |
| Ek: Realtime `quotes` | **düzeltildi** | `quotes` supabase_realtime yayınına eklendi (web sohbet kanalı quotes UPDATE dinliyordu). "Realtime: quotes supabase_realtime yayınında" + RLS 3 test |
| Ü1, Ü2, Ü3, Ü4, Ü5, Ü6, Ü7, Ü9, Ü10, Ü11 | **karar bekliyor** | LCL asgari navlun, 20DC, peşinat eşiği, ödeme sonrası iptal/iade + talebin `awarded` kalması, MOQ altı teklif, sigorta matrahı, ortak konteyner navlun paylaşımı, fasıl yoksa varsayılan, hesap silme, teklif sonrası talep düzenleme |
| Ü8 saat dilimi | **uygulandı** (yönetici kararı: Caracas) | O8 |
