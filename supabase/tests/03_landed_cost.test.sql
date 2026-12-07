-- İndirilmiş maliyet aritmetiği: elle hesaplanmış sayılarla LCL, FCL, navlunsuz ve varsayılan oran.
begin;
create extension if not exists pgtap with schema extensions;

-- ── yardımcılar (her test dosyasında aynı) ──
create schema tests;
grant usage on schema tests to anon, authenticated;
create table tests.ids (name text primary key, id uuid);
grant all on tests.ids to anon, authenticated;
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
create function tests.as_anon() returns void language plpgsql as $$
begin
  perform set_config('role', 'anon', true);
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
end $$;
create function tests.keep(p_name text, p_id uuid) returns uuid language sql as $$
  insert into tests.ids values (p_name, p_id) on conflict (name) do update set id = excluded.id returning id;
$$;
create function tests.id(p_name text) returns uuid language sql stable as $$
  select id from tests.ids where name = p_name;
$$;
grant execute on all functions in schema tests to anon, authenticated;

select plan(39);

-- ── fikstürler: kendi limanları/oranları (tohum verisinden bağımsız) ──
insert into public.ports (code, name, country, role) values ('TRTST', 'Test TR', 'TR', 'origin'), ('VETST', 'Test VE', 'VE', 'destination');
-- 40HC: 6800 $ / 68 m³ = 100 $/m³ · 20DC kullanılmamalı
insert into public.freight_rates (origin_port, dest_port, container_type, usd, usable_cbm, transit_days, valid_from) values
  ('TRTST', 'VETST', '40HC', 6800, 68, 30, current_date - 1),
  ('TRTST', 'VETST', '20DC', 1000, 28, 30, current_date - 1),
  ('TRTST', 'VETST', '40HC', 9999, 68, 30, current_date + 10);   -- gelecekteki oran yok sayılır
insert into public.duty_rates (hs_chapter, ad_valorem_pct, iva_pct, customs_fee_pct) values ('98', 20, 16, 1);
insert into public.fx_rates (rate, source, fetched_at) values (100, 'TEST', now() + interval '1 day');
select tests.mkuser('eeeeeeee-0000-4000-8000-0000000000e5', 's@landed.test');
with c as (insert into public.categories (slug, name) values ('landed-cat', '{"es":"Landed"}') returning id)
select tests.keep('cat', id) from c;
select tests.login('eeeeeeee-0000-4000-8000-0000000000e5');
select tests.keep('co', public.complete_onboarding('supplier', 'Lale', 'Landed Test', null, null, null, 'tr'));
-- p1: koli 10 adet / 0,1 m³, fasıl 98 (%20), kademe 100 → 5,00 · 500 → 4,00
with p as (insert into public.products (company_id, category_id, slug, title, hs_code, moq, fob_port, lead_time_days, status, units_per_carton, carton_cbm)
           values (public.current_company_id(), tests.id('cat'), 'landed-p1', '{"es":"P1"}', '980000', 100, 'TRTST', 10, 'active', 10, 0.1)
           returning id)
select tests.keep('p1', id) from p;
-- p2: paketleme verisi yok, fasıl yok (kategoride de yok) → %15 varsayılan
with p as (insert into public.products (company_id, category_id, slug, title, moq, fob_port, lead_time_days, status)
           values (public.current_company_id(), tests.id('cat'), 'landed-p2', '{"es":"P2"}', 200, 'TRTST', 10, 'active')
           returning id)
select tests.keep('p2', id) from p;
insert into public.price_tiers (product_id, min_qty, unit_price_usd) values
  (tests.id('p1'), 100, 5.00), (tests.id('p1'), 500, 4.00), (tests.id('p2'), 200, 5.00);
reset role;

create table tests.r (name text primary key, j jsonb);
grant all on tests.r to anon, authenticated;

