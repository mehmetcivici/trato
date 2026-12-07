-- Dalga 4: doğrulama isteği, admin kuyruğu/özeti, bildirim yüklerinin tamlığı.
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

select plan(25);

select tests.mkuser('88888888-0000-4000-8000-000000000001', 'sup@w4.test');
select tests.mkuser('88888888-0000-4000-8000-000000000002', 'buy@w4.test');
select tests.mkuser('88888888-0000-4000-8000-000000000003', 'new@w4.test');
create table tests.n (kind text primary key, p jsonb);
grant all on tests.n to anon, authenticated;

-- ── request_verification ──
select tests.login('88888888-0000-4000-8000-000000000003');
select throws_ok($$ select public.request_verification() $$, '42501', 'not_onboarded', 'şirketi olmayan istek yapamaz');
reset role;
select tests.login('88888888-0000-4000-8000-000000000001');
select tests.keep('co_s', public.complete_onboarding('supplier', 'Veli', 'W4 Tedarik', 'Bursa', 'Bursa', null, 'tr'));
select throws_ok($$ select public.request_verification('Lütfen') $$, 'P0001', 'missing_company_details', 'unvan/vergi no yoksa reddedilir');
update public.company_private set legal_name = 'W4 Tedarik Ltd. Şti.' where company_id = tests.id('co_s');
select throws_ok($$ select public.request_verification('Lütfen') $$, 'P0001', 'missing_company_details', 'vergi no da gerekir');
update public.company_private set tax_id = '1234567890', address = 'Nilüfer, Bursa' where company_id = tests.id('co_s');
select lives_ok($$ select public.request_verification('Belgeler ekte') $$, 'eksiksiz şirket istek yapar');
select is((select verification::text from public.companies where id = tests.id('co_s')), 'pending', 'durum pending');
select isnt((select verification_requested_at from public.companies where id = tests.id('co_s')), null, 'istek tarihi yazılır');
select is((select verification_request_note || '|' || coalesce(verification_note, '∅') from public.company_private where company_id = tests.id('co_s')),
  'Belgeler ekte|∅', 'istek notu ayrı sütunda; admin notu boş kalır');
select throws_ok($$ select public.request_verification() $$, 'P0001', 'already_requested', 'pending iken tekrar istenemez');
select throws_ok($$ update public.companies set verification_requested_at = now() where id = tests.id('co_s') $$, '42501', null,
  'istek tarihi istemciden yazılamaz');

-- ── admin kuyruğu ──
select is((select count(*) from public.admin_verification_queue), 0::bigint, 'admin olmayan kuyrukta satır görmez');
reset role;
select tests.as_anon();
select throws_ok($$ select * from public.admin_verification_queue $$, '42501', null, 'anon kuyruğu okuyamaz');
select throws_ok($$ select public.admin_overview() $$, '42501', null, 'anon admin_overview çağıramaz');
reset role;
select tests.login('88888888-0000-4000-8000-000000000001');
select throws_ok($$ select public.admin_overview() $$, '42501', 'not_admin', 'admin olmayan özet alamaz');
select throws_ok($$ select public.admin_set_verification(tests.id('co_s'), 'verified') $$, '42501', 'not_admin', 'admin olmayan doğrulayamaz');
reset role;
select tests.login('a0000000-0000-4000-8000-000000000001');
select is((select owner_email || '|' || legal_name || '|' || tax_id || '|' || verification_request_note || '|' || product_count
             from public.admin_verification_queue where id = tests.id('co_s')),
  'sup@w4.test|W4 Tedarik Ltd. Şti.|1234567890|Belgeler ekte|0', 'admin kuyruğu: e-posta, özel alanlar, istek notu, ürün sayısı');
select ok((select (public.admin_overview() -> 'companies' -> 'by_verification' ->> 'pending')::int >= 1), 'admin_overview: bekleyen doğrulama sayısı');
select ok((select public.admin_overview() ?& array['companies', 'active_products', 'open_rfqs', 'orders', 'generated_at']
                  and not public.admin_overview() ? 'open_containers'), 'admin_overview: alanlar (konteyner sayısı yok)');
