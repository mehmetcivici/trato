-- Dalga 3: list_products p_ids, product_detail, önizleme çevirisi, görsel lisansı, reference_data.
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

-- ── fikstürler ──
create table tests.d (j jsonb);
create table tests.rd (j jsonb);
grant all on tests.d, tests.rd to anon, authenticated;
select tests.mkuser('77777777-0000-4000-8000-000000000001', 'sup@w3.test');
select tests.mkuser('77777777-0000-4000-8000-000000000002', 'buy@w3.test');
select tests.mkuser('77777777-0000-4000-8000-000000000003', 'buy2@w3.test');
with c as (insert into public.categories (slug, name, hs_chapter, sort) values ('w3-parent', '{"es":"Padre"}', '39', 900) returning id)
select tests.keep('cat_parent', id) from c;
with c as (insert into public.categories (slug, name, parent_id, sort) values ('w3-child', '{"es":"Hijo"}', tests.id('cat_parent'), 1) returning id)
select tests.keep('cat_child', id) from c;

select tests.login('77777777-0000-4000-8000-000000000001');
select tests.keep('co_s', public.complete_onboarding('supplier', 'Ufuk', 'W3 Tedarik', null, null, null, 'tr'));
reset role;
-- created_at istemciye kapalı; sıralı fikstür için postgres ekler.
insert into public.products (company_id, category_id, slug, title, hs_code, moq, fob_port, lead_time_days, status, units_per_carton, carton_cbm, created_at)
select tests.id('co_s'), tests.id('cat_child'), 'w3-p' || i, jsonb_build_object('es', 'Producto ' || i), '392410',
       100, 'TRMER', 10, case when i = 9 then 'draft' else 'active' end::public.product_status, 10, 0.1, now() - (i || ' minutes')::interval
  from generate_series(1, 9) i;
insert into public.price_tiers (product_id, min_qty, unit_price_usd)
select p.id, t.q, t.price from public.products p cross join (values (100, 5.00), (500, 4.50), (2000, 4.00)) t(q, price)
 where p.slug like 'w3-p%';
insert into public.product_images (product_id, path, sort, credit)
select id, tests.id('co_s') || '/b.jpg', 1, '{"title":"B","author":"Ana","license":"CC BY-SA 4.0","license_url":"https://creativecommons.org/licenses/by-sa/4.0/","source_url":"https://commons.wikimedia.org/x"}'
  from public.products where slug = 'w3-p1';
insert into public.product_images (product_id, path, sort)
select id, tests.id('co_s') || '/a.jpg', 0 from public.products where slug = 'w3-p1';
reset role;
update public.companies set avg_response_minutes = 42 where id = tests.id('co_s');
select tests.login('77777777-0000-4000-8000-000000000002');
select tests.keep('co_b', public.complete_onboarding('buyer', 'Bruno', 'W3 Compras', null, null, null, 'es'));
reset role;
select tests.login('77777777-0000-4000-8000-000000000003');
select tests.keep('co_b2', public.complete_onboarding('buyer', 'Berta', 'W3 Compras 2', null, null, null, 'es'));
reset role;

-- ── list_products: p_ids + company_avg_response_minutes ──
select tests.as_anon();
select is((select count(*) from public.list_products(p_ids => array(select id from public.products where slug in ('w3-p1', 'w3-p3')))),
  2::bigint, 'p_ids: yalnız verilen ürünler');
select is((select count(*) from public.list_products(p_ids => array(select id from public.products where slug in ('w3-p1', 'w3-p9')))),
  1::bigint, 'p_ids: taslak ürün anon''a yine görünmez (RLS)');
select is((select company_avg_response_minutes from public.list_products(p_supplier => 'w3-tedarik') where slug = 'w3-p1'),
  42, 'company_avg_response_minutes');
select is((select count(*) from public.list_products(p_supplier => 'w3-tedarik', p_sort => 'newest')), 8::bigint,
  'p_ids olmadan eski çağrı aynı (8 aktif ürün)');

