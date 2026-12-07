-- save_product (atomik ürün kaydı), yetim catalog nesneleri, payments realtime, resolve_duty.
begin;
create extension if not exists pgtap with schema extensions;

create schema tests;
grant usage on schema tests to anon, authenticated;
create table tests.ids (name text primary key, id uuid);
grant all on tests.ids to anon, authenticated;
create table tests.r (name text primary key, j jsonb);
grant all on tests.r to anon, authenticated;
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
-- Tedarikçi 1'in catalog yolu
create function tests.img(p_name text) returns text language sql stable as $$
  select tests.id('co_s1')::text || '/' || p_name || '.jpg';
$$;
-- Geçerli ürün gövdesi; p_patch ile alan değiştirilir.
create function tests.prod(p_patch jsonb default '{}') returns jsonb language sql stable as $$
  select jsonb_build_object(
    'category_id', tests.id('cat'),
    'title', jsonb_build_object('tr', 'Çay Bardağı Seti', 'es', 'Juego de vasos de té'),
    'description', jsonb_build_object('tr', 'Cam, 6''lı'),
    'specs', jsonb_build_array(jsonb_build_object('k', jsonb_build_object('tr', 'Malzeme'), 'v', 'Cam')),
    'hs_code', '7013.37', 'unit', 'set', 'moq', 100, 'fob_port', 'TRIST', 'lead_time_days', 20,
    'units_per_carton', 12, 'carton_cbm', 0.05, 'carton_kg', 8, 'sample_available', true, 'status', 'draft'
  ) || p_patch;
$$;
grant execute on all functions in schema tests to anon, authenticated;

select plan(42);

select tests.mkuser('10101010-0000-4000-8000-000000000001', 'sup1@t10.test');
select tests.mkuser('10101010-0000-4000-8000-000000000002', 'sup2@t10.test');
select tests.mkuser('10101010-0000-4000-8000-000000000003', 'buy@t10.test');

select tests.login('10101010-0000-4000-8000-000000000001');
select tests.keep('co_s1', public.complete_onboarding('supplier', 'Ayşe', 'T10 Cam', 'İstanbul', 'İstanbul', null, 'tr'));
reset role;
select tests.login('10101010-0000-4000-8000-000000000002');
select tests.keep('co_s2', public.complete_onboarding('supplier', 'Mert', 'T10 Diğer', 'Bursa', 'Bursa', null, 'tr'));
reset role;
select tests.login('10101010-0000-4000-8000-000000000003');
select tests.keep('co_b', public.complete_onboarding('buyer', 'Bea', 'T10 Compras', null, null, null, 'es'));
reset role;

with c as (insert into public.categories (slug, name, hs_chapter) values ('t10-cat', '{"es":"T10"}', '70') returning id)
select tests.keep('cat', id) from c;

-- Depoda yüklenmiş dosyalar (kullanıcı yüklemesi: owner_id dolu)
insert into storage.objects (bucket_id, name, owner_id) values
  ('catalog', tests.img('a'), '10101010-0000-4000-8000-000000000001'),
  ('catalog', tests.img('b'), '10101010-0000-4000-8000-000000000001'),
  ('catalog', tests.img('c'), '10101010-0000-4000-8000-000000000001'),
  ('catalog', tests.id('co_s2')::text || '/x.jpg', '10101010-0000-4000-8000-000000000002');

-- ── yetki ──
select ok(not has_function_privilege('anon', 'public.save_product(uuid, jsonb, jsonb, jsonb)', 'execute'), 'anon save_product çağıramaz');
select ok(has_function_privilege('anon', 'public.resolve_duty(text, uuid)', 'execute'), 'anon resolve_duty çağırabilir');
select ok(not has_function_privilege('authenticated', 'private.catalog_orphans(interval, int)', 'execute')
          and not has_function_privilege('authenticated', 'public.run_maintenance()', 'execute'), 'yetim temizliği yalnız service_role');

