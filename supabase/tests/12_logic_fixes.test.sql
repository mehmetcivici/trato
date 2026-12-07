-- 20261206000004_logic_fixes: docs/status/reviews/sql-logic.md bulgularının düzeltmeleri.
-- Her bölümde bulgudaki sayısal örnek; "eski" değerler yorumda (düzeltmeden önce canlı RPC ile üretildi).
begin;
create extension if not exists pgtap with schema extensions;

create schema tests;
grant usage on schema tests to anon, authenticated;
create table tests.ids (name text primary key, id uuid);
grant all on tests.ids to anon, authenticated;
create table tests.r (name text primary key, j jsonb);
grant all on tests.r to anon, authenticated;
create table tests.v (k text, id text);
grant all on tests.v to anon, authenticated;
create function tests.mkuser(p_id uuid, p_email text) returns void language sql as $$
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                          raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
  values ('00000000-0000-0000-0000-000000000000', p_id, 'authenticated', 'authenticated', p_email, '', now(),
          '{}', '{}', now(), now());
$$;
create function tests.login(p_id uuid) returns void language plpgsql as $$
begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated')::text, true);
end $$;
create function tests.keep(p_name text, p_id uuid) returns uuid language sql as $$
  insert into tests.ids values (p_name, p_id) on conflict (name) do update set id = excluded.id returning id;
$$;
create function tests.id(p_name text) returns uuid language sql stable as $$
  select id from tests.ids where name = p_name;
$$;
-- Ürün gövdesi (sofa benzeri: 1 adet/koli, 0,95 m³; fasıl 97 → %18)
create function tests.prod(p_patch jsonb default '{}') returns jsonb language sql stable as $$
  select jsonb_build_object(
    'category_id', tests.id('cat'), 'title', jsonb_build_object('tr', 'Koltuk T12', 'es', 'Sofá T12'),
    'hs_code', '970000', 'unit', 'pcs', 'moq', 30, 'fob_port', 'TRT12', 'lead_time_days', 20,
    'units_per_carton', 1, 'carton_cbm', 0.95, 'status', 'active') || p_patch;
$$;
create function tests.u(p_tag text) returns uuid language sql immutable as $$
  select ('12121212-0000-4000-8000-0000000000' || p_tag)::uuid
$$;
grant execute on all functions in schema tests to anon, authenticated;

select plan(80);

-- ── fikstürler ──
insert into public.ports (code, name, country, role) values ('TRT12', 'Test TR 12', 'TR', 'origin'), ('VET12', 'Test VE 12', 'VE', 'destination');
insert into public.freight_rates (origin_port, dest_port, container_type, usd, usable_cbm, transit_days, valid_from)
values ('TRT12', 'VET12', '40HC', 7300, 68, 30, current_date - 1);
insert into public.duty_rates (hs_chapter, ad_valorem_pct, iva_pct, customs_fee_pct) values ('97', 18, 16, 1)
on conflict (hs_chapter) do update set ad_valorem_pct = 18, iva_pct = 16, customs_fee_pct = 1, range_low = null, range_high = null;
with c as (insert into public.categories (slug, name, hs_chapter) values ('t12-cat', '{"es":"T12"}', '97') returning id)
select tests.keep('cat', id) from c;

select tests.mkuser(tests.u('01'), 's1@t12.test');
select tests.mkuser(tests.u('02'), 'b1@t12.test');
select tests.mkuser(tests.u('03'), 'b2@t12.test');
select tests.mkuser(tests.u('04'), 's2@t12.test');
select tests.login(tests.u('01'));
select tests.keep('co_s1', public.complete_onboarding('supplier', 'Selin', 'T12 Mobilya', 'Mersin', 'Mersin', null, 'tr'));
select tests.keep('sofa', (public.save_product(null, tests.prod(),
  '[{"min_qty":30,"unit_price_usd":225},{"min_qty":120,"unit_price_usd":210},{"min_qty":480,"unit_price_usd":196}]', '[]') ->> 'id')::uuid);
