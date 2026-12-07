-- RPC kuralları: durum geçişleri, teklif → sipariş, mesaj tekrarı, konteyner kapasitesi.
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

select plan(52);

-- ── fikstürler ── A, B: alıcı · S: tedarikçi
select tests.mkuser('aaaaaaaa-0000-4000-8000-0000000000a1', 'a@rpc.test');
select tests.mkuser('bbbbbbbb-0000-4000-8000-0000000000b2', 'b@rpc.test');
select tests.mkuser('cccccccc-0000-4000-8000-0000000000c3', 's@rpc.test');
with c as (insert into public.categories (slug, name) values ('rpc-cat', '{"es":"RPC"}') returning id)
select tests.keep('cat', id) from c;

select tests.login('aaaaaaaa-0000-4000-8000-0000000000a1');
select tests.keep('co_a', public.complete_onboarding('buyer', 'Ana', 'Compras A', 'Miranda', 'Caracas', null, 'es'));
select is(public.complete_onboarding('buyer', 'Ana', 'Compras A', null, null, null, 'es'), tests.id('co_a'), 'complete_onboarding tekrarı aynı şirketi döndürür');
select throws_ok($$ select public.complete_onboarding('supplier', 'Ana', 'X Ltd', null, null, null, 'tr') $$,
  'P0001', 'already_onboarded', 'farklı rolle ikinci kayıt reddedilir');
reset role;
select tests.login('bbbbbbbb-0000-4000-8000-0000000000b2');
select tests.keep('co_b', public.complete_onboarding('buyer', 'Beto', 'Compras B', 'Lara', 'Barquisimeto', null, 'es'));
reset role;
select tests.login('cccccccc-0000-4000-8000-0000000000c3');
select throws_ok($$ select public.complete_onboarding('admin', 'X', 'Hack Ltd', null, null, null, 'tr') $$,
  '22023', 'invalid_role', 'admin rolü kayıtla alınamaz');
select tests.keep('co_s', public.complete_onboarding('supplier', 'Selim', 'Tedarik S', 'Mersin', 'Mersin', null, 'tr'));
with p as (insert into public.products (company_id, category_id, slug, title, moq, fob_port, lead_time_days, status, units_per_carton, carton_cbm)
           values (public.current_company_id(), tests.id('cat'), 'rpc-p1', '{"es":"Producto 1"}', 10, 'TRMER', 10, 'active', 10, 0.1)
           returning id)
select tests.keep('p1', id) from p;
reset role;

-- ── mesajlaşma ──
select tests.login('aaaaaaaa-0000-4000-8000-0000000000a1');
select tests.keep('conv', public.start_conversation(tests.id('co_s')));
select is(public.start_conversation(tests.id('co_s')), tests.id('conv'), 'start_conversation mevcut konuşmayı döndürür');
select tests.keep('m1', (public.send_message(tests.id('conv'), 'Buenos días', 'es', 'f0000000-0000-4000-8000-000000000001')).id);
select is((public.send_message(tests.id('conv'), 'Buenos días', 'es', 'f0000000-0000-4000-8000-000000000001')).id, tests.id('m1'),
  'send_message tekrarı aynı satırı döndürür');
select is((select count(*) from public.messages where client_id = 'f0000000-0000-4000-8000-000000000001'), 1::bigint,
  'send_message tekrarında tek satır');
select throws_ok($$ select public.send_message(tests.id('conv'), '   ', 'es', gen_random_uuid()) $$, '22023', 'empty_message', 'boş mesaj reddedilir');
select throws_ok($$ select public.send_message(tests.id('conv'), 'x', 'es', gen_random_uuid(), 'system') $$, '22023', 'invalid_kind', 'istemci sistem mesajı yazamaz');
select throws_ok($$ select public.send_message(tests.id('conv'), 'x', 'es', gen_random_uuid(), 'image', null, null, 'otro/foto.jpg') $$,
  '22023', 'invalid_attachment', 'ek yolu konuşma klasöründe olmalı');
select is((select supplier_unread from public.conversations where id = tests.id('conv')), 1, 'alıcı mesajı tedarikçinin okunmamış sayacını artırır');
select throws_ok($$ select public.send_quote(tests.id('conv'), '{}', '[{"description":"x","qty":1,"unit_price_usd":1}]') $$,
  '42501', 'not_supplier', 'alıcı teklif gönderemez');
reset role;