select tests.login('10101010-0000-4000-8000-000000000003');
select throws_ok($$ select public.save_product(null, tests.prod(), '[]', '[]') $$, '42501', 'not_supplier', 'alıcı ürün kaydedemez');
reset role;
select set_config('request.jwt.claims', '', true);
select throws_ok($$ select public.save_product(null, tests.prod(), '[]', '[]') $$, '42501', 'not_authenticated', 'oturumsuz ürün kaydedemez');

-- ── oluşturma ──
select tests.login('10101010-0000-4000-8000-000000000001');
insert into tests.r select 'c1', public.save_product(null, tests.prod(),
  '[{"min_qty":100,"unit_price_usd":2.5},{"min_qty":500,"unit_price_usd":2.1}]',
  jsonb_build_array(tests.img('a'), tests.img('b')));
select tests.keep('p', ((select j from tests.r where name = 'c1') ->> 'id')::uuid);
select matches((select j ->> 'slug' from tests.r where name = 'c1'), '^juego-de-vasos-de-te-[0-9a-f]{6}$', 'slug başlıktan (es) + 6 hane');
select is((select status::text || '|' || hs_code || '|' || (title ->> 'tr') || '|' || unit || '|' || company_id::text
             from public.products where id = tests.id('p')),
          'draft|701337|Çay Bardağı Seti|set|' || tests.id('co_s1')::text, 'ürün alanları yazıldı (GTİP noktasız, kendi şirketi)');
select is((select array_agg(min_qty::text || '@' || unit_price_usd::text order by min_qty) from public.price_tiers where product_id = tests.id('p')),
          array['100.00@2.5000', '500.00@2.1000'], 'iki kademe yazıldı');
select is((select array_agg(path order by sort) from public.product_images where product_id = tests.id('p')),
          array[tests.img('a'), tests.img('b')], 'görseller sırayla (ilk = kapak)');
select is((select j -> 'removed_paths' from tests.r where name = 'c1'), '[]'::jsonb, 'yeni üründe silinen görsel yok');

-- ── güncelleme: kademe/görsel eşitleme ──
insert into tests.r select 'u1', public.save_product(tests.id('p'),
  tests.prod('{"title":{"tr":"Çay Bardağı Seti 2"},"status":"active"}'),
  '[{"min_qty":100,"unit_price_usd":2.4},{"min_qty":1000,"unit_price_usd":1.9}]',
  jsonb_build_array(tests.img('c'), tests.img('a')));
select is((select array_agg(min_qty::text || '@' || unit_price_usd::text order by min_qty) from public.price_tiers where product_id = tests.id('p')),
          array['100.00@2.4000', '1000.00@1.9000'], 'kademeler tam listeye eşitlendi (500 silindi, 100 güncellendi)');
select is((select array_agg(path || '#' || sort order by sort) from public.product_images where product_id = tests.id('p')),
          array[tests.img('c') || '#0', tests.img('a') || '#1'], 'görseller eşitlendi: yeni kapak c, a ikinci, b silindi');
select is((select j -> 'removed_paths' from tests.r where name = 'u1'), jsonb_build_array(tests.img('b')), 'silinen yol döndü');
select is((select status::text || '|' || (title ->> 'tr') || '|' || coalesce(title ->> 'es', '-') from public.products where id = tests.id('p')),
          'active|Çay Bardağı Seti 2|-', 'durum ve başlık güncellendi (es kaldırıldı)');
select is((select j ->> 'slug' from tests.r where name = 'u1'), (select j ->> 'slug' from tests.r where name = 'c1'), 'güncellemede slug değişmez');

-- ── atomiklik: hata → hiçbir şey yazılmaz ──
select throws_ok($$ select public.save_product(tests.id('p'), tests.prod('{"title":{"tr":"YARIM"}}'),
  '[{"min_qty":100,"unit_price_usd":2},{"min_qty":200,"unit_price_usd":3}]', jsonb_build_array(tests.img('a'))) $$,
  '22023', 'invalid_input', 'artan fiyatlı kademe reddedilir');