select tests.keep('mono', (public.save_product(null, tests.prod('{"title":{"tr":"Mono T12","es":"Mono T12"},"moq":1}'),
  '[{"min_qty":1,"unit_price_usd":100}]', '[]') ->> 'id')::uuid);
select tests.keep('shock', (public.save_product(null, tests.prod('{"title":{"tr":"Amortisör T12","es":"Amortiguador T12"},"moq":100,"units_per_carton":4,"carton_cbm":0.085}'),
  '[{"min_qty":100,"unit_price_usd":19.5},{"min_qty":500,"unit_price_usd":18},{"min_qty":2000,"unit_price_usd":16.5}]', '[]') ->> 'id')::uuid);
reset role;
select tests.login(tests.u('04'));
select tests.keep('co_s2', public.complete_onboarding('supplier', 'Kaan', 'T12 Diğer', 'İzmir', 'İzmir', null, 'tr'));
reset role;
select tests.login(tests.u('02'));
select tests.keep('co_b1', public.complete_onboarding('buyer', 'Bea', 'T12 Compras', 'Miranda', 'Caracas', null, 'es'));
select tests.keep('conv', public.start_conversation(tests.id('co_s1')));
reset role;
select tests.login(tests.u('03'));
select tests.keep('co_b2', public.complete_onboarding('buyer', 'Bruno', 'T12 Otro', 'Zulia', 'Maracaibo', null, 'es'));
select tests.keep('conv2', public.start_conversation(tests.id('co_s2')));
reset role;

-- ═════════ K1 · landed_calc konteyner yuvarlaması ═════════
-- sofa 0,95 m³/adet, 7300 $/68 m³, %18 + %1 + IVA %16, 225 $/adet.
-- ESKİ: 71 → lcl 7240,96 $ navlun, 453,6275 $/adet · 72 → fcl 2×7300 = 14600 $, 593,4569 $/adet (+%31)
insert into tests.r select 'k1_' || q, public.estimate_landed_cost(tests.id('sofa'), q, 'VET12') from unnest(array[71, 72, 144]) q;
select is((select (j->>'per_unit_usd')::numeric from tests.r where name = 'k1_71'), 453.6275, 'K1: 71 adet (LCL) birim 453,6275 — değişmedi');
select is((select (j->>'freight_usd')::numeric from tests.r where name = 'k1_72'), 7342.94, 'K1: 72 adet navlun 7300 + 0,4 m³ LCL = 7342,94 (eski 14600)');
select is((select (j->>'per_unit_usd')::numeric from tests.r where name = 'k1_72'), 453.6274, 'K1: 72 adet birim 453,6274 (eski 593,4569)');
select is((select (j->>'total_usd')::numeric from tests.r where name = 'k1_72'), 32661.17, 'K1: 72 adet toplam 32661,17 (eski 42728,90)');
select is((select j->>'basis' from tests.r where name = 'k1_72'), 'fcl', 'K1: karma durumda basis = fcl (en az bir tam konteyner)');
select is((select (j->>'containers')::int from tests.r where name = 'k1_72'), 2, 'K1: containers = kapladığı 40HC yeri (tavan) — anlam aynı');
select is((select (j->>'fcl_containers')::int from tests.r where name = 'k1_72'), 1, 'K1: yeni alan fcl_containers = 1');
select is((select (j->>'lcl_cbm')::numeric from tests.r where name = 'k1_72'), 0.400, 'K1: yeni alan lcl_cbm = 0,400');
select is((select (j->>'freight_fcl_usd')::numeric + (j->>'freight_lcl_usd')::numeric from tests.r where name = 'k1_72'),
          (select (j->>'freight_usd')::numeric from tests.r where name = 'k1_72'), 'K1: freight_fcl_usd + freight_lcl_usd = freight_usd');