select tests.login('cccccccc-0000-4000-8000-0000000000c3');
select public.mark_conversation_read(tests.id('conv'));
select is((select supplier_unread from public.conversations where id = tests.id('conv')), 0, 'mark_conversation_read sayacı sıfırlar');
select throws_ok($$ select public.send_quote(tests.id('conv'), '{}', '[]') $$, '22023', 'empty_quote', 'kalemsiz teklif reddedilir');
select throws_ok($$ select public.send_quote(tests.id('conv'), '{"valid_until":"2000-01-01"}', '[{"description":"x","qty":1,"unit_price_usd":1}]') $$,
  '22023', 'invalid_valid_until', 'geçmiş geçerlilik tarihi reddedilir');
select tests.keep('q1', public.send_quote(tests.id('conv'),
  '{"incoterm":"FOB","lead_time_days":20,"payment_terms":"30/70"}',
  jsonb_build_array(
    jsonb_build_object('product_id', tests.id('p1'), 'qty', 100, 'unit_price_usd', 2.5),
    jsonb_build_object('description', 'Etiquetado', 'qty', 50, 'unit_price_usd', 1.2, 'cbm', 0.5))));
select is((select total_usd from public.quotes where id = tests.id('q1')), 310.00::numeric, 'teklif toplamı = Σ qty × fiyat');
select is((select total_cbm from public.quotes where id = tests.id('q1')), 1.5::numeric, 'teklif m³ = ürün kolisinden 1,0 + elle 0,5');
select is((select description from public.quote_items where quote_id = tests.id('q1') and sort = 1), 'Producto 1', 'açıklama boşsa ürün adı');
select is((select count(*) from public.messages where quote_id = tests.id('q1') and kind = 'quote'), 1::bigint, 'teklif kartı mesajı oluşur');
select tests.keep('q2', public.send_quote(tests.id('conv'), '{}', '[{"description":"Lote 2","qty":10,"unit_price_usd":3}]'));
select tests.keep('q3', public.send_quote(tests.id('conv'), '{}', '[{"description":"Lote 3","qty":10,"unit_price_usd":4}]'));
select tests.keep('q4', public.send_quote(tests.id('conv'), '{}', '[{"description":"Lote 4","qty":10,"unit_price_usd":5}]'));
reset role;

select is((select count(*) from public.notifications where user_id = 'aaaaaaaa-0000-4000-8000-0000000000a1' and kind = 'quote_received'),
  4::bigint, 'her teklif alıcıya bildirim üretir');

-- ── teklif kabulü → sipariş ──
select tests.login('bbbbbbbb-0000-4000-8000-0000000000b2');
select throws_ok($$ select public.respond_quote(tests.id('q1'), true) $$, '42501', 'not_participant', 'başka alıcı teklifi kabul edemez');
reset role;
select tests.login('aaaaaaaa-0000-4000-8000-0000000000a1');
select tests.keep('o1', public.respond_quote(tests.id('q1'), true));
select is((select status::text from public.quotes where id = tests.id('q1')), 'accepted', 'kabul edilen teklif accepted');
select is((select status::text from public.orders where id = tests.id('o1')), 'confirmed', 'sipariş confirmed başlar');
select is((select total_usd from public.orders where id = tests.id('o1')), 310.00::numeric, 'sipariş toplamı = teklif toplamı');
select matches((select number from public.orders where id = tests.id('o1')), '^TRT-[0-9]{2}-[0-9]{6}$', 'sipariş numarası TRT-YY-000001 biçiminde');
select ok((select buyer_company_id = tests.id('co_a') and supplier_company_id = tests.id('co_s') and conversation_id = tests.id('conv')
             from public.orders where id = tests.id('o1')), 'sipariş tarafları ve konuşması doğru');
select is((select count(*) from public.order_events where order_id = tests.id('o1') and status = 'confirmed'), 1::bigint, 'ilk sipariş olayı yazılır');
select is((select count(*) from public.messages where quote_id = tests.id('q1') and system_event = 'quote_accepted'), 1::bigint, 'sohbete sistem mesajı düşer');
select throws_ok($$ select public.respond_quote(tests.id('q1'), true) $$, 'P0001', 'invalid_transition', 'kabul edilmiş teklif tekrar yanıtlanamaz');
select is(public.respond_quote(tests.id('q2'), false), null::uuid, 'ret null döndürür');
select is((select status::text from public.quotes where id = tests.id('q2')), 'declined', 'reddedilen teklif declined');
reset role;
update public.quotes set valid_until = private.business_today() - 1 where id = tests.id('q3');
select tests.login('aaaaaaaa-0000-4000-8000-0000000000a1');
select throws_ok($$ select public.respond_quote(tests.id('q3'), true) $$, 'P0001', 'quote_expired', 'süresi geçmiş teklif kabul edilemez');
select is((select count(*) from public.orders where quote_id = tests.id('q3')), 0::bigint, 'süresi geçmiş teklif sipariş üretmez');
reset role;
select is((select count(*) from public.notifications where user_id = 'cccccccc-0000-4000-8000-0000000000c3' and kind = 'quote_accepted'),
  1::bigint, 'kabul tedarikçiye bildirilir');

