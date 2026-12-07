-- GTİP önek vergisi (en uzun önek), vergi aralığı uçları, navlun güveni, araştırma tohumu.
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

select plan(30);

-- ── tohum (seed_rates.sql) ──
select is((select count(*) from public.duty_rates), 42::bigint, 'tohum: 42 fasıl (duty_rates.json)');
select is((select ad_valorem_pct from public.duty_rates_hs where hs_prefix = '1902'), 40.00::numeric, 'tohum: makarna 1902 = %40');
select is((select ad_valorem_pct from public.duty_rates_hs where hs_prefix = '1101'), 20.00::numeric, 'tohum: un 1101 = %20');
select is((select usd from public.freight_rates where origin_port = 'TRMER' and dest_port = 'VELAG' and container_type = '40HC'),
  7300.00::numeric, 'tohum: navlun usd = aralık ortası (4100–10500)');

-- ── fikstürler ──
-- Kendi limanları ve oranları: 40HC 6800/68 = 100 $/m³; kur 100.
insert into public.ports (code, name, country, role) values ('TRTST', 'Test TR', 'TR', 'origin'), ('VETST', 'Test VE', 'VE', 'destination');
insert into public.freight_rates (origin_port, dest_port, container_type, usd, usd_low, usd_high, usable_cbm, transit_days, valid_from, as_of, confidence, source)
values ('TRTST', 'VETST', '40HC', 6800, 6000, 7600, 68, 30, current_date - 1, '2026-10', 'medium', 'test');
insert into public.fx_rates (rate, source, fetched_at) values (100, 'TEST', now() + interval '1 day');
-- 190219 için en uzun önek: %33 (30–36, high). Tohumda 1902 = %40, fasıl 19 = %20 (16–40).
insert into public.duty_rates_hs (hs_prefix, ad_valorem_pct, range_low, range_high, confidence) values ('190219', 33, 30, 36, 'high');

select tests.mkuser('ffffffff-0000-4000-8000-0000000000f6', 's@hs.test');
with c as (insert into public.categories (slug, name, hs_chapter) values ('hs-cat19', '{"es":"19"}', '19') returning id) select tests.keep('cat19', id) from c;
with c as (insert into public.categories (slug, name) values ('hs-catnone', '{"es":"-"}') returning id) select tests.keep('catnone', id) from c;
select tests.login('ffffffff-0000-4000-8000-0000000000f6');
select tests.keep('co', public.complete_onboarding('supplier', 'Hale', 'HS Test', null, null, null, 'tr'));
with p as (insert into public.products (company_id, category_id, slug, title, hs_code, moq, fob_port, lead_time_days, status, units_per_carton, carton_cbm)
  values (public.current_company_id(), tests.id('catnone'), 'hs-190219', '{"es":"a"}', '190219', 100, 'TRTST', 10, 'active', 10, 0.1),
         (public.current_company_id(), tests.id('catnone'), 'hs-190211', '{"es":"b"}', '190211', 100, 'TRTST', 10, 'active', 10, 0.1),
         (public.current_company_id(), tests.id('catnone'), 'hs-190410', '{"es":"c"}', '190410', 100, 'TRTST', 10, 'active', 10, 0.1),
         (public.current_company_id(), tests.id('cat19'),   'hs-nohs19', '{"es":"d"}', null,     100, 'TRTST', 10, 'active', 10, 0.1),
         (public.current_company_id(), tests.id('catnone'), 'hs-nohs',   '{"es":"e"}', null,     100, 'TRTST', 10, 'active', 10, 0.1)
  returning id, slug)
select tests.keep(slug, id) from p;
insert into public.price_tiers (product_id, min_qty, unit_price_usd)
select id, 100, 5.00 from public.products where slug like 'hs-%';
reset role;

-- ── en uzun önek eşleşmesi: 190219 > 1902 > fasıl 19 > varsayılan ──
create table tests.r (name text primary key, j jsonb);
grant all on tests.r to anon, authenticated;
select tests.as_anon();
insert into tests.r select slug, public.estimate_landed_cost(id, 250, 'VETST') from public.products where slug like 'hs-%';
reset role;
select is((select j->>'duty_basis' || ' ' || (j->>'duty_hs_prefix') || ' ' || (j->>'duty_pct') from tests.r where name = 'hs-190219'),
  'hs 190219 33.00', '190219 → 6 haneli önek (%33)');
select is((select j->>'duty_basis' || ' ' || (j->>'duty_hs_prefix') || ' ' || (j->>'duty_pct') from tests.r where name = 'hs-190211'),
  'hs 1902 40.00', '190211 → 4 haneli önek 1902 (%40)');
select is((select j->>'duty_basis' || ' ' || (j->>'hs_chapter') || ' ' || (j->>'duty_pct') from tests.r where name = 'hs-190410'),
  'chapter 19 20.00', '190410 → fasıl 19 (%20)');