select throws_ok($$ select public.save_product(tests.id('p'), tests.prod('{"title":{"tr":"YARIM"}}'),
  '[{"min_qty":100,"unit_price_usd":2}]', jsonb_build_array(tests.img('a'), tests.id('co_s2')::text || '/x.jpg')) $$,
  '22023', 'invalid_input', 'başka şirketin görsel yolu reddedilir (ürün güncellemesinden SONRA denetlenir)');
select throws_ok($$ select public.save_product(tests.id('p'), tests.prod('{"title":{"tr":"YARIM"}}'),
  '[{"min_qty":100,"unit_price_usd":2}]', jsonb_build_array(tests.img('yok'))) $$,
  '22023', 'invalid_input', 'depoda olmayan görsel reddedilir');
select is((select (title ->> 'tr') || '|' || status::text from public.products where id = tests.id('p')),
          'Çay Bardağı Seti 2|active', 'başarısız kayıtlar ürünü değiştirmedi');
select is((select count(*)::int from public.price_tiers where product_id = tests.id('p')) * 10
          + (select count(*)::int from public.product_images where product_id = tests.id('p')), 22, 'başarısız kayıtlar kademe/görsele dokunmadı');

-- ── doğrulama kuralları ──
select throws_ok($$ select public.save_product(null, tests.prod('{"status":"active"}'), '[]', '[]') $$,
  'P0001', 'no_price', 'yayında ürün kademesiz olamaz');
select throws_ok($$ select public.save_product(null, tests.prod(), '[{"min_qty":50,"unit_price_usd":2}]', '[]') $$,
  '22023', 'invalid_input', 'ilk kademe MOQ olmalı');
select throws_ok($$ select public.save_product(null, tests.prod('{"hs_code":"39A1"}'), '[]', '[]') $$,
  '22023', 'invalid_input', 'GTİP biçimi');
select throws_ok($$ select public.save_product(null, tests.prod('{"fob_port":"VELAG"}'), '[]', '[]') $$,
  '22023', 'invalid_input', 'FOB limanı çıkış limanı olmalı');
select throws_ok($$ select public.save_product(null, tests.prod('{"moq":"100"}'), '[]', '[]') $$,
  '22023', 'invalid_input', 'sayı alanı dize olamaz');
select throws_ok($$ select public.save_product(null, tests.prod('{"title":{"es":"Solo es"}}'), '[]', '[]') $$,
  '22023', 'invalid_input', 'tr başlık zorunlu');
select throws_ok($$ select public.save_product(null, tests.prod('{"lead_time_days":2.5}'), '[]', '[]') $$,
  '22023', 'invalid_input', 'termin tam sayı');
select throws_ok($$ select public.save_product(null, tests.prod(), '[]', jsonb_build_array(tests.img('a'), tests.img('a'))) $$,
  '22023', 'invalid_input', 'aynı görsel iki kez olamaz');
select lives_ok($$ select public.save_product(null, tests.prod('{"hs_code":null,"units_per_carton":null,"carton_cbm":null,"carton_kg":null,"specs":[]}'), '[]', '[]') $$,
  'isteğe bağlı alanlar boş taslak kaydedilir');
reset role;

-- başka tedarikçi
select tests.login('10101010-0000-4000-8000-000000000002');
select throws_ok($$ select public.save_product(tests.id('p'), tests.prod(), '[{"min_qty":100,"unit_price_usd":1}]', '[]') $$,
  'P0002', 'product_not_found', 'başka tedarikçinin ürünü güncellenemez');
reset role;
select is((select count(*)::int from public.price_tiers where product_id = tests.id('p')), 2, 'başka tedarikçinin denemesi kademelere dokunmadı');

