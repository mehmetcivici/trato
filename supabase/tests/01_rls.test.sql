-- RLS yalıtımı. Tüm dosya tek işlemde çalışır ve sonunda geri alınır.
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

select plan(38);

-- ── fikstürler ──
-- A, B: alıcı · S: tedarikçi (A ve B ile konuşur) · T: tedarikçi (kimseyle konuşmaz)
select tests.mkuser('aaaaaaaa-0000-4000-8000-000000000001', 'a@rls.test');
select tests.mkuser('bbbbbbbb-0000-4000-8000-000000000002', 'b@rls.test');
select tests.mkuser('cccccccc-0000-4000-8000-000000000003', 's@rls.test');
select tests.mkuser('dddddddd-0000-4000-8000-000000000004', 't@rls.test');
with c as (insert into public.categories (slug, name, hs_chapter) values ('rls-cat', '{"es":"RLS"}', '39') returning id)
select tests.keep('cat', id) from c;

select tests.login('aaaaaaaa-0000-4000-8000-000000000001');
select tests.keep('co_a', public.complete_onboarding('buyer', 'Ana', 'Comercial A', 'Miranda', 'Caracas', null, 'es'));
reset role;
select tests.login('bbbbbbbb-0000-4000-8000-000000000002');
select tests.keep('co_b', public.complete_onboarding('buyer', 'Beto', 'Comercial B', 'Zulia', 'Maracaibo', null, 'es'));
reset role;
select tests.login('cccccccc-0000-4000-8000-000000000003');
select tests.keep('co_s', public.complete_onboarding('supplier', 'Selim', 'Tedarik S', 'Mersin', 'Mersin', null, 'tr'));
with p as (insert into public.products (company_id, category_id, slug, title, moq, fob_port, lead_time_days, status, units_per_carton, carton_cbm)
           values (public.current_company_id(), tests.id('cat'), 'rls-active', '{"es":"Activo"}', 10, 'TRMER', 10, 'active', 10, 0.1)
           returning id)
select tests.keep('p_active', id) from p;
with p as (insert into public.products (company_id, category_id, slug, title, moq, fob_port, lead_time_days, status)
           values (public.current_company_id(), tests.id('cat'), 'rls-draft', '{"es":"Borrador"}', 10, 'TRMER', 10, 'draft')
           returning id)
select tests.keep('p_draft', id) from p;
insert into public.price_tiers (product_id, min_qty, unit_price_usd) values (tests.id('p_active'), 10, 2);
reset role;
select tests.login('dddddddd-0000-4000-8000-000000000004');
select tests.keep('co_t', public.complete_onboarding('supplier', 'Tuna', 'Tedarik T', 'İzmir', 'İzmir', null, 'tr'));
reset role;

-- A ve B, S ile konuşur; S teklif verir; ikisi de kabul eder; ödeme bildirir.
select tests.login('aaaaaaaa-0000-4000-8000-000000000001');
select tests.keep('conv_a', public.start_conversation(tests.id('co_s')));
select public.send_message(tests.id('conv_a'), 'hola', 'es', 'e0000000-0000-4000-8000-00000000000a');
reset role;
select tests.login('bbbbbbbb-0000-4000-8000-000000000002');
select tests.keep('conv_b', public.start_conversation(tests.id('co_s')));
select public.send_message(tests.id('conv_b'), 'hola B', 'es', 'e0000000-0000-4000-8000-00000000000b');
reset role;
select tests.login('cccccccc-0000-4000-8000-000000000003');
select tests.keep('q_a', public.send_quote(tests.id('conv_a'), '{}',
  jsonb_build_array(jsonb_build_object('product_id', tests.id('p_active'), 'qty', 20, 'unit_price_usd', 2))));
select tests.keep('q_b', public.send_quote(tests.id('conv_b'), '{}',
  jsonb_build_array(jsonb_build_object('product_id', tests.id('p_active'), 'qty', 20, 'unit_price_usd', 2))));