select is((select (j->>'freight_usd')::numeric from tests.r where name = 'k1_144'), 14685.88, 'K1: 144 adet 2 FCL + 0,8 m³ LCL = 14685,88 (eski 3×7300 = 21900)');
select is((select j->>'basis' from tests.r where name = 'k1_71'), 'lcl', 'K1: tam konteyner yoksa basis = lcl');
-- tam 68 m³: tek FCL, artan yok
select is((private.landed_calc(68, 10, 1, 1, 7300, 68, 18, 1, 16) ->> 'freight_usd')::numeric, 7300::numeric, 'K1: tam 68 m³ = 1 FCL, 7300');
select is((private.landed_calc(68, 10, 1, 1, 7300, 68, 18, 1, 16) ->> 'lcl_cbm')::numeric, 0::numeric, 'K1: tam konteynerde lcl_cbm = 0');

-- Tekdüzelik: qty 1..300 (≈ 4,2 konteyner). Tek fiyat (mono): toplam azalmaz, birim tek adımda
-- %1'den fazla sıçramaz. Kademeli sofa: birim tek adımda %1'den fazla ARTMAZ (eskiden 72'de +%30,8).
insert into tests.r
select 'mono_' || q, public.estimate_landed_cost(tests.id('mono'), q, 'VET12') from generate_series(1, 300) q;
insert into tests.r
select 'sofa_' || q, public.estimate_landed_cost(tests.id('sofa'), q, 'VET12') from generate_series(30, 300) q;
select is((select count(*) from (
            select (j->>'total_usd')::numeric - lag((j->>'total_usd')::numeric) over (order by (j->>'qty')::numeric) as d
              from tests.r where name like 'mono\_%') s where d < 0), 0::bigint,
          'K1 tekdüzelik: tek fiyatlı üründe qty 1..300 toplam maliyet hiç azalmıyor');
select cmp_ok((select max(abs(r - 1)) from (
            select (j->>'per_unit_usd')::numeric / lag((j->>'per_unit_usd')::numeric) over (order by (j->>'qty')::numeric) as r
              from tests.r where name like 'mono\_%') s), '<=', 0.01,
          'K1 tekdüzelik: tek fiyatlı üründe birim maliyet tek adımda %1''den fazla oynamıyor');
select cmp_ok((select max(r - 1) from (
            select (j->>'per_unit_usd')::numeric / lag((j->>'per_unit_usd')::numeric) over (order by (j->>'qty')::numeric) as r
              from tests.r where name like 'sofa\_%') s), '<=', 0.01,
          'K1 tekdüzelik: kademeli üründe birim maliyet tek adımda %1''den fazla artmıyor (eski: 72''de +%30,8)');
select is((select count(*) from (
            select (j->>'total_usd')::numeric - lag((j->>'total_usd')::numeric) over (order by (j->>'qty')::numeric) as d,
                   (j->>'unit_price_usd')::numeric - lag((j->>'unit_price_usd')::numeric) over (order by (j->>'qty')::numeric) as dp
              from tests.r where name like 'sofa\_%') s where d < 0 and dp = 0), 0::bigint,
          'K1 tekdüzelik: kademeli üründe toplam yalnız kademe eşiğinde (fiyat düşüşü) azalabilir');

-- ═════════ Y1 · kademe seçici ═════════
select is((public.estimate_landed_cost(tests.id('shock'), null, 'VET12') ->> 'unit_price_usd')::numeric, 19.5, 'Y1: MOQ''da MOQ kademesi (19,50)');
select is((select price_moq_usd from public.list_products(p_dest_port => 'VET12', p_ids => array[tests.id('shock')])),
          19.5, 'Y1: list_products MOQ fiyatı aynı seçiciden (19,50)');
-- Doğrudan price_tiers yazımıyla bozulmuş, tekdüze olmayan kademeler (save_product bunu kabul etmez):
-- MOQ 100, kademeler 500@18 ve 2000@20. ESKİ yedek: en düşük eşikli = 18 (ucuz). YENİ: en pahalı = 20.
delete from public.price_tiers where product_id = tests.id('shock');
insert into public.price_tiers (product_id, min_qty, unit_price_usd) values (tests.id('shock'), 500, 18), (tests.id('shock'), 2000, 20);
select is((public.estimate_landed_cost(tests.id('shock'), 100, 'VET12') ->> 'unit_price_usd')::numeric, 20::numeric,
          'Y1: en düşük eşiğin altında EN PAHALI kademe (eski: 18)');
select is((select price_moq_usd from public.list_products(p_dest_port => 'VET12', p_ids => array[tests.id('shock')])),
          (public.estimate_landed_cost(tests.id('shock'), null, 'VET12') ->> 'unit_price_usd')::numeric,
          'Y1: list_products ve estimate_landed_cost aynı seçiciyi kullanıyor');
select is((public.estimate_landed_cost(tests.id('shock'), 600, 'VET12') ->> 'unit_price_usd')::numeric, 18::numeric,
          'Y1: eşiğe uyan kademe varsa o uygulanır (600 → 500 kademesi)');
select tests.login(tests.u('01'));
select throws_ok($$ select public.save_product(tests.id('shock'), tests.prod('{"moq":100}'), '[{"min_qty":500,"unit_price_usd":18}]', '[]') $$,
                 '22023', 'invalid_input', 'Y1: save_product ilk kademe eşiği MOQ''dan farklıysa reddeder (000002 kuralı)');
reset role;

-- ═════════ D1 · uç miktarlar ═════════
select throws_ok($$ select public.estimate_landed_cost(tests.id('mono'), 1e12, 'VET12') $$, '22023', 'invalid_qty',
                 'D1: 1e12 adet → invalid_qty (eski: 22003 integer out of range)');
select throws_ok($$ select public.estimate_landed_cost(tests.id('mono'), 'NaN'::numeric, 'VET12') $$, '22023', 'invalid_qty',
                 'D1: NaN → invalid_qty (eski: ham dönüşüm hatası)');

-- ═════════ Y4 · list_products ═════════
select is((select count(*) from public.list_products(p_dest_port => 'VET12', p_supplier => tests.id('co_s1')::text, p_sort => 'newest', p_limit => 2)),
          2::bigint, 'Y4: sayfa boyu korunur');
select is((select distinct total_count from public.list_products(p_dest_port => 'VET12', p_supplier => tests.id('co_s1')::text, p_sort => 'newest', p_limit => 2)),
          3::bigint, 'Y4: total_count LIMIT''ten bağımsız (3 etkin ürün)');
select is((select count(*) from public.list_products(p_dest_port => 'VET12', p_supplier => tests.id('co_s1')::text, p_sort => 'newest', p_limit => 2, p_offset => 2)),
          1::bigint, 'Y4: ikinci sayfa kalan ürünü verir');
select results_eq($$ select price_moq_usd from public.list_products(p_dest_port => 'VET12', p_supplier => tests.id('co_s1')::text, p_sort => 'price_asc') $$,
                  $$ values (20::numeric), (100::numeric), (225::numeric) $$, 'Y4: price_asc sırası (MOQ fiyatı)');
select is((select landed_unit_usd from public.list_products(p_dest_port => 'VET12', p_ids => array[tests.id('sofa')], p_sort => 'newest')),
          (public.estimate_landed_cost(tests.id('sofa'), null, 'VET12') ->> 'per_unit_usd')::numeric,
          'Y4: sayfa yolunda indirilmiş maliyet = estimate_landed_cost(MOQ)');
select results_eq($$ select id from public.list_products(p_dest_port => 'VET12', p_supplier => tests.id('co_s1')::text, p_sort => 'landed_asc') $$,
                  $$ select id from public.list_products(p_dest_port => 'VET12', p_supplier => tests.id('co_s1')::text, p_sort => 'newest')
                     order by landed_unit_usd, created_at desc, id $$, 'Y4: landed_asc sırası indirilmiş maliyete göre');

-- ═════════ Y3 · teklifte incoterm ↔ navlun ═════════
select tests.login(tests.u('01'));
select throws_ok($$ select public.send_quote(tests.id('conv'), '{"incoterm":"FOB","freight_usd":500}', '[{"description":"x","qty":10,"unit_price_usd":0.105}]') $$,
                 '22023', 'invalid_input', 'Y3: FOB + navlun 500 reddedilir (eski: toplam 501,05 kabul)');
select throws_ok($$ select public.send_quote(tests.id('conv'), '{"incoterm":"EXW","freight_usd":1}', '[{"description":"x","qty":10,"unit_price_usd":0.105}]') $$,
                 '22023', 'invalid_input', 'Y3: EXW + navlun reddedilir');
select tests.keep('q_cfr', public.send_quote(tests.id('conv'),
  '{"incoterm":"CFR","dest_port":"VELAG","freight_usd":500,"origin_port":"TRMER"}', '[{"description":"Galletas","qty":10,"unit_price_usd":0.105}]'));
select tests.keep('q_fob', public.send_quote(tests.id('conv'),
  '{"incoterm":"FOB","freight_usd":0,"origin_port":"TRMER","dest_port":"VELAG"}', '[{"description":"Lote","qty":10,"unit_price_usd":1,"cbm":1.0}]'));
reset role;
select is((select total_usd from public.quotes where id = tests.id('q_cfr')), 501.05::numeric, 'Y3: CFR navlunu toplama girer (501,05)');
select is((select freight_usd from public.quotes where id = tests.id('q_fob')), 0::numeric, 'Y3: FOB navlunsuz kabul');

-- ═════════ O8 · iş günü (Caracas) ═════════
select is(private.business_today(), (now() at time zone 'America/Caracas')::date, 'O8: business_today = Caracas takvim günü');
select is(('2026-12-07 01:00+00'::timestamptz at time zone 'America/Caracas')::date, '2026-12-06'::date,
          'O8: UTC 7 Ara 01:00 Caracas''ta hâlâ 6 Ara (UTC current_date ile teklif 20:00''de bitiyordu)');
update public.quotes set valid_until = private.business_today() where id = tests.id('q_cfr');
select tests.login(tests.u('02'));
select tests.keep('o1', public.respond_quote(tests.id('q_cfr'), true));
select tests.keep('o2', public.respond_quote(tests.id('q_fob'), true));
reset role;
select isnt(tests.id('o1'), null, 'O8: valid_until = iş günü olan teklif kabul edilir');

-- ═════════ O1 / O2 / O3 · ödeme ═════════
select tests.login(tests.u('01'));
select public.advance_order(tests.id('o1'), 'proforma_sent');
reset role;
select tests.login(tests.u('02'));
select throws_ok($$ select public.report_payment(tests.id('o1'), 'zelle', 99999, 'x', null) $$, '22023', 'invalid_input',
                 'O1: 501,05 $ siparişe 99.999 $ bildirilemez (eski: kabul, paid_usd 99.999,01)');
select throws_ok($$ select public.report_payment(tests.id('o1'), 'zelle', 551.17, 'x', null) $$, '22023', 'invalid_input',
                 'O1: kalan × 1,10 = 551,16 üstü reddedilir');
select tests.keep('pay1', public.report_payment(tests.id('o1'), 'zelle', 300, 'ZL-1', null));
reset role;
select is((select payload ->> 'status' from public.notifications where kind = 'payment_reported' and payload ->> 'payment_id' = tests.id('pay1')::text),
          'payment_reported', 'O2: payment_reported bildirimi güncel durumu taşır (eski: proforma_sent)');
select is((select count(*) from public.notifications n where n.user_id = tests.u('01') and n.payload ->> 'order_id' = tests.id('o1')::text
             and (n.kind = 'payment_reported' or (n.kind = 'order_status' and n.payload ->> 'status' = 'payment_reported'))),
          1::bigint, 'O3: ödeme bildirimi tedarikçiye TEK bildirim üretir (eski: payment_reported + order_status)');
select tests.login(tests.u('01'));
select public.confirm_payment(tests.id('pay1'));
reset role;
select is((select payload ->> 'status' from public.notifications where kind = 'payment_confirmed' and payload ->> 'payment_id' = tests.id('pay1')::text),
          'payment_confirmed', 'O2: payment_confirmed bildirimi güncel durumu taşır (eski: payment_reported)');
select is((select (payload ->> 'paid_usd')::numeric from public.notifications where kind = 'payment_confirmed' and payload ->> 'payment_id' = tests.id('pay1')::text),
          300::numeric, 'O2: payment_confirmed bildirimi güncel paid_usd taşır (eski: 0)');
select is((select count(*) from public.notifications n where n.user_id = tests.u('02') and n.payload ->> 'order_id' = tests.id('o1')::text
             and (n.kind = 'payment_confirmed' or (n.kind = 'order_status' and n.payload ->> 'status' = 'payment_confirmed'))),
          1::bigint, 'O3: onay alıcıya TEK bildirim üretir (eski: payment_confirmed + order_status)');
select is((select paid_usd from public.orders where id = tests.id('o1')), 300::numeric, 'O2: paid_usd onaylı ödemeler toplamı');
select tests.login(tests.u('02'));
select throws_ok($$ select public.report_payment(tests.id('o1'), 'zelle', 221.17, 'x', null) $$, '22023', 'invalid_input',
                 'O1: onaydan sonra kalan 201,05 × 1,10 = 221,16 üstü reddedilir');
select lives_ok($$ select public.report_payment(tests.id('o1'), 'zelle', 221.16, 'x', null) $$, 'O1: %10 pay içindeki fazla ödeme kabul');
reset role;
select tests.login(tests.u('01'));
select lives_ok($$ select public.advance_order(tests.id('o1'), 'in_production') $$, 'O3: diğer geçişlerde order_status bildirimi sürüyor');
reset role;
select is((select count(*) from public.notifications n where n.user_id = tests.u('02') and n.kind = 'order_status'
             and n.payload ->> 'order_id' = tests.id('o1')::text and n.payload ->> 'status' = 'in_production'),
          1::bigint, 'O3: in_production order_status bildirimi alıcıya gidiyor');

-- ═════════ Y5 / O6 · RLS: davranış birebir aynı (eski yardımcılarla karşılaştırma) ═════════
-- Mesajlar: test konuşmalarına birer mesaj
insert into public.messages (conversation_id, sender_id, kind, body, lang) values
  (tests.id('conv'), tests.u('02'), 'text', 't12 b1', 'es'),
  (tests.id('conv2'), tests.u('03'), 'text', 't12 b2', 'es');
insert into storage.objects (bucket_id, name) values
  ('chat', tests.id('conv')::text || '/a.txt'),
  ('chat', tests.id('conv2')::text || '/b.txt'),
  ('chat', upper(tests.id('conv')::text) || '/buyuk.txt'),
  ('chat', 'bozuk-klasor/c.txt'),
  ('docs', tests.id('o1')::text || '/p.pdf'),
  ('docs', tests.id('o2')::text || '/q.pdf');

create function tests.capture(p_user uuid) returns void language plpgsql as $$
begin
  delete from tests.v;
  perform tests.login(p_user);
  insert into tests.v select 'msg', m.id::text from public.messages m where m.conversation_id in (tests.id('conv'), tests.id('conv2'));
  insert into tests.v select 'co', c.id::text from public.companies c where c.id in (tests.id('co_s1'), tests.id('co_s2'), tests.id('co_b1'), tests.id('co_b2'));
  insert into tests.v select 'pr', p.id::text from public.profiles p where p.id in (tests.u('01'), tests.u('02'), tests.u('03'), tests.u('04'));
  insert into tests.v select 'obj', o.name from storage.objects o where o.bucket_id in ('chat', 'docs')
     and (o.name like tests.id('conv')::text || '/%' or o.name like tests.id('conv2')::text || '/%'
          or o.name like upper(tests.id('conv')::text) || '/%' or o.name like 'bozuk-klasor/%'
          or o.name like tests.id('o1')::text || '/%' or o.name like tests.id('o2')::text || '/%');
  perform set_config('role', 'postgres', true);
end $$;
-- Eski politika ifadeleri (kâhin): aynı JWT ile postgres olarak, eski işlevler/metin karşılaştırması.
create function tests.oracle() returns table (k text, id text) language sql as $$
  select 'msg', m.id::text from public.messages m
   where m.conversation_id in (tests.id('conv'), tests.id('conv2')) and private.is_conversation_participant(m.conversation_id)
  union all
  select 'co', c.id::text from public.companies c
   where c.id in (tests.id('co_s1'), tests.id('co_s2'), tests.id('co_b1'), tests.id('co_b2'))
     and (c.kind = 'supplier' or c.owner_id = auth.uid() or public.is_admin() or private.is_counterpart_of(c.id))
  union all
  select 'pr', p.id::text from public.profiles p
   where p.id in (tests.u('01'), tests.u('02'), tests.u('03'), tests.u('04'))
     and (p.id = auth.uid() or public.is_admin() or private.is_counterpart_profile(p.id))
  union all
  select 'obj', o.name from storage.objects o
   where o.bucket_id in ('chat', 'docs')
     and (o.name like tests.id('conv')::text || '/%' or o.name like tests.id('conv2')::text || '/%'
          or o.name like upper(tests.id('conv')::text) || '/%' or o.name like 'bozuk-klasor/%'
          or o.name like tests.id('o1')::text || '/%' or o.name like tests.id('o2')::text || '/%')
     and ((o.bucket_id = 'chat' and exists (select 1 from public.conversations c where c.id::text = (storage.foldername(o.name))[1]
                                              and public.current_company_id() in (c.buyer_company_id, c.supplier_company_id)))
       or (o.bucket_id = 'docs' and exists (select 1 from public.orders x where x.id::text = (storage.foldername(o.name))[1]
                                              and public.current_company_id() in (x.buyer_company_id, x.supplier_company_id))))
$$;

select tests.capture(tests.u('02'));
select set_eq('select k, id from tests.v', 'select * from tests.oracle()', 'Y5/O6: B1 için mesaj/şirket/profil/depolama görünürlüğü eskisiyle aynı');
select is((select count(*) from tests.v where k = 'obj'), 3::bigint, 'O6: B1 kendi sohbet dosyasını + iki sipariş belgesini görür (büyük harfli klasör yine görünmez)');
select tests.capture(tests.u('03'));
select set_eq('select k, id from tests.v', 'select * from tests.oracle()', 'Y5/O6: B2 için görünürlük eskisiyle aynı');
select tests.capture(tests.u('01'));
select set_eq('select k, id from tests.v', 'select * from tests.oracle()', 'Y5/O6: S1 için görünürlük eskisiyle aynı');
select is((select count(*) from tests.v where k = 'pr'), 2::bigint, 'Y5: S1 kendisini ve karşı tarafı (B1) görür');
select tests.capture(tests.u('04'));
select set_eq('select k, id from tests.v', 'select * from tests.oracle()', 'Y5/O6: S2 için görünürlük eskisiyle aynı');
reset role;
select set_config('request.jwt.claims', '', true);
select ok(not exists (select 1 from pg_policies
                       where (schemaname, tablename, policyname) in (('public', 'messages', 'messages_select'), ('public', 'companies', 'companies_select'),
                                                                    ('public', 'profiles', 'profiles_select'), ('public', 'rfqs', 'rfqs_select'),
                                                                    ('storage', 'objects', 'chat_read'), ('storage', 'objects', 'chat_insert'),
                                                                    ('storage', 'objects', 'docs_read'), ('storage', 'objects', 'docs_insert'))
                         and coalesce(qual, '') || coalesce(with_check, '') ~ '(is_conversation_participant|is_counterpart_of|is_counterpart_profile|participant_text)\('),
          'Y5/O6: politikalar satır başına yardımcı çağırmıyor (ilişkisiz küme alt sorgusu)');
select tests.login(tests.u('02'));
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('chat', tests.id('conv2')::text || '/sizma.txt') $$, '42501', null,
                 'O6: başkasının sohbet klasörüne yükleme hâlâ reddedilir');