-- ── product_detail ──
select is(public.product_detail('w3-yok'), null::jsonb, 'bulunamazsa null');
select is(public.product_detail('w3-p9'), null::jsonb, 'anon taslak ürünü göremez → null');
insert into tests.d select public.product_detail('w3-p1', 'VEPBL');
select is((select j->'product'->>'slug' from tests.d), 'w3-p1', 'ürün alanları');
select ok((select not (j->'product' ? 'search') from tests.d), 'arama vektörü dönmez');
select is((select j->'category'->'parent'->>'slug' from tests.d), 'w3-parent', 'kategori + üst kategori');
select is((select jsonb_array_length(j->'images') from tests.d), 2, 'iki görsel');
select is((select j->'images'->0->>'path' from tests.d), (select tests.id('co_s')::text || '/a.jpg'), 'görseller sort sırasıyla');
select is((select j->'images'->0->>'thumb_path' from tests.d), (select tests.id('co_s')::text || '/a-thumb.jpg'), 'thumb_path türetilir');
select is((select j->'images'->1->'credit'->>'license' from tests.d), 'CC BY-SA 4.0', 'görsel lisansı');
select is((select jsonb_array_length(j->'tiers') from tests.d), 3, 'üç kademe');
select is((select (j->'tiers'->1->>'landed_unit_usd')::numeric from tests.d),
  (public.estimate_landed_cost((select id from public.products where slug = 'w3-p1'), 500, 'VEPBL')->>'per_unit_usd')::numeric,
  'kademe indirilmiş maliyeti = estimate(min_qty)');
select is((select j->'landed' from tests.d),
  public.estimate_landed_cost((select id from public.products where slug = 'w3-p1'), null, 'VEPBL'), 'landed = MOQ tam dökümü');
select is((select j->'landed'->>'dest_port' from tests.d), 'VEPBL', 'varış limanı parametresi');
select is((select j->'company'->>'slug' from tests.d), 'w3-tedarik', 'şirket vitrini (supplier_directory)');
select is((select (j->'company'->>'avg_response_minutes')::int from tests.d), 42, 'vitrin: yanıt süresi');
select is((select jsonb_array_length(j->'more_from_supplier') from tests.d), 6, 'aynı tedarikçiden 6 ürün');
select ok((select not exists (select 1 from jsonb_array_elements(j->'more_from_supplier') e where e->>'slug' = 'w3-p1') from tests.d),
  'diğer ürünlerde kendisi yok');
reset role;

-- ── önizleme çevirisi ──
select tests.login('77777777-0000-4000-8000-000000000002');
select tests.keep('conv', public.start_conversation(tests.id('co_s')));
select tests.keep('m1', (public.send_message(tests.id('conv'), 'Hola', 'es', gen_random_uuid())).id);
reset role;
update public.messages set created_at = now() - interval '1 minute' where id = tests.id('m1');
update public.conversations set last_message_at = now() - interval '1 minute' where id = tests.id('conv');
update public.messages set translations = '{"tr":"Merhaba"}' where id = tests.id('m1');
select is((select last_message_translations from public.conversations where id = tests.id('conv')), '{"tr":"Merhaba"}'::jsonb,
  'son mesajın çevirisi sonradan yazılınca konuşmaya eşitlenir');
select tests.login('77777777-0000-4000-8000-000000000001');
select tests.keep('m2', (public.send_message(tests.id('conv'), 'Merhaba, buyurun', 'tr', gen_random_uuid())).id);
reset role;
select is((select last_message_translations from public.conversations where id = tests.id('conv')), '{}'::jsonb,
  'yeni mesaj önizleme çevirisini sıfırlar (kendi çevirisi)');
update public.messages set translations = '{"tr":"Selam"}' where id = tests.id('m1');
select is((select last_message_translations from public.conversations where id = tests.id('conv')), '{}'::jsonb,
  'eski mesajın çevirisi önizlemeyi değiştirmez');
update public.messages set translations = '{"es":"Hola, adelante"}' where id = tests.id('m2');
select is((select last_message_translations ->> 'es' from public.conversations where id = tests.id('conv')), 'Hola, adelante',
  'son mesajın çevirisi eşitlenir');

-- ── reference_data ──
select tests.as_anon();
insert into tests.rd select public.reference_data();
select ok((select jsonb_array_length(j->'ports') >= 7 from tests.rd), 'limanlar');
select is((select c->'children'->0->>'slug' from tests.rd, jsonb_array_elements(j->'categories') c where c->>'slug' = 'w3-parent'),
  'w3-child', 'kategori ağacı');
select is((select (c->'children'->0->>'product_count')::int from tests.rd, jsonb_array_elements(j->'categories') c where c->>'slug' = 'w3-parent'),
  8, 'alt kategori aktif ürün sayısı');
select ok((select (j->'fx'->>'rate')::numeric > 0 and j->'fx'->>'source' is not null from tests.rd), 'son kur');
select is((select (j->'constants'->'usable_cbm'->>'40HC')::int from tests.rd), 68, 'sabitler: usable_cbm');
reset role;

select * from finish();
rollback;