reset role;
select tests.login('aaaaaaaa-0000-4000-8000-000000000001');
select tests.keep('o_a', public.respond_quote(tests.id('q_a'), true));
with r as (insert into public.rfqs (buyer_company_id, title, qty, dest_port) values (tests.id('co_a'), 'Talep kapalı', 100, 'VELAG') returning id)
select tests.keep('rfq_closed', id) from r;
update public.rfqs set status = 'closed' where id = tests.id('rfq_closed');
with r as (insert into public.rfqs (buyer_company_id, title, qty, dest_port) values (tests.id('co_a'), 'Talep açık', 100, 'VELAG') returning id)
select tests.keep('rfq_open', id) from r;
reset role;
select tests.login('bbbbbbbb-0000-4000-8000-000000000002');
select tests.keep('o_b', public.respond_quote(tests.id('q_b'), true));
reset role;
select tests.login('cccccccc-0000-4000-8000-000000000003');
select public.advance_order(tests.id('o_a'), 'proforma_sent');
select public.advance_order(tests.id('o_b'), 'proforma_sent');
reset role;
select tests.login('bbbbbbbb-0000-4000-8000-000000000002');
select tests.keep('pay_b', public.report_payment(tests.id('o_b'), 'zelle', 40, 'ref-b', null));
reset role;

-- ── Alıcı A, alıcı B'nin verisini göremez ──
select tests.login('aaaaaaaa-0000-4000-8000-000000000001');
select is((select count(*) from public.conversations where id = tests.id('conv_b')), 0::bigint, 'A: B''nin konuşması görünmez');
select is((select count(*) from public.messages where conversation_id = tests.id('conv_b')), 0::bigint, 'A: B''nin mesajları görünmez');
select is((select count(*) from public.quotes where id = tests.id('q_b')), 0::bigint, 'A: B''nin teklifi görünmez');
select is((select count(*) from public.orders where id = tests.id('o_b')), 0::bigint, 'A: B''nin siparişi görünmez');
select is((select count(*) from public.order_events where order_id = tests.id('o_b')), 0::bigint, 'A: B''nin sipariş olayları görünmez');
select is((select count(*) from public.payments where id = tests.id('pay_b')), 0::bigint, 'A: B''nin ödemesi görünmez');
select is((select count(*) from public.companies where id = tests.id('co_b')), 0::bigint, 'A: B şirketi görünmez');
select is((select count(*) from public.company_private where company_id = tests.id('co_b')), 0::bigint, 'A: B''nin özel bilgisi görünmez');
select is((select count(*) from public.notifications where user_id <> 'aaaaaaaa-0000-4000-8000-000000000001'), 0::bigint, 'A: başkasının bildirimi görünmez');
select is((select count(*) from public.conversations where id = tests.id('conv_a')), 1::bigint, 'A: kendi konuşması görünür');
select is((select count(*) from public.orders where id = tests.id('o_a')), 1::bigint, 'A: kendi siparişi görünür');
select is((select count(*) from public.company_private where company_id = tests.id('co_a')), 1::bigint, 'A: kendi özel bilgisi görünür');
select throws_ok(
  $$ insert into public.messages (conversation_id, body) values (tests.id('conv_a'), 'doğrudan') $$,
  '42501', null, 'mesaj tablosuna doğrudan insert reddedilir');
select throws_ok(
  $$ update public.messages set body = 'x' where conversation_id = tests.id('conv_a') $$,
  '42501', null, 'mesaj tablosunda doğrudan update reddedilir');
select throws_ok(
  $$ insert into public.orders (number, quote_id, conversation_id, buyer_company_id, supplier_company_id, total_usd)
     values ('X', tests.id('q_a'), tests.id('conv_a'), tests.id('co_a'), tests.id('co_s'), 1) $$,
  '42501', null, 'sipariş tablosuna doğrudan insert reddedilir');