select is((select (j->>'duty_range_low') || '–' || (j->>'duty_range_high') from tests.r where name = 'hs-190410'),
  '16.00–40.00', 'fasıl aralığı (p10–p90)');
select is((select j->>'duty_basis' || ' ' || (j->>'hs_chapter') from tests.r where name = 'hs-nohs19'),
  'chapter 19', 'hs_code yok → kategori faslı');
select is((select j->>'duty_basis' || ' ' || (j->>'duty_pct') || ' ' || (j->>'duty_confidence') from tests.r where name = 'hs-nohs'),
  'default 15 none', 'hiçbiri yok → varsayılan %15, güven none');
select is((select (j->>'duty_range_low') || '–' || (j->>'duty_range_high') from tests.r where name = 'hs-nohs'),
  '0–40', 'varsayılan aralık 0–40');
select is((select (j->>'duty_estimated')::boolean from tests.r where name = 'hs-nohs'), true, 'varsayılan → duty_estimated');

-- ── aralık uçları (qty 250; goods 1250 · navlun 250 · sigorta 7,50 · CIF 1507,50 · hizmet 15,08) ──
-- orta %33: vergi 497,48 · IVA %16×2020,06 = 323,21 · toplam 2343,27 · birim 9,3731
-- alt  %30: vergi 452,25 · IVA %16×1974,83 = 315,97 · toplam 2290,80 · birim 9,1632
-- üst  %36: vergi 542,70 · IVA %16×2065,28 = 330,44 · toplam 2395,72 · birim 9,5829
select is((select (j->>'duty_usd')::numeric from tests.r where name = 'hs-190219'), 497.48::numeric, 'orta: vergi');
select is((select (j->>'iva_usd')::numeric from tests.r where name = 'hs-190219'), 323.21::numeric, 'orta: IVA tabanı CIF+vergi+hizmet');
select is((select (j->>'total_usd')::numeric from tests.r where name = 'hs-190219'), 2343.27::numeric, 'orta: toplam');
select is((select (j->>'per_unit_usd')::numeric from tests.r where name = 'hs-190219'), 9.3731::numeric, 'orta: birim');
select is((select (j->>'total_usd_low')::numeric from tests.r where name = 'hs-190219'), 2290.80::numeric, 'alt uç: toplam');
select is((select (j->>'per_unit_usd_low')::numeric from tests.r where name = 'hs-190219'), 9.1632::numeric, 'alt uç: birim');
select is((select (j->>'total_usd_high')::numeric from tests.r where name = 'hs-190219'), 2395.72::numeric, 'üst uç: toplam');
select is((select (j->>'per_unit_usd_high')::numeric from tests.r where name = 'hs-190219'), 9.5829::numeric, 'üst uç: birim');
select is((select (j->>'duty_confidence') from tests.r where name = 'hs-190219'), 'high', 'önek güveni');
select is((select (j->>'per_unit_usd_low')::numeric = (j->>'per_unit_usd_high')::numeric from tests.r where name = 'hs-190211'), true,
  'tek oranlı önekte alt = üst');
select is((select j->>'freight_confidence' || ' ' || (j->>'freight_as_of') from tests.r where name = 'hs-190219'),
  'medium 2026-10', 'navlun güveni ve tarihi');
select is((select (j->>'freight_usd')::numeric from tests.r where name = 'hs-190219'), 250.00::numeric, 'navlun usd (orta) ile hesaplanır');

-- ── list_products ──
select tests.as_anon();
select is((select duty_confidence from public.list_products(p_dest_port => 'VETST', p_supplier => 'hs-test') where slug = 'hs-190219'),
  'high', 'list_products: duty_confidence');
select is((select duty_confidence from public.list_products(p_dest_port => 'VETST', p_supplier => 'hs-test') where slug = 'hs-nohs'),
  'none', 'list_products: varsayılan güven none');
select is((select landed_unit_usd from public.list_products(p_dest_port => 'VETST', p_supplier => 'hs-test') where slug = 'hs-190211'),
  (public.estimate_landed_cost(tests.id('hs-190211'), null, 'VETST')->>'per_unit_usd')::numeric,
  'list_products = estimate_landed_cost (önekli ürün, MOQ)');
select is((select count(*) from public.duty_rates_hs where hs_prefix = '1902'), 1::bigint, 'anon duty_rates_hs okur');
select throws_ok($$ insert into public.duty_rates_hs (hs_prefix, ad_valorem_pct) values ('9999', 1) $$, '42501', null,
  'anon duty_rates_hs yazamaz');
reset role;
select tests.login('ffffffff-0000-4000-8000-0000000000f6');
select throws_ok($$ insert into public.duty_rates_hs (hs_prefix, ad_valorem_pct) values ('9999', 1) $$, '42501', null,
  'admin olmayan duty_rates_hs yazamaz');
reset role;

select * from finish();
rollback;