-- ── LCL: qty 250 (anon olarak) ──
-- goods 250×5 = 1250,00 · 25 koli · 2,5 m³ < 68 → lcl · navlun 100×2,5 = 250,00
-- sigorta %0,5×1500 = 7,50 · CIF 1507,50 · vergi %20 = 301,50 · hizmet %1 = 15,075 → 15,08
-- IVA %16 × (1507,50+301,50+15,08 = 1824,08) = 291,8528 → 291,85 · toplam 2115,93 · birim 8,4637
-- kur 100 → 211593,00 Bs · birim 846,37 Bs
select tests.as_anon();
insert into tests.r values ('lcl', public.estimate_landed_cost(tests.id('p1'), 250, 'VETST'));
reset role;
select is((select (j->>'unit_price_usd')::numeric from tests.r where name='lcl'), 5.00::numeric, 'lcl: kademe fiyatı 5,00');
select is((select (j->>'goods_usd')::numeric from tests.r where name='lcl'), 1250.00::numeric, 'lcl: mal bedeli');
select is((select (j->>'cartons')::numeric from tests.r where name='lcl'), 25::numeric, 'lcl: koli');
select is((select (j->>'cbm')::numeric from tests.r where name='lcl'), 2.5::numeric, 'lcl: m³');
select is((select j->>'basis' from tests.r where name='lcl'), 'lcl', 'lcl: esas');
select is((select (j->>'freight_usd')::numeric from tests.r where name='lcl'), 250.00::numeric, 'lcl: navlun m³ payı (40HC oranı)');
select is((select (j->>'insurance_usd')::numeric from tests.r where name='lcl'), 7.50::numeric, 'lcl: sigorta');
select is((select (j->>'cif_usd')::numeric from tests.r where name='lcl'), 1507.50::numeric, 'lcl: CIF');
select is((select (j->>'duty_pct')::numeric from tests.r where name='lcl'), 20::numeric, 'lcl: fasıl oranı');
select is((select (j->>'duty_usd')::numeric from tests.r where name='lcl'), 301.50::numeric, 'lcl: vergi');
select is((select (j->>'customs_fee_usd')::numeric from tests.r where name='lcl'), 15.08::numeric, 'lcl: gümrük hizmeti');
select is((select (j->>'iva_usd')::numeric from tests.r where name='lcl'), 291.85::numeric, 'lcl: IVA');
select is((select (j->>'total_usd')::numeric from tests.r where name='lcl'), 2115.93::numeric, 'lcl: toplam');
select is((select (j->>'per_unit_usd')::numeric from tests.r where name='lcl'), 8.4637::numeric, 'lcl: birim');
select is((select (j->>'total_ves')::numeric from tests.r where name='lcl'), 211593.00::numeric, 'lcl: toplam Bs');
select is((select (j->>'per_unit_ves')::numeric from tests.r where name='lcl'), 846.37::numeric, 'lcl: birim Bs');
select is((select (j->>'transit_days')::int from tests.r where name='lcl'), 30, 'lcl: transit gün');
select is((select (j->>'freight_included')::boolean from tests.r where name='lcl'), true, 'lcl: navlun dahil');