select lives_ok($$ insert into storage.objects (bucket_id, name) values ('chat', tests.id('conv')::text || '/yeni.txt') $$,
                'O6: kendi sohbet klasörüne yükleme serbest');
reset role;

-- ═════════ Y6 · yanıt süresi artımlı ═════════
-- conv2 (B2 ↔ S2): B2 T, B2 T+10, S2 T+30 (yanıt 30 dk), S2 T+31, B2 T+60 (B2 yanıtı 30 dk), S2 T+120 (yanıt 60 dk)
delete from public.messages where conversation_id = tests.id('conv2');
insert into public.messages (conversation_id, sender_id, kind, body, lang, created_at)
select tests.id('conv2'), tests.u(s), 'text', 'y6', 'es', now() - interval '1 day' + make_interval(mins => m)
  from (values ('03', 0), ('03', 10), ('04', 30), ('04', 31), ('03', 60), ('04', 120)) v(s, m) order by m;
select is((select avg_response_minutes from public.companies where id = tests.id('co_s2')), 45,
          'Y6: tedarikçi ortalaması artımlı: (30 + 60) / 2 = 45');
select is((select avg_response_minutes from public.companies where id = tests.id('co_b2')), 30, 'Y6: alıcı yanıtı T+60 − T+30 = 30 dk (karşı dizinin başından)');
select is((select count(*) from private.response_samples where conversation_id = tests.id('conv2')), 3::bigint, 'Y6: üç yanıt örneği');
select private.recalc_response_minutes(tests.id('co_s2'));
select is((select avg_response_minutes from public.companies where id = tests.id('co_s2')), 45,
          'Y6: tam yeniden hesap artımlı sonuçla aynı');

