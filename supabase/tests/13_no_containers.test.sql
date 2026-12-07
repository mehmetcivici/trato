-- Ortak konteyner kaldırıldı (20261207000001): nesneler gerçekten yok, indirilmiş maliyet tahmini
-- duruyor, advance_order iptal yolu konteynersiz çalışıyor.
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
create function tests.keep(p_name text, p_id uuid) returns uuid language sql as $$
  insert into tests.ids values (p_name, p_id) on conflict (name) do update set id = excluded.id returning id;
$$;
create function tests.id(p_name text) returns uuid language sql stable as $$
  select id from tests.ids where name = p_name;
$$;
grant execute on all functions in schema tests to anon, authenticated;

select plan(27);

-- ── nesneler yok ──
select hasnt_table('public', 'shared_containers', 'shared_containers tablosu yok');
select hasnt_table('public', 'container_slots', 'container_slots tablosu yok');
select hasnt_view('public', 'container_board', 'container_board görünümü yok');
select hasnt_function('public', 'reserve_container_slot', 'reserve_container_slot RPC''si yok');
select hasnt_function('public', 'cancel_container_slot', 'cancel_container_slot RPC''si yok');
select hasnt_function('private', 'container_reserved', 'private.container_reserved tetikleyici fonksiyonu yok');
select hasnt_column('public', 'orders', 'container_id', 'orders.container_id sütunu yok');
select hasnt_type('public', 'container_status', 'container_status tipi yok');
select hasnt_type('public', 'slot_status', 'slot_status tipi yok');
select hasnt_index('public', 'orders', 'orders_container', 'orders_container dizini yok');
select hasnt_index('public', 'notifications', 'notifications_container_closing', 'container_closing kısmi dizini yok');
select ok(not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename = 'shared_containers'),
          'Realtime yayınında shared_containers yok');
select ok(not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                       where n.nspname in ('public', 'private')
                         and p.prosrc ~ '(shared_containers|container_slots|container_board|container_closing|container_id)'),
          'hiçbir fonksiyon gövdesi konteyner nesnesine/bildirimine değinmiyor');
select ok(not exists (select 1 from pg_views where schemaname = 'public' and definition ~ '(shared_containers|container_slots)'),
          'hiçbir görünüm konteyner tablolarına değinmiyor');

-- ── container_closing bildirimi ──
select is((select count(*) from public.notifications where kind = 'container_closing'), 0::bigint, 'container_closing bildirimi kalmadı');
create table tests.m (j jsonb);
insert into tests.m values (public.run_maintenance());
select ok((select not (j ?| array['containers_closed', 'container_notices']) and j ?& array['quotes_expired', 'rfqs_expired', 'rate_events_purged']
             from tests.m), 'run_maintenance: konteyner alanları yok, diğerleri duruyor');
select is((select count(*) from public.notifications where kind = 'container_closing'), 0::bigint, 'bakım container_closing üretmez');

-- ── indirilmiş maliyet tahmini kalıyor ──
select has_column('public', 'freight_rates', 'container_type', 'freight_rates.container_type duruyor');
select has_function('public', 'estimate_landed_cost', array['uuid', 'numeric', 'text'], 'estimate_landed_cost duruyor');

-- ── advance_order iptal yolu ──
select tests.mkuser('13131313-0000-4000-8000-000000000001', 'sup@nc13.test');
select tests.mkuser('13131313-0000-4000-8000-000000000002', 'buy@nc13.test');
select tests.login('13131313-0000-4000-8000-000000000001');
select tests.keep('co_s', public.complete_onboarding('supplier', 'Sena', 'NC13 Tedarik', 'İzmir', 'İzmir', null, 'tr'));
reset role;
select tests.login('13131313-0000-4000-8000-000000000002');
select tests.keep('co_b', public.complete_onboarding('buyer', 'Bea', 'NC13 Compras', null, null, null, 'es'));
select tests.keep('conv', public.start_conversation(tests.id('co_s')));
reset role;
select tests.login('13131313-0000-4000-8000-000000000001');
select tests.keep('q1', public.send_quote(tests.id('conv'), '{}', '[{"description":"Lote 1","qty":10,"unit_price_usd":12}]'));
select tests.keep('q2', public.send_quote(tests.id('conv'), '{}', '[{"description":"Lote 2","qty":5,"unit_price_usd":20}]'));
reset role;
select tests.login('13131313-0000-4000-8000-000000000002');
select tests.keep('o1', public.respond_quote(tests.id('q1'), true));
select tests.keep('o2', public.respond_quote(tests.id('q2'), true));
reset role;
select tests.login('13131313-0000-4000-8000-000000000001');
select public.advance_order(tests.id('o1'), 'proforma_sent');
reset role;

select tests.login('13131313-0000-4000-8000-000000000002');
select lives_ok($$ select public.advance_order(tests.id('o1'), 'cancelled', 'Cambio de planes') $$, 'alıcı proforma_sent siparişi iptal eder');
select throws_ok($$ select public.advance_order(tests.id('o1'), 'cancelled') $$, 'P0001', 'invalid_transition', 'iptal edilmiş sipariş ikinci kez iptal edilemez');
reset role;
select tests.login('13131313-0000-4000-8000-000000000001');
select lives_ok($$ select public.advance_order(tests.id('o2'), 'cancelled') $$, 'tedarikçi confirmed siparişi iptal eder');
reset role;
select is((select status::text from public.orders where id = tests.id('o1')), 'cancelled', 'o1 durumu cancelled');
select is((select status::text from public.orders where id = tests.id('o2')), 'cancelled', 'o2 durumu cancelled');
select is((select note from public.order_events where order_id = tests.id('o1') and status = 'cancelled'), 'Cambio de planes', 'iptal olayı notla yazılır');
select is((select count(*) from public.messages where conversation_id = tests.id('conv') and kind = 'system'
             and system_event = 'order_status:cancelled'), 2::bigint, 'her iptal sohbete sistem mesajı düşer');

-- ── bildirim zenginleştirme: container_id artık yorumlanmaz ──
insert into public.notifications (user_id, kind, payload)
values ('13131313-0000-4000-8000-000000000002', 'x_test', jsonb_build_object('container_id', gen_random_uuid()));
select ok((select not (payload ?| array['container_code', 'code', 'cutoff_date', 'days_to_cutoff', 'my_reserved_cbm'])
             from public.notifications where user_id = '13131313-0000-4000-8000-000000000002' and kind = 'x_test'),
          'notifications_enrich konteyner alanı eklemez');

select * from finish();
rollback;