-- ── FCL: qty 7000 ──
-- goods 7000×4 = 28000,00 · 700 koli · 70 m³ ≥ 68 → fcl, 2 konteyner yeri (containers)
-- navlun (20261206000004, K1): 1 tam 40HC 6800 + artan 2 m³ LCL 100×2 = 200 → 7000,00
--   (eskiden 2×6800 = 13600,00 — 2 m³ fazlası tam konteyner sayılıyordu)
-- sigorta %0,5×35000 = 175,00 · CIF 35175,00 · vergi 7035,00 · hizmet 351,75
-- IVA %16 × 42561,75 = 6809,88 · toplam 49371,63 · birim 7,0531
insert into tests.r values ('fcl', public.estimate_landed_cost(tests.id('p1'), 7000, 'VETST'));
select is((select (j->>'unit_price_usd')::numeric from tests.r where name='fcl'), 4.00::numeric, 'fcl: üst kademe fiyatı');
select is((select j->>'basis' from tests.r where name='fcl'), 'fcl', 'fcl: esas');
select is((select (j->>'containers')::int from tests.r where name='fcl'), 2, 'fcl: konteyner sayısı');
select is((select (j->>'freight_usd')::numeric from tests.r where name='fcl'), 7000.00::numeric, 'fcl: navlun (1 FCL + 2 m³ LCL)');
select is((select (j->>'insurance_usd')::numeric from tests.r where name='fcl'), 175.00::numeric, 'fcl: sigorta');
select is((select (j->>'duty_usd')::numeric from tests.r where name='fcl'), 7035.00::numeric, 'fcl: vergi');
select is((select (j->>'iva_usd')::numeric from tests.r where name='fcl'), 6809.88::numeric, 'fcl: IVA');
select is((select (j->>'total_usd')::numeric from tests.r where name='fcl'), 49371.63::numeric, 'fcl: toplam');
select is((select (j->>'per_unit_usd')::numeric from tests.r where name='fcl'), 7.0531::numeric, 'fcl: birim');

-- ── Navlunsuz: paketleme verisi yok, varsayılan %15 ──
-- goods 200×5 = 1000,00 · navlun null · sigorta 5,00 · CIF 1005,00 · vergi %15 = 150,75
-- hizmet 10,05 · IVA %16 × 1165,80 = 186,528 → 186,53 · toplam 1352,33 · birim 6,7617
insert into tests.r values ('nofreight', public.estimate_landed_cost(tests.id('p2'), null, 'VETST'));
select is((select j->'cbm' from tests.r where name='nofreight'), 'null'::jsonb, 'paketleme yok: cbm null');
select is((select j->'freight_usd' from tests.r where name='nofreight'), 'null'::jsonb, 'paketleme yok: navlun null (0 değil)');
select is((select (j->>'freight_included')::boolean from tests.r where name='nofreight'), false, 'paketleme yok: navlun hariç işaretli');
select is((select (j->>'duty_pct')::numeric from tests.r where name='nofreight'), 15::numeric, 'fasıl yok: %15 varsayılan');
select is((select (j->>'qty')::numeric from tests.r where name='nofreight'), 200::numeric, 'miktar verilmezse MOQ');
select is((select (j->>'total_usd')::numeric from tests.r where name='nofreight'), 1352.33::numeric, 'navlunsuz toplam');
select is((select (j->>'per_unit_usd')::numeric from tests.r where name='nofreight'), 6.7617::numeric, 'navlunsuz birim');

-- ── list_products aynı hesabı MOQ için verir ──
-- p1 MOQ 100: goods 500 · 1 m³ · navlun 100 · sigorta 3 · CIF 603 · vergi 120,60 · hizmet 6,03
-- IVA 116,74 · toplam 846,37 · birim 8,4637
select tests.as_anon();
select is((select landed_unit_usd from public.list_products(p_dest_port => 'VETST', p_supplier => 'landed-test') where slug = 'landed-p1'),
  8.4637::numeric, 'list_products: MOQ indirilmiş birim maliyet');
select is((select landed_unit_usd from public.list_products(p_dest_port => 'VETST', p_supplier => 'landed-test') where slug = 'landed-p1'),
  (public.estimate_landed_cost(tests.id('p1'), 100, 'VETST')->>'per_unit_usd')::numeric, 'list_products = estimate_landed_cost (MOQ)');
select is((select freight_included from public.list_products(p_dest_port => 'VETST', p_supplier => 'landed-test') where slug = 'landed-p2'),
  false, 'list_products: navlunsuz ürün işaretli');
select is((select count(*) from public.list_products(p_dest_port => 'VETST', p_query => 'p1', p_supplier => 'landed-test')), 1::bigint,
  'list_products: arama süzgeci');
select throws_ok($$ select public.estimate_landed_cost(tests.id('p1'), 10, 'TRMER') $$, '22023', 'invalid_port', 'varış limanı olmayan kod reddedilir');
reset role;

select * from finish();
rollback;