-- ═════════ Y7 / O7 / D4 · dizinler ═════════
select has_index('public', 'quotes', 'quotes_supplier', 'Y7: quotes(supplier_company_id, created_at desc)');
select has_index('public', 'quotes', 'quotes_buyer', 'Y7: quotes(buyer_company_id, created_at desc)');
select has_index('public', 'messages', 'messages_product', 'O7: messages(product_id)');
select has_index('public', 'messages', 'messages_rfq', 'O7: messages(rfq_id)');
select has_index('public', 'messages', 'messages_sender', 'O7: messages(sender_id, …)');
select has_index('public', 'quote_items', 'quote_items_product', 'O7: quote_items(product_id)');
select has_index('public', 'favorites', 'favorites_product', 'O7: favorites(product_id)');
select has_index('public', 'orders', 'orders_conversation', 'O7: orders(conversation_id)');
select hasnt_index('public', 'freight_rates', 'freight_rates_lookup', 'D4: yinelenen freight_rates_lookup kaldırıldı');

-- ═════════ Realtime · quotes ═════════
select ok(exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'quotes'),
          'Realtime: quotes supabase_realtime yayınında');
select tests.login(tests.u('03'));
select is((select count(*) from public.quotes where id in (tests.id('q_cfr'), tests.id('q_fob'))), 0::bigint,
          'Realtime/RLS: üçüncü taraf teklif satırlarını görmez');