-- ── geri çekme ──
select tests.login('cccccccc-0000-4000-8000-0000000000c3');
select lives_ok($$ select public.withdraw_quote(tests.id('q4')) $$, 'gönderilmiş teklif geri çekilir');
select throws_ok($$ select public.withdraw_quote(tests.id('q4')) $$, 'P0001', 'invalid_transition', 'geri çekilmiş teklif tekrar çekilemez');

-- ── sipariş durum geçişleri ──
select throws_ok($$ select public.advance_order(tests.id('o1'), 'shipped') $$, 'P0001', 'invalid_transition', 'confirmed → shipped geçersiz');
reset role;
select tests.login('aaaaaaaa-0000-4000-8000-0000000000a1');
select throws_ok($$ select public.advance_order(tests.id('o1'), 'proforma_sent') $$, 'P0001', 'invalid_transition', 'alıcı proforma gönderemez');
select throws_ok($$ select public.report_payment(tests.id('o1'), 'zelle', 310, 'z1', null) $$, 'P0001', 'order_not_payable', 'proformasız ödeme bildirilemez');
reset role;
select tests.login('cccccccc-0000-4000-8000-0000000000c3');
select lives_ok($$ select public.advance_order(tests.id('o1'), 'proforma_sent', 'PI-1') $$, 'confirmed → proforma_sent');
reset role;
select tests.login('aaaaaaaa-0000-4000-8000-0000000000a1');
select tests.keep('pay1', public.report_payment(tests.id('o1'), 'zelle', 310, 'ZL-1', tests.id('o1')::text || '/dekont.pdf'));
select is((select status::text from public.orders where id = tests.id('o1')), 'payment_reported', 'ödeme bildirimi → payment_reported');
reset role;
select tests.login('cccccccc-0000-4000-8000-0000000000c3');
select throws_ok($$ select public.advance_order(tests.id('o1'), 'in_production') $$, 'P0001', 'invalid_transition', 'onaysız ödemeyle üretime geçilemez');
select public.confirm_payment(tests.id('pay1'));
select is((select status::text || ' ' || paid_usd from public.orders where id = tests.id('o1')), 'payment_confirmed 310.00', 'ödeme onayı → payment_confirmed, paid_usd');
select throws_ok($$ select public.confirm_payment(tests.id('pay1')) $$, 'P0001', 'payment_already_confirmed', 'ödeme iki kez onaylanamaz');
select public.advance_order(tests.id('o1'), 'in_production');
select public.advance_order(tests.id('o1'), 'ready_to_ship');
select public.advance_order(tests.id('o1'), 'shipped', 'Zarpó', null, 'MSC Test', 'BL-1');
select is((select vessel || '/' || bl_number from public.orders where id = tests.id('o1')), 'MSC Test/BL-1', 'gemi ve konşimento kaydedilir');
select throws_ok($$ select public.advance_order(tests.id('o1'), 'cancelled') $$, 'P0001', 'invalid_transition', 'yüklemeden sonra iptal edilemez');
select throws_ok($$ select public.advance_order(tests.id('o1'), 'delivered') $$, 'P0001', 'invalid_transition', 'teslimi tedarikçi işaretleyemez');
reset role;
select tests.login('aaaaaaaa-0000-4000-8000-0000000000a1');
select throws_ok($$ select public.submit_review(tests.id('o1'), 5, 'x') $$, 'P0001', 'order_not_delivered', 'teslim öncesi değerlendirme yok');
select lives_ok($$ select public.advance_order(tests.id('o1'), 'delivered') $$, 'alıcı shipped → delivered');
select throws_ok($$ select public.submit_review(tests.id('o1'), 6, 'x') $$, '22023', 'invalid_rating', 'puan 1–5');
select public.submit_review(tests.id('o1'), 4, 'Bien');
select throws_ok($$ select public.submit_review(tests.id('o1'), 5, 'otra') $$, 'P0001', 'already_reviewed', 'sipariş başına tek değerlendirme');
reset role;
select is((select rating_avg || '/' || rating_count from public.companies where id = tests.id('co_s')), '4.00/1', 'şirket puan ortalaması güncellenir');
select is((select count(*) from public.order_events where order_id = tests.id('o1')), 8::bigint, 'her geçiş bir olay satırı');

select * from finish();
rollback;
