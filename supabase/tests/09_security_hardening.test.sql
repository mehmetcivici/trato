-- Güvenlik sertleştirmesi: uzunluk kısıtları, doğrulama rozeti tetikleyicisi, company kovasında SVG yok.
begin;
create extension if not exists pgtap with schema extensions;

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

select plan(17);

select tests.mkuser('99999999-0000-4000-8000-000000000001', 'sup@w5.test');
select tests.mkuser('99999999-0000-4000-8000-000000000002', 'buy@w5.test');

select tests.login('99999999-0000-4000-8000-000000000001');
select tests.keep('co_s', public.complete_onboarding('supplier', 'Veli', 'W5 Tedarik', 'Bursa', 'Bursa', null, 'tr'));
reset role;

-- ── uzunluk kısıtları ──
select tests.login('99999999-0000-4000-8000-000000000002');
select tests.keep('co_b', public.complete_onboarding('buyer', 'Bea', 'W5 Compras', null, null, null, 'es'));
select lives_ok($$ insert into public.rfqs (buyer_company_id, title, details, qty, dest_port, lang)
  values (tests.id('co_b'), 'Sınırda talep', repeat('a', 4000), 10, 'VELAG', 'es') $$, 'rfq.details 4000 karakter kabul');
select throws_ok($$ insert into public.rfqs (buyer_company_id, title, details, qty, dest_port, lang)
  values (tests.id('co_b'), 'Uzun talep', repeat('a', 4001), 10, 'VELAG', 'es') $$, '23514', null, 'rfq.details 4001 karakter reddedilir');
select tests.keep('conv', public.start_conversation(tests.id('co_s')));
reset role;
select lives_ok($$ insert into public.messages (conversation_id, sender_id, body, lang)
  values (tests.id('conv'), '99999999-0000-4000-8000-000000000002', repeat('b', 4000), 'es') $$, 'mesaj 4000 kabul');
select throws_ok($$ insert into public.messages (conversation_id, sender_id, body, lang)
  values (tests.id('conv'), '99999999-0000-4000-8000-000000000002', repeat('b', 4001), 'es') $$, '23514', null, 'mesaj 4001 reddedilir');
select throws_ok($$ update public.companies set about = jsonb_build_object('es', repeat('x', 7000)) where id = tests.id('co_b') $$, '23514', null, 'about çok uzun reddedilir');
select lives_ok($$ update public.companies set about = jsonb_build_object('es', repeat('x', 2000), 'tr', repeat('x', 2000), 'en', repeat('x', 2000)) where id = tests.id('co_b') $$, 'about 3x2000 kabul');
select throws_ok($$ update public.company_private set tax_id = repeat('9', 41) where company_id = tests.id('co_b') $$, '23514', null, 'tax_id 41 karakter reddedilir');

-- ── O2: doğrulama rozeti ──
update public.company_private set legal_name = 'W5 Ltd.', tax_id = '111', address = 'Bursa' where company_id = tests.id('co_s');
update public.companies set verification = 'verified', verified_at = now() where id = tests.id('co_s');

-- kimlik dışı alan: rozet kalır
select tests.login('99999999-0000-4000-8000-000000000001');
update public.companies set city = 'Nilüfer' where id = tests.id('co_s');
update public.company_private set address = 'Nilüfer, Bursa' where company_id = tests.id('co_s');
select is((select verification::text from public.companies where id = tests.id('co_s')), 'verified', 'şehir/adres değişince rozet düşmez');
-- aynı değer yeniden yazılırsa düşmez
update public.companies set name = 'W5 Tedarik' where id = tests.id('co_s');
update public.company_private set tax_id = '111' where company_id = tests.id('co_s');
select is((select verification::text from public.companies where id = tests.id('co_s')), 'verified', 'aynı kimlik değeri yeniden yazılınca rozet düşmez');
-- sahip adı değiştirir
update public.companies set name = 'Başka Firma' where id = tests.id('co_s');
reset role;
select is((select verification::text || '|' || (verified_at is null)::text from public.companies where id = tests.id('co_s')), 'pending|true', 'sahip adı değiştirince pending, verified_at temiz');

-- vergi no
update public.companies set verification = 'verified', verified_at = now() where id = tests.id('co_s');
select tests.login('99999999-0000-4000-8000-000000000001');
update public.company_private set tax_id = '222' where company_id = tests.id('co_s');
reset role;
select is((select verification::text from public.companies where id = tests.id('co_s')), 'pending', 'sahip vergi no değiştirince pending');

update public.companies set verification = 'verified', verified_at = now() where id = tests.id('co_s');
select tests.login('99999999-0000-4000-8000-000000000001');
update public.company_private set legal_name = 'Yeni Unvan' where company_id = tests.id('co_s');
reset role;
select is((select verification::text from public.companies where id = tests.id('co_s')), 'pending', 'sahip unvanı değiştirince pending');

-- admin onayı: pending → verified kalır; admin kendi kimlik düzenlemesi rozeti düşürmez
select tests.login('a0000000-0000-4000-8000-000000000001');
select lives_ok($$ select public.admin_set_verification(tests.id('co_s'), 'verified', 'tamam') $$, 'admin onayı çalışır');
select is((select verification::text from public.companies where id = tests.id('co_s')), 'verified', 'admin onayından sonra verified');
update public.companies set name = 'Admin Düzeltti' where id = tests.id('co_s');
update public.company_private set tax_id = '333' where company_id = tests.id('co_s');
reset role;
select is((select verification::text from public.companies where id = tests.id('co_s')), 'verified', 'admin kimlik düzeltmesi rozeti düşürmez');

-- ── D5 ──
select is((select allowed_mime_types @> array['image/svg+xml'] from storage.buckets where id = 'company'), false, 'company kovası SVG kabul etmez');
select is((select allowed_mime_types @> array['image/jpeg','image/png','image/webp'] from storage.buckets where id = 'company'), true, 'company kovası jpeg/png/webp kabul eder');

select * from finish();
rollback;