reset role;
select tests.login(tests.u('02'));
select is((select count(*) from public.quotes where id in (tests.id('q_cfr'), tests.id('q_fob'))), 2::bigint, 'Realtime/RLS: alıcı kendi tekliflerini görür');
reset role;
select tests.login(tests.u('01'));
select is((select count(*) from public.quotes where id in (tests.id('q_cfr'), tests.id('q_fob'))), 2::bigint, 'Realtime/RLS: tedarikçi kendi tekliflerini görür');
reset role;

-- ═════════ yetkiler ═════════
select ok(has_function_privilege('anon', 'private.business_today()', 'execute')
          and has_function_privilege('anon', 'private.tier_price_for(uuid, numeric)', 'execute'), 'anon: iş günü ve kademe seçici (görünüm / herkese açık RPC)');
select ok(not has_function_privilege('authenticated', 'private.recalc_response_minutes(uuid)', 'execute')
          and not has_function_privilege('authenticated', 'private.record_response(uuid, uuid, uuid, uuid, timestamptz)', 'execute'),
          'yanıt süresi iç işlevleri istemciye kapalı');
select ok(not has_table_privilege('authenticated', 'private.response_samples', 'select'), 'response_samples istemciye kapalı');
select ok(not has_function_privilege('anon', 'private.my_conversation_ids()', 'execute'), 'anon: konuşma kimlik kümesi kapalı');

select * from finish();
rollback;
