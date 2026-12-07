-- Hız sınırı, my_context, bakım işinin idempotentliği ve zamanlayıcı.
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

select plan(21);

-- ── my_context ──
select tests.as_anon();
select is(public.my_context(), '{"email":null,"profile":null,"company":null,"unread_messages":0,"unread_notifications":0}'::jsonb,
  'my_context: oturum yok');
reset role;
select tests.mkuser('11111111-0000-4000-8000-000000000001', 'buyer@limit.test');
select tests.mkuser('22222222-0000-4000-8000-000000000002', 'sup@limit.test');
select tests.login('11111111-0000-4000-8000-000000000001');
select is(public.my_context() -> 'profile', 'null'::jsonb, 'my_context: profil yoksa profile null');
select is(public.my_context() ->> 'email', 'buyer@limit.test', 'my_context: e-posta');
select tests.keep('co_b', public.complete_onboarding('buyer', 'Bea', 'Limit Alıcı', 'Miranda', null, null, 'es'));
select is(public.my_context() -> 'profile' ->> 'role', 'buyer', 'my_context: profil rolü');
select is((public.my_context() -> 'company' ->> 'id')::uuid, tests.id('co_b'), 'my_context: şirket');
reset role;
select tests.login('22222222-0000-4000-8000-000000000002');
select tests.keep('co_s', public.complete_onboarding('supplier', 'Sami', 'Limit Tedarik', null, null, null, 'tr'));
reset role;

-- ── send_message 30/dk ──
select tests.login('11111111-0000-4000-8000-000000000001');
select tests.keep('conv', public.start_conversation(tests.id('co_s')));
select lives_ok($$ do $d$ begin
  for i in 1..30 loop
    perform public.send_message(tests.id('conv'), 'mensaje ' || i, 'es',
      ('00000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid);
  end loop; end $d$ $$, 'dakikada 30 mesaj serbest');
select throws_ok($$ select public.send_message(tests.id('conv'), 'uno más', 'es', gen_random_uuid()) $$,
  'P0001', 'rate_limited', '31. mesaj rate_limited');
select is((public.send_message(tests.id('conv'), 'mensaje 5', 'es', '00000000-0000-4000-8000-000000000005')).body, 'mensaje 5',
  'sınırdayken tekrar gönderim (aynı client_id) yine mevcut satırı döndürür');
reset role;

-- my_context okunmamış sayaçları (tedarikçi: 30 okunmamış mesaj)
select tests.login('22222222-0000-4000-8000-000000000002');
select is((public.my_context() ->> 'unread_messages')::int, 30, 'my_context: okunmamış mesaj');
select public.mark_conversation_read(tests.id('conv'));
select is((public.my_context() ->> 'unread_messages')::int, 0, 'my_context: okununca 0');
reset role;

-- ── send_quote 30/saat ──
select tests.login('22222222-0000-4000-8000-000000000002');
select lives_ok($$ do $d$ begin
  for i in 1..30 loop
    perform public.send_quote(tests.id('conv'), '{}', '[{"description":"x","qty":1,"unit_price_usd":1}]');
  end loop; end $d$ $$, 'saatte 30 teklif serbest');
select throws_ok($$ select public.send_quote(tests.id('conv'), '{}', '[{"description":"x","qty":1,"unit_price_usd":1}]') $$,
  'P0001', 'rate_limited', '31. teklif rate_limited');
reset role;
select tests.login('11111111-0000-4000-8000-000000000001');
select is((public.my_context() ->> 'unread_notifications')::int, 30, 'my_context: okunmamış bildirim (30 teklif)');
reset role;

-- ── konuşma açma 20/saat (yalnız yeni konuşma sayılır) ──
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', ('33333333-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid,
       'authenticated', 'authenticated', 'sup' || i || '@limit.test', '', now(), now()
  from generate_series(1, 21) i;
insert into public.profiles (id, role) select id, 'supplier' from auth.users where email like 'sup%@limit.test' and email <> 'sup@limit.test';
insert into public.companies (owner_id, kind, name, slug, country)
select id, 'supplier', 'Tedarik ' || email, 'limit-' || replace(split_part(email, '@', 1), '.', ''), 'TR'
  from auth.users where email like 'sup%@limit.test' and email <> 'sup@limit.test';
select tests.login('11111111-0000-4000-8000-000000000001');
select lives_ok($$ do $d$ declare r record; begin
  for r in select c.id from public.companies c where c.slug like 'limit-sup%' order by c.slug limit 19 loop
    perform public.start_conversation(r.id);
  end loop; end $d$ $$, 'saatte 20 yeni konuşma serbest (önceki 1 + 19)');
reset role;
select tests.login('11111111-0000-4000-8000-000000000001');
select throws_ok($$ select public.start_conversation((select id from public.companies where slug like 'limit-sup%' order by slug offset 19 limit 1)) $$,
  'P0001', 'rate_limited', '21. yeni konuşma rate_limited');
select is(public.start_conversation(tests.id('co_s')), tests.id('conv'), 'mevcut konuşmayı döndürmek sınıra takılmaz');

-- ── rfq 10/gün (tetikleyici) ──
select lives_ok($$ do $d$ begin
  for i in 1..9 loop
    insert into public.rfqs (buyer_company_id, title, qty, dest_port) values (tests.id('co_b'), 'Talep ' || i, 10, 'VELAG');
  end loop; end $d$ $$, 'günde 10 talep serbest (9 + 1 aşağıda)');
with r as (insert into public.rfqs (buyer_company_id, title, qty, dest_port) values (tests.id('co_b'), 'Talep 10', 10, 'VELAG') returning id)
select tests.keep('rfq10', id) from r;
select throws_ok($$ insert into public.rfqs (buyer_company_id, title, qty, dest_port) values (tests.id('co_b'), 'Talep 11', 10, 'VELAG') $$,
  'P0001', 'rate_limited', '11. talep rate_limited');
reset role;

-- ── bakım idempotent ──
-- Hazırlık (postgres): süresi geçmiş teklif + talep.
update public.quotes set valid_until = private.business_today() - 1
 where id = (select id from public.quotes where conversation_id = tests.id('conv') order by created_at limit 1);
update public.rfqs set expires_at = now() - interval '1 minute' where id = tests.id('rfq10');

create table tests.m (n int primary key, j jsonb);
insert into tests.m values (1, public.run_maintenance());
insert into tests.m values (2, public.run_maintenance());
select ok((select (j->>'quotes_expired')::int >= 1 and (j->>'rfqs_expired')::int >= 1 from tests.m where n = 1),
  'bakım 1: süresi geçenler işlendi');
select is((select j - 'rate_events_purged' from tests.m where n = 2),
  '{"quotes_expired":0,"rfqs_expired":0}'::jsonb, 'bakım 2: yeni bir şey üretmez (idempotent)');
select is((select schedule from cron.job where jobname = 'trato-maintenance'), '*/10 * * * *', 'pg_cron: bakım 10 dakikada bir');

select * from finish();
rollback;