select throws_ok(
  $$ update public.orders set status = 'delivered' where id = tests.id('o_a') $$,
  '42501', null, 'sipariş durumu doğrudan değiştirilemez');
select throws_ok(
  $$ select public.send_message(tests.id('conv_b'), 'sızma', 'es', gen_random_uuid()) $$,
  '42501', 'not_participant', 'A, B''nin konuşmasına mesaj atamaz');
select throws_ok(
  $$ update public.companies set verification = 'verified' where id = tests.id('co_a') $$,
  '42501', null, 'şirket doğrulama sütunu istemciden yazılamaz');
reset role;

-- ── anon ──
select tests.as_anon();
select is((select count(*) from public.companies where kind = 'buyer'), 0::bigint, 'anon: alıcı şirketi görünmez');
select is((select count(*) from public.companies where id = tests.id('co_s')), 1::bigint, 'anon: tedarikçi şirketi görünür');
select throws_ok($$ select * from public.company_private $$, '42501', null, 'anon: company_private okunamaz');
select throws_ok($$ select * from public.conversations $$, '42501', null, 'anon: konuşmalar okunamaz');
select throws_ok($$ select * from public.rfqs $$, '42501', null, 'anon: rfqs tablosu okunamaz (pano görünümü var)');
select is((select count(*) from public.products where id = tests.id('p_draft')), 0::bigint, 'anon: taslak ürün görünmez');
select is((select count(*) from public.products where id = tests.id('p_active')), 1::bigint, 'anon: aktif ürün görünür');
select is((select count(*) from public.rfq_board where id = tests.id('rfq_open')), 1::bigint, 'anon: açık talep panoda');
select is((select count(*) from public.rfq_board where id = tests.id('rfq_closed')), 0::bigint, 'anon: kapalı talep panoda değil');
reset role;

-- ── tedarikçiler ──
select tests.login('cccccccc-0000-4000-8000-000000000003');
select is((select count(*) from public.companies where id = tests.id('co_a')), 1::bigint, 'S: konuştuğu alıcı şirketi görür');
select is((select count(*) from public.company_private where company_id = tests.id('co_a')), 0::bigint, 'S: alıcının özel bilgisini görmez');
select is((select count(*) from public.profiles where id = 'aaaaaaaa-0000-4000-8000-000000000001'), 1::bigint, 'S: karşı taraf profilini görür');
reset role;
select tests.login('dddddddd-0000-4000-8000-000000000004');
select is((select count(*) from public.companies where id = tests.id('co_a')), 0::bigint, 'T: ilişkisiz alıcı şirketini görmez');
select is((select count(*) from public.profiles where id = 'aaaaaaaa-0000-4000-8000-000000000001'), 0::bigint, 'T: ilişkisiz profili görmez');
select throws_ok($$ select public.start_conversation(tests.id('co_s')) $$, '42501', 'not_buyer',
  'tedarikçi start_conversation kullanamaz');
select throws_ok(
  $$ insert into public.conversations (buyer_company_id, supplier_company_id) values (tests.id('co_a'), tests.id('co_t')) $$,
  '42501', null, 'tedarikçi konuşmayı doğrudan açamaz');
select throws_ok($$ select public.start_conversation_from_rfq(tests.id('rfq_closed')) $$, 'P0001', 'rfq_closed',
  'kapalı talep üzerinden konuşma açılamaz');
select isnt(public.start_conversation_from_rfq(tests.id('rfq_open')), null, 'açık talep üzerinden konuşma açılır');
select is((select count(*) from public.companies where id = tests.id('co_a')), 1::bigint, 'T: talep yanıtından sonra alıcıyı görür');
reset role;

-- ── admin ──
select tests.login('a0000000-0000-4000-8000-000000000001');
select is((select count(*) from public.company_private where company_id = tests.id('co_a')), 1::bigint, 'admin: company_private görür');
reset role;

select * from finish();
rollback;