select public.admin_set_verification(tests.id('co_s'), 'rejected', 'Vergi levhası okunmuyor');
reset role;
select is((select payload->>'status' || '|' || (payload->>'note') from public.notifications
            where user_id = '88888888-0000-4000-8000-000000000001' and kind = 'verification_result'),
  'rejected|Vergi levhası okunmuyor', 'sonuç sahibine bildirilir (status, note)');
select tests.login('88888888-0000-4000-8000-000000000001');
select lives_ok($$ select public.request_verification('Yeni belge') $$, 'rejected sonrası yeniden istenebilir');
reset role;

-- ── bildirim yükleri ──
select tests.login('88888888-0000-4000-8000-000000000002');
select tests.keep('co_b', public.complete_onboarding('buyer', 'Bea', 'W4 Compras', null, null, null, 'es'));
select tests.keep('conv', public.start_conversation(tests.id('co_s')));
reset role;
select tests.login('88888888-0000-4000-8000-000000000001');
select tests.keep('q', public.send_quote(tests.id('conv'), '{}', '[{"description":"Lote","qty":10,"unit_price_usd":12}]'));
reset role;
select tests.login('88888888-0000-4000-8000-000000000002');
select tests.keep('o', public.respond_quote(tests.id('q'), true));
reset role;
select tests.login('88888888-0000-4000-8000-000000000001');
select public.advance_order(tests.id('o'), 'proforma_sent');
reset role;
select tests.login('88888888-0000-4000-8000-000000000002');
select tests.keep('pay', public.report_payment(tests.id('o'), 'usdt', 120, 'tx1', null));
reset role;
select tests.login('88888888-0000-4000-8000-000000000001');
select public.confirm_payment(tests.id('pay'));
reset role;
insert into tests.n select kind, payload from public.notifications
 where user_id in ('88888888-0000-4000-8000-000000000001', '88888888-0000-4000-8000-000000000002')
   and kind in ('quote_received', 'quote_accepted', 'payment_reported', 'payment_confirmed')
on conflict do nothing;
insert into tests.n select 'order_status_buyer', payload from public.notifications
 where user_id = '88888888-0000-4000-8000-000000000002' and kind = 'order_status' and payload->>'status' = 'proforma_sent';

select ok((select p ?& array['quote_id', 'conversation_id', 'total_usd', 'counterparty_company_id'] and p->>'counterparty_name' = 'W4 Tedarik'
             from tests.n where kind = 'quote_received'), 'quote_received: teklif, konuşma, tutar, karşı şirket (tedarikçi)');
select ok((select p->>'order_id' = tests.id('o')::text and p->>'order_number' ~ '^TRT-' and p->>'counterparty_name' = 'W4 Compras'
                  and p ? 'conversation_id' from tests.n where kind = 'quote_accepted'), 'quote_accepted: sipariş no, karşı şirket (alıcı)');
select ok((select p->>'status' = 'proforma_sent' and p ?& array['order_number', 'conversation_id', 'quote_id', 'total_usd']
                  and p->>'counterparty_name' = 'W4 Tedarik' from tests.n where kind = 'order_status_buyer'),
  'order_status: durum, sipariş no, konuşma; alıcıya karşı şirket tedarikçi');
select ok((select (p->>'amount_usd')::numeric = 120 and p->>'method' = 'usdt' and p ?& array['payment_id', 'order_number', 'conversation_id']
                  and p->>'counterparty_name' = 'W4 Compras' from tests.n where kind = 'payment_reported'), 'payment_reported: tutar, yöntem, sipariş, karşı şirket');
select ok((select p ?& array['payment_id', 'order_number', 'conversation_id', 'amount_usd'] and p->>'counterparty_name' = 'W4 Tedarik'
             from tests.n where kind = 'payment_confirmed'), 'payment_confirmed: tam yük');

select ok((select payload ? 'company_id' and payload->>'company_name' = 'W4 Tedarik' from public.notifications
            where user_id = '88888888-0000-4000-8000-000000000001' and kind = 'verification_result'), 'verification_result: şirket kimliği ve adı');

select * from finish();
rollback;