-- ── resolve_duty: tek kaynak (private.duty_resolve) ──
select is(public.resolve_duty('7013.37') ->> 'duty_pct', (select duty_pct::text from private.duty_resolve('701337', null)),
  'resolve_duty = duty_resolve (GTİP)');
select is(public.resolve_duty(null, tests.id('cat')) ->> 'chapter', '70', 'GTİP yoksa kategori faslı');
select is(public.resolve_duty(null) ->> 'basis', 'default', 'hiçbiri yoksa varsayılan');
select throws_ok($$ select public.resolve_duty('12ab') $$, '22023', 'invalid_input', 'resolve_duty geçersiz GTİP');
select is((public.estimate_landed_cost(tests.id('p'), null, 'VELAG') ->> 'duty_pct')::numeric,
          (public.resolve_duty((select hs_code from public.products where id = tests.id('p'))) ->> 'duty_pct')::numeric,
          'estimate_landed_cost ile aynı vergi oranı');

-- ── yetim catalog nesneleri ──
insert into storage.objects (bucket_id, name, owner_id, created_at) values
  ('catalog', tests.img('orphan'),        '10101010-0000-4000-8000-000000000001', now() - interval '2 days'),
  ('catalog', tests.id('co_s1')::text || '/orphan-thumb.jpg', '10101010-0000-4000-8000-000000000001', now() - interval '2 days'),
  ('catalog', tests.id('co_s1')::text || '/c-thumb.jpg',      '10101010-0000-4000-8000-000000000001', now() - interval '2 days'),
  ('catalog', tests.img('genc'),          '10101010-0000-4000-8000-000000000001', now() - interval '1 hour'),
  ('catalog', tests.img('tohum'),         null,                                   now() - interval '2 days'),
  ('catalog', 'categories/t10-cat.jpg',   '10101010-0000-4000-8000-000000000001', now() - interval '2 days'),
  ('catalog', tests.id('co_b')::text || '/alici.jpg', '10101010-0000-4000-8000-000000000003', now() - interval '2 days');
update storage.objects set created_at = now() - interval '2 days' where bucket_id = 'catalog' and name = tests.img('c');
select is((select array_agg(name order by name collate "C") from private.catalog_orphans() o
            where name like '%' || tests.id('co_s1')::text || '%' or name like 'categories/t10%' or name like tests.id('co_b')::text || '%'),
          array[tests.id('co_s1')::text || '/orphan-thumb.jpg', tests.img('orphan')],
          'aday küme: bağsız + 24 saatten eski + kullanıcı yüklemesi + tedarikçi öneki (bağlı c/c-thumb, yeni b ve genc, tohum, kategori, alıcı öneki hariç)');

-- b: 2. kayıtta üründen çıkarıldı ama depodan silinmedi; created_at yeni → 24 saat dolmadan aday değil
update storage.objects set created_at = now() - interval '2 days' where bucket_id = 'catalog' and name = tests.img('b');
select ok(public.run_maintenance() ? 'catalog_orphans_purged', 'run_maintenance yetimleri temizler ve sayar');
select is((select count(*)::int from storage.objects where bucket_id = 'catalog'
            and name in (tests.img('orphan'), tests.id('co_s1')::text || '/orphan-thumb.jpg', tests.img('b'))), 0, 'yetimler silindi');
select is((select count(*)::int from storage.objects where bucket_id = 'catalog'
            and name in (tests.img('a'), tests.img('c'), tests.id('co_s1')::text || '/c-thumb.jpg', tests.img('genc'), tests.img('tohum'),
                         'categories/t10-cat.jpg', tests.id('co_b')::text || '/alici.jpg')), 7, 'bağlı, genç, tohum, kategori ve alıcı nesnelerine dokunulmadı');
select throws_ok($$ delete from storage.objects where name = tests.img('a') $$, '42501', null, 'doğrudan silme koruması bakım dışında açık kalmadı');

-- ── payments realtime ──
select ok(exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'payments'),
  'payments realtime yayınında');

select * from finish();
rollback;
