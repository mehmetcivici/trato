-- Düşman gözüyle: kiracılar arası erişim (her tablo × select/insert/update/delete, her kimlik
-- parametreli RPC başkasının kimliğiyle) + tek oturumda sınanabilen yarış/durum kuralları.
-- Gerçek paralel oturum gerektiren yarışlar: supabase/tests/concurrency/run.sh.
-- Tüm dosya tek işlemde çalışır ve sonunda geri alınır.
begin;
create extension if not exists pgtap with schema extensions;

-- ── yardımcılar (her test dosyasında aynı) + rows(): etkilenen satır sayısı ──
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
create function tests.rows(p_sql text) returns int language plpgsql as $$
declare n int;
begin
  execute p_sql;
  get diagnostics n = row_count;
  return n;
end $$;
grant execute on all functions in schema tests to anon, authenticated;

select plan(129);

-- ── fikstürler ──
-- A, B: alıcı · S, T: tedarikçi. A ve B, S ile konuşur; T kimseyle konuşmaz.
select tests.mkuser('adadadad-0000-4000-8000-00000000000a', 'a@adv.test');
select tests.mkuser('adadadad-0000-4000-8000-00000000000b', 'b@adv.test');
select tests.mkuser('adadadad-0000-4000-8000-00000000000c', 's@adv.test');
select tests.mkuser('adadadad-0000-4000-8000-00000000000d', 't@adv.test');
with c as (insert into public.categories (slug, name, hs_chapter) values ('adv-cat', '{"es":"ADV"}', '39') returning id)
select tests.keep('cat', id) from c;

select tests.login('adadadad-0000-4000-8000-00000000000a');
select tests.keep('co_a', public.complete_onboarding('buyer', 'Ana', 'Adv Compras A', 'Miranda', 'Caracas', '+58 1', 'es'));
reset role;
select tests.login('adadadad-0000-4000-8000-00000000000b');
select tests.keep('co_b', public.complete_onboarding('buyer', 'Beto', 'Adv Compras B', 'Zulia', 'Maracaibo', '+58 2', 'es'));
reset role;
select tests.login('adadadad-0000-4000-8000-00000000000c');
select tests.keep('co_s', public.complete_onboarding('supplier', 'Selim', 'Adv Tedarik S', 'Mersin', 'Mersin', null, 'tr'));
with p as (insert into public.products (company_id, category_id, slug, title, moq, fob_port, lead_time_days, status)
           values (public.current_company_id(), tests.id('cat'), 'adv-s-active', '{"es":"S activo"}', 10, 'TRMER', 10, 'active')
           returning id)
select tests.keep('p_s', id) from p;
with p as (insert into public.products (company_id, category_id, slug, title, moq, fob_port, lead_time_days, status)
           values (public.current_company_id(), tests.id('cat'), 'adv-s-draft', '{"es":"S borrador"}', 10, 'TRMER', 10, 'draft')
           returning id)
select tests.keep('p_s_draft', id) from p;
insert into public.price_tiers (product_id, min_qty, unit_price_usd) values (tests.id('p_s'), 10, 2), (tests.id('p_s_draft'), 10, 9);
with i as (insert into public.product_images (product_id, path) values (tests.id('p_s'), tests.id('co_s')::text || '/s.jpg') returning id)
select tests.keep('img_s', id) from i;
reset role;
select tests.login('adadadad-0000-4000-8000-00000000000d');
select tests.keep('co_t', public.complete_onboarding('supplier', 'Tuna', 'Adv Tedarik T', 'İzmir', 'İzmir', null, 'tr'));
with p as (insert into public.products (company_id, category_id, slug, title, moq, fob_port, lead_time_days, status)
           values (public.current_company_id(), tests.id('cat'), 'adv-t-active', '{"es":"T activo"}', 10, 'TRMER', 10, 'active')
           returning id)
select tests.keep('p_t', id) from p;
with p as (insert into public.products (company_id, category_id, slug, title, moq, fob_port, lead_time_days, status)
           values (public.current_company_id(), tests.id('cat'), 'adv-t-draft', '{"es":"T borrador"}', 10, 'TRMER', 10, 'draft')
           returning id)
select tests.keep('p_t_draft', id) from p;
insert into public.price_tiers (product_id, min_qty, unit_price_usd) values (tests.id('p_t'), 10, 3);
insert into public.product_images (product_id, path) values (tests.id('p_t'), tests.id('co_t')::text || '/t.jpg');
reset role;

select tests.login('adadadad-0000-4000-8000-00000000000a');
select tests.keep('conv_a', public.start_conversation(tests.id('co_s')));
reset role;
select tests.login('adadadad-0000-4000-8000-00000000000b');
select tests.keep('conv_b', public.start_conversation(tests.id('co_s')));
select public.send_message(tests.id('conv_b'), 'secreto B', 'es', gen_random_uuid());
with r as (insert into public.rfqs (buyer_company_id, title, qty, dest_port) values (tests.id('co_b'), 'Talep B gizli', 50, 'VELAG') returning id)
select tests.keep('rfq_b', id) from r;
insert into public.favorites (profile_id, product_id) values ('adadadad-0000-4000-8000-00000000000b', tests.id('p_s'));
update public.company_private set tax_id = 'J-B-123', legal_name = 'B Legal', address = 'Maracaibo' where company_id = tests.id('co_b');
reset role;

select tests.login('adadadad-0000-4000-8000-00000000000c');
select tests.keep('q_a', public.send_quote(tests.id('conv_a'), '{}',
  jsonb_build_array(jsonb_build_object('product_id', tests.id('p_s'), 'qty', 20, 'unit_price_usd', 2))));
select tests.keep('q_b', public.send_quote(tests.id('conv_b'), '{}',
  jsonb_build_array(jsonb_build_object('product_id', tests.id('p_s'), 'qty', 20, 'unit_price_usd', 2))));
select tests.keep('q_b2', public.send_quote(tests.id('conv_b'), '{}',
  jsonb_build_array(jsonb_build_object('description', 'ikinci', 'qty', 1, 'unit_price_usd', 1))));
reset role;
select tests.login('adadadad-0000-4000-8000-00000000000a');
select tests.keep('o_a', public.respond_quote(tests.id('q_a'), true));
reset role;
select tests.login('adadadad-0000-4000-8000-00000000000b');
select tests.keep('o_b', public.respond_quote(tests.id('q_b'), true));
reset role;
select tests.login('adadadad-0000-4000-8000-00000000000c');
select public.advance_order(tests.id('o_a'), 'proforma_sent');
select public.advance_order(tests.id('o_b'), 'proforma_sent');
reset role;
select tests.login('adadadad-0000-4000-8000-00000000000b');
select tests.keep('pay_b', public.report_payment(tests.id('o_b'), 'zelle', 40, 'ref-b', null));
reset role;

-- B için değerlendirme ve depo nesneleri (postgres olarak)
insert into public.reviews (order_id, buyer_company_id, supplier_company_id, rating, comment)
values (tests.id('o_b'), tests.id('co_b'), tests.id('co_s'), 4, 'B yorumu');
insert into storage.objects (bucket_id, name) values
  ('chat', tests.id('conv_b')::text || '/b.txt'),
  ('docs', tests.id('o_b')::text || '/b.pdf'),
  ('catalog', tests.id('co_s')::text || '/s.jpg'),
  ('catalog', tests.id('co_t')::text || '/t.jpg');

-- ═════════════ Alıcı A → alıcı B'nin verisi ═════════════
select tests.login('adadadad-0000-4000-8000-00000000000a');
-- okuma
select is((select count(*) from public.rfqs where id = tests.id('rfq_b')), 0::bigint, 'A: B''nin talebi (tablo) görünmez');
select is((select count(*) from public.quote_items where quote_id = tests.id('q_b')), 0::bigint, 'A: B''nin teklif kalemleri görünmez');
select is((select count(*) from public.payments where order_id = tests.id('o_b')), 0::bigint, 'A: B''nin ödemeleri görünmez');
select is((select count(*) from public.reviews where order_id = tests.id('o_b')), 0::bigint, 'A: B''nin değerlendirme satırı görünmez');
select is((select count(*) from public.favorites where profile_id = 'adadadad-0000-4000-8000-00000000000b'), 0::bigint, 'A: B''nin favorileri görünmez');
select is((select count(*) from public.profiles where id = 'adadadad-0000-4000-8000-00000000000b'), 0::bigint, 'A: B''nin profili (telefon) görünmez');
select is((select count(*) from public.messages where body = 'secreto B'), 0::bigint, 'A: B''nin mesaj metni hiçbir yoldan görünmez');
select is((select count(*) from public.notifications where user_id = 'adadadad-0000-4000-8000-00000000000b'), 0::bigint, 'A: B''nin bildirimleri görünmez');
select is((select count(*) from public.admin_verification_queue), 0::bigint, 'A: admin doğrulama kuyruğu boş döner');
select is((select is_mine from public.rfq_board where id = tests.id('rfq_b')), false, 'A: B''nin talebi panoda is_mine=false');
select is((public.my_context() -> 'company' ->> 'id')::uuid, tests.id('co_a'), 'A: my_context yalnız kendi şirketi');
-- yazma (tablo)
select is(tests.rows($$ update public.rfqs set title = 'ele geçirildi' where id = tests.id('rfq_b') $$), 0, 'A: B''nin talebini güncelleyemez (0 satır)');
select throws_ok($$ insert into public.rfqs (buyer_company_id, title, qty, dest_port) values (tests.id('co_b'), 'B adına talep', 1, 'VELAG') $$,
  '42501', null, 'A: B adına talep açamaz');
select throws_ok($$ delete from public.rfqs where id = tests.id('rfq_b') $$, '42501', null, 'A: talep silme yetkisi yok');
select is(tests.rows($$ update public.notifications set read_at = now() where user_id = 'adadadad-0000-4000-8000-00000000000b' $$), 0, 'A: B''nin bildirimini okundu yapamaz');
select is(tests.rows($$ delete from public.notifications where user_id = 'adadadad-0000-4000-8000-00000000000b' $$), 0, 'A: B''nin bildirimini silemez');
select throws_ok($$ insert into public.notifications (user_id, kind) values ('adadadad-0000-4000-8000-00000000000b', 'x') $$, '42501', null, 'A: bildirim ekleyemez');
select throws_ok($$ update public.notifications set payload = '{}' where user_id = 'adadadad-0000-4000-8000-00000000000a' $$, '42501', null, 'A: bildirim yükünü (payload) değiştiremez');
select is(tests.rows($$ update public.profiles set full_name = 'x' where id = 'adadadad-0000-4000-8000-00000000000b' $$), 0, 'A: B''nin profilini güncelleyemez');
select throws_ok($$ update public.profiles set role = 'admin' where id = 'adadadad-0000-4000-8000-00000000000a' $$, '42501', null, 'A: kendi rolünü yükseltemez');
select is(tests.rows($$ update public.companies set name = 'x' where id = tests.id('co_b') $$), 0, 'A: B şirketini güncelleyemez');
select is(tests.rows($$ update public.companies set name = 'x' where id = tests.id('co_s') $$), 0, 'A: tedarikçi şirketini güncelleyemez');
select throws_ok($$ update public.companies set owner_id = 'adadadad-0000-4000-8000-00000000000a' where id = tests.id('co_b') $$, '42501', null, 'A: owner_id yazılamaz');
select is(tests.rows($$ update public.company_private set tax_id = 'x' where company_id = tests.id('co_b') $$), 0, 'A: B''nin özel bilgisini güncelleyemez');
select throws_ok($$ insert into public.company_private (company_id) values (gen_random_uuid()) $$, '42501', null, 'A: company_private ekleyemez');
select throws_ok($$ delete from public.company_private where company_id = tests.id('co_a') $$, '42501', null, 'A: company_private silemez');
select throws_ok($$ update public.company_private set verification_note = 'onaylı' where company_id = tests.id('co_a') $$, '42501', null, 'A: admin notunu yazamaz');
select throws_ok($$ insert into public.favorites (profile_id, product_id) values ('adadadad-0000-4000-8000-00000000000b', tests.id('p_t')) $$, '42501', null, 'A: B adına favori ekleyemez');
select is(tests.rows($$ delete from public.favorites where profile_id = 'adadadad-0000-4000-8000-00000000000b' $$), 0, 'A: B''nin favorisini silemez');
select throws_ok($$ insert into public.reviews (order_id, buyer_company_id, supplier_company_id, rating) values (tests.id('o_a'), tests.id('co_a'), tests.id('co_s'), 5) $$, '42501', null, 'A: değerlendirmeyi doğrudan ekleyemez');
select throws_ok($$ insert into public.payments (order_id, method, amount_usd, reported_by) values (tests.id('o_a'), 'zelle', 1, 'adadadad-0000-4000-8000-00000000000a') $$, '42501', null, 'A: ödemeyi doğrudan ekleyemez');
select throws_ok($$ update public.payments set confirmed_at = now() where order_id = tests.id('o_a') $$, '42501', null, 'A: ödemeyi doğrudan onaylayamaz');
select throws_ok($$ insert into public.quotes (conversation_id, supplier_company_id, buyer_company_id, origin_port, lead_time_days, valid_until) values (tests.id('conv_a'), tests.id('co_s'), tests.id('co_a'), 'TRMER', 1, current_date + 1) $$, '42501', null, 'A: teklifi doğrudan ekleyemez');
select throws_ok($$ update public.quotes set total_usd = 0 where id = tests.id('q_a') $$, '42501', null, 'A: teklif tutarını değiştiremez');
select throws_ok($$ insert into public.order_events (order_id, status) values (tests.id('o_a'), 'delivered') $$, '42501', null, 'A: sipariş olayı ekleyemez');
select throws_ok($$ update public.conversations set buyer_unread = 0, supplier_unread = 0 where id = tests.id('conv_a') $$, '42501', null, 'A: konuşma sayaçlarını doğrudan yazamaz');
-- RPC IDOR
select throws_ok($$ select public.respond_quote(tests.id('q_b2'), true) $$, '42501', 'not_participant', 'A: B''nin teklifini kabul edemez');
select throws_ok($$ select public.advance_order(tests.id('o_b'), 'cancelled') $$, '42501', 'not_participant', 'A: B''nin siparişini iptal edemez');
select throws_ok($$ select public.report_payment(tests.id('o_b'), 'zelle', 1, '', null) $$, '42501', 'not_participant', 'A: B''nin siparişine ödeme bildiremez');
select throws_ok($$ select public.submit_review(tests.id('o_b'), 1, 'kötü') $$, '42501', 'not_participant', 'A: B''nin siparişini değerlendiremez');
select throws_ok($$ select public.mark_conversation_read(tests.id('conv_b')) $$, '42501', 'not_participant', 'A: B''nin konuşmasını okundu yapamaz');
select throws_ok($$ select public.send_message(tests.id('conv_a'), 'x', 'es', gen_random_uuid(), 'rfq', null, tests.id('rfq_b')) $$, 'P0002', 'rfq_not_found', 'A: B''nin talebini kendi sohbetine bağlayamaz');
select throws_ok($$ select public.send_message(tests.id('conv_a'), '', 'es', gen_random_uuid(), 'file', null, null, tests.id('conv_b')::text || '/b.txt') $$, '22023', 'invalid_attachment', 'A: B''nin sohbet dosyasını ek olarak gösteremez');
select throws_ok($$ select public.send_message(tests.id('conv_a'), '', 'es', gen_random_uuid(), 'product', tests.id('p_t_draft')) $$, 'P0002', 'product_not_found', 'A: başka tedarikçinin taslak ürününü paylaşamaz');
select throws_ok($$ select public.report_payment(tests.id('o_a'), 'zelle', 1, '', tests.id('o_b')::text || '/b.pdf') $$, '22023', 'invalid_attachment', 'A: B''nin sipariş belgesini dekont gösteremez');
select throws_ok($$ select public.advance_order(tests.id('o_a'), 'cancelled', '', tests.id('o_a')::text || '/../' || tests.id('o_b')::text || '/b.pdf') $$, '22023', 'invalid_attachment', 'A: ek yolunda .. ile başka siparişe çıkamaz');
select throws_ok($$ select public.confirm_payment(tests.id('pay_b')) $$, '42501', 'not_supplier', 'A: ödeme onaylayamaz (alıcı)');
select throws_ok($$ select public.withdraw_quote(tests.id('q_b2')) $$, '42501', 'not_supplier', 'A: teklif geri çekemez (alıcı)');
select throws_ok($$ select public.send_quote(tests.id('conv_a'), '{}', '[{"description":"x","qty":1,"unit_price_usd":1}]') $$, '42501', 'not_supplier', 'A: teklif gönderemez (alıcı)');
select throws_ok($$ select public.start_conversation_from_rfq(tests.id('rfq_b')) $$, '42501', 'not_supplier', 'A: talep üzerinden sohbet açamaz (alıcı)');
select throws_ok($$ select public.advance_order(tests.id('o_a'), 'in_production') $$, 'P0001', 'invalid_transition', 'A: tedarikçi geçişini yapamaz');
select throws_ok($$ select public.admin_set_verification(tests.id('co_a'), 'verified', null) $$, '42501', 'not_admin', 'A: kendini doğrulayamaz');
select throws_ok($$ select public.admin_overview() $$, '42501', 'not_admin', 'A: admin özeti alamaz');
select throws_ok($$ select public.run_maintenance() $$, '42501', null, 'A: run_maintenance çağıramaz');
select throws_ok($$ select public.refresh_conversation_stats(null) $$, '42501', null, 'A: refresh_conversation_stats çağıramaz');
-- depolama
select is((select count(*) from storage.objects where bucket_id = 'chat' and name like tests.id('conv_b')::text || '/%'), 0::bigint, 'A: B''nin sohbet dosyası görünmez');
select is((select count(*) from storage.objects where bucket_id = 'docs' and name like tests.id('o_b')::text || '/%'), 0::bigint, 'A: B''nin sipariş belgesi görünmez');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('chat', tests.id('conv_b')::text || '/sizma.txt') $$, '42501', null, 'A: B''nin sohbet klasörüne yükleyemez');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('docs', tests.id('o_b')::text || '/sizma.pdf') $$, '42501', null, 'A: B''nin sipariş klasörüne yükleyemez');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('catalog', tests.id('co_a')::text || '/x.jpg') $$, '42501', null, 'A: alıcı katalog kovasına yükleyemez');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('company', tests.id('co_b')::text || '/logo.jpg') $$, '42501', null, 'A: B''nin şirket klasörüne yükleyemez');
reset role;

-- ═════════════ Tedarikçi T → tedarikçi S'nin verisi ═════════════
select tests.login('adadadad-0000-4000-8000-00000000000d');
select is((select count(*) from public.products where id = tests.id('p_s_draft')), 0::bigint, 'T: S''nin taslak ürünü görünmez');
select is((select count(*) from public.price_tiers where product_id = tests.id('p_s_draft')), 0::bigint, 'T: S''nin taslak ürün kademesi görünmez');
select is((select count(*) from public.list_products(p_ids => array[tests.id('p_s_draft')])), 0::bigint, 'T: list_products(p_ids) taslağı sızdırmaz');
select is(public.product_detail('adv-s-draft'), null, 'T: product_detail taslağı sızdırmaz');
select is(tests.rows($$ update public.products set status = 'paused' where id = tests.id('p_s') $$), 0, 'T: S''nin ürününü güncelleyemez');
select is(tests.rows($$ delete from public.products where id = tests.id('p_s') $$), 0, 'T: S''nin ürününü silemez');
select throws_ok($$ insert into public.products (company_id, category_id, slug, title, moq, fob_port, lead_time_days) values (tests.id('co_s'), tests.id('cat'), 'adv-sahte', '{"es":"x"}', 1, 'TRMER', 1) $$, '42501', null, 'T: S adına ürün ekleyemez');
select throws_ok($$ update public.products set company_id = tests.id('co_s') where id = tests.id('p_t') $$, '42501', null, 'T: ürününü S''ye taşıyamaz (company_id yazılamaz)');
select throws_ok($$ insert into public.price_tiers (product_id, min_qty, unit_price_usd) values (tests.id('p_s'), 500, 0.01) $$, '42501', null, 'T: S''nin ürününe kademe ekleyemez');
select is(tests.rows($$ update public.price_tiers set unit_price_usd = 999 where product_id = tests.id('p_s') $$), 0, 'T: S''nin kademesini değiştiremez');
select is(tests.rows($$ delete from public.price_tiers where product_id = tests.id('p_s') $$), 0, 'T: S''nin kademesini silemez');
select throws_ok($$ update public.price_tiers set product_id = tests.id('p_s') where product_id = tests.id('p_t') $$, '42501', null, 'T: kendi kademesini S''nin ürününe taşıyamaz');
select throws_ok($$ insert into public.product_images (product_id, path) values (tests.id('p_s'), tests.id('co_t')::text || '/t.jpg') $$, '42501', null, 'T: S''nin ürününe görsel ekleyemez');
select is(tests.rows($$ update public.product_images set path = 'x/y.jpg' where id = tests.id('img_s') $$), 0, 'T: S''nin görsel kaydını değiştiremez');
select is(tests.rows($$ delete from public.product_images where id = tests.id('img_s') $$), 0, 'T: S''nin görsel kaydını silemez');
-- Y1: başka şirketin depo dosyasını kendi kaydına bağlama
select throws_ok($$ insert into public.product_images (product_id, path) values (tests.id('p_t'), tests.id('co_s')::text || '/s.jpg') $$, '42501', null, 'T: kendi ürününe S''nin katalog dosyasını bağlayamaz');
select throws_ok($$ insert into public.product_images (product_id, path) values (tests.id('p_t'), tests.id('co_t')::text || '/../' || tests.id('co_s')::text || '/s.jpg') $$, '42501', null, 'T: görsel yolunda .. kullanamaz');
select lives_ok($$ insert into public.product_images (product_id, path) values (tests.id('p_t'), tests.id('co_t')::text || '/t2.jpg') $$, 'T: kendi önekli görsel eklenir');
select throws_ok($$ update public.companies set logo_path = tests.id('co_s')::text || '/logo.jpg' where id = tests.id('co_t') $$, '42501', null, 'T: logosunu S''nin dosyasına bağlayamaz');
select throws_ok($$ update public.companies set cover_path = tests.id('co_s')::text || '/cover.jpg' where id = tests.id('co_t') $$, '42501', null, 'T: kapağını S''nin dosyasına bağlayamaz');
select lives_ok($$ update public.companies set logo_path = tests.id('co_t')::text || '/logo.jpg', cover_path = null where id = tests.id('co_t') $$, 'T: kendi önekli logo yazılır');
-- siparişler / teklifler / ödemeler
select is((select count(*) from public.orders where supplier_company_id = tests.id('co_s')), 0::bigint, 'T: S''nin siparişleri görünmez');
select is((select count(*) from public.quotes where supplier_company_id = tests.id('co_s')), 0::bigint, 'T: S''nin teklifleri görünmez');
select is((select count(*) from public.payments where id = tests.id('pay_b')), 0::bigint, 'T: S''ye yapılan ödeme görünmez');
select is((select count(*) from public.company_private where company_id = tests.id('co_s')), 0::bigint, 'T: S''nin özel bilgisi görünmez');
select is((select count(*) from public.rfqs where id = tests.id('rfq_b')), 0::bigint, 'T: sohbeti olmayan alıcının talep satırı görünmez');
select throws_ok($$ select public.advance_order(tests.id('o_b'), 'cancelled') $$, '42501', 'not_participant', 'T: S''nin siparişini iptal edemez');
select throws_ok($$ select public.confirm_payment(tests.id('pay_b')) $$, '42501', 'not_participant', 'T: S''ye yapılan ödemeyi onaylayamaz');
select throws_ok($$ select public.withdraw_quote(tests.id('q_b2')) $$, '42501', 'not_participant', 'T: S''nin teklifini geri çekemez');
select throws_ok($$ select public.send_quote(tests.id('conv_b'), '{}', '[{"description":"x","qty":1,"unit_price_usd":1}]') $$, '42501', 'not_participant', 'T: S''nin sohbetine teklif gönderemez');
select throws_ok($$ select public.send_message(tests.id('conv_b'), 'x', 'tr', gen_random_uuid()) $$, '42501', 'not_participant', 'T: S''nin sohbetine yazamaz');
select is((select count(*) from storage.objects where bucket_id = 'catalog' and name like tests.id('co_s')::text || '/%'), 1::bigint, 'T: katalog dosyaları herkese açık okunur');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('catalog', tests.id('co_s')::text || '/sahte.jpg') $$, '42501', null, 'T: S''nin katalog klasörüne yükleyemez');
select is(tests.rows($$ update storage.objects set metadata = '{}' where bucket_id = 'catalog' and name like tests.id('co_s')::text || '/%' $$), 0, 'T: S''nin katalog dosyasını değiştiremez');
reset role;

-- ═════════════ Tedarikçi S → kendi sohbetindeki ihlaller ═════════════
select tests.login('adadadad-0000-4000-8000-00000000000c');
select throws_ok($$ select public.send_quote(tests.id('conv_a'), '{}', jsonb_build_array(jsonb_build_object('product_id', tests.id('p_t'), 'qty', 1, 'unit_price_usd', 1))) $$,
  '42501', 'product_not_owned', 'S: teklife T''nin ürününü koyamaz');
select throws_ok($$ select public.send_quote(tests.id('conv_a'), jsonb_build_object('rfq_id', tests.id('rfq_b')), '[{"description":"x","qty":1,"unit_price_usd":1}]') $$,
  'P0002', 'rfq_not_found', 'S: A''ya B''nin talebiyle teklif veremez');
select throws_ok($$ select public.report_payment(tests.id('o_a'), 'zelle', 1, '', null) $$, '42501', 'not_buyer', 'S: ödeme bildiremez (tedarikçi)');
select throws_ok($$ select public.submit_review(tests.id('o_a'), 5, '') $$, '42501', 'not_buyer', 'S: kendine değerlendirme yazamaz');
select throws_ok($$ select public.respond_quote(tests.id('q_b2'), true) $$, '42501', 'not_buyer', 'S: kendi teklifini kabul edemez');
select throws_ok($$ select public.advance_order(tests.id('o_a'), 'delivered') $$, 'P0001', 'invalid_transition', 'S: alıcı geçişini (delivered) yapamaz');
select is((select count(*) from public.company_private where company_id = tests.id('co_b')), 0::bigint, 'S: karşı taraf alıcının özel bilgisi görünmez');
reset role;

-- ═════════════ anon ═════════════
select tests.as_anon();
select throws_ok($$ select * from public.orders $$, '42501', null, 'anon: orders okunamaz');
select throws_ok($$ select * from public.payments $$, '42501', null, 'anon: payments okunamaz');
select throws_ok($$ select * from public.messages $$, '42501', null, 'anon: messages okunamaz');
select throws_ok($$ select * from public.quotes $$, '42501', null, 'anon: quotes okunamaz');
select throws_ok($$ select * from public.notifications $$, '42501', null, 'anon: notifications okunamaz');
select throws_ok($$ select * from public.profiles $$, '42501', null, 'anon: profiles okunamaz');
select throws_ok($$ select * from public.reviews $$, '42501', null, 'anon: reviews (alıcı kimlikli) okunamaz');
select throws_ok($$ select * from public.admin_verification_queue $$, '42501', null, 'anon: admin kuyruğu okunamaz');
select throws_ok($$ select public.respond_quote(gen_random_uuid(), true) $$, '42501', null, 'anon: yazma RPC''si çağıramaz');
select throws_ok($$ insert into public.products (company_id, category_id, slug, title, moq, fob_port, lead_time_days) values (tests.id('co_s'), tests.id('cat'), 'adv-anon', '{}', 1, 'TRMER', 1) $$, '42501', null, 'anon: ürün ekleyemez');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('catalog', tests.id('co_s')::text || '/anon.jpg') $$, '42501', null, 'anon: depoya yükleyemez');
select is((select count(*) from storage.objects where bucket_id in ('chat', 'docs')), 0::bigint, 'anon: özel kovalar görünmez');
select is((select count(*) from public.supplier_reviews where id = tests.id('o_b') and comment = 'B yorumu'), 1::bigint, 'anon: değerlendirme halka açık yüzde görünür');
reset role;
select hasnt_column('public', 'supplier_reviews', 'buyer_company_id', 'supplier_reviews alıcı kimliği taşımaz');
select hasnt_column('public', 'rfq_board', 'buyer_company_id', 'rfq_board alıcı kimliği taşımaz');

-- ═════════════ Tek oturumda sınanabilen yarış/durum kuralları ═════════════
select tests.login('adadadad-0000-4000-8000-00000000000a');
select is(public.complete_onboarding('buyer', 'Ana', 'Adv Compras A', null, null, null, 'es'), tests.id('co_a'), 'tekrar kayıt aynı şirketi döndürür');
select throws_ok($$ select public.complete_onboarding('supplier', 'Ana', 'Adv Compras A', null, null, null, 'tr') $$, 'P0001', 'already_onboarded', 'farklı rolle tekrar kayıt reddedilir');
select throws_ok($$ select public.respond_quote(tests.id('q_a'), true) $$, 'P0001', 'invalid_transition', 'kabul edilmiş teklif ikinci kez kabul edilemez');
reset role;
select tests.login('adadadad-0000-4000-8000-00000000000c');
select throws_ok($$ select public.withdraw_quote(tests.id('q_a')) $$, 'P0001', 'invalid_transition', 'kabul edilmiş teklif geri çekilemez');
select lives_ok($$ select public.confirm_payment(tests.id('pay_b')) $$, 'ödeme onaylanır');
select throws_ok($$ select public.confirm_payment(tests.id('pay_b')) $$, 'P0001', 'payment_already_confirmed', 'aynı ödeme ikinci kez onaylanamaz');
select is((select paid_usd from public.orders where id = tests.id('o_b')), 40.00::numeric, 'paid_usd bir kez sayılır');
select throws_ok($$ select public.advance_order(tests.id('o_b'), 'proforma_sent') $$, 'P0001', 'invalid_transition', 'geçilmiş adım tekrar yapılamaz');
reset role;
-- hız sınırı sınırda: 9 olay + 1 talep geçer, 11. reddedilir
insert into private.rate_events (user_id, action) select 'adadadad-0000-4000-8000-00000000000a', 'rfq_insert' from generate_series(1, 9);
select tests.login('adadadad-0000-4000-8000-00000000000a');
select lives_ok($$ insert into public.rfqs (buyer_company_id, title, qty, dest_port) values (tests.id('co_a'), 'Onuncu talep', 1, 'VELAG') $$, 'hız sınırı: 10. talep geçer');
select throws_ok($$ insert into public.rfqs (buyer_company_id, title, qty, dest_port) values (tests.id('co_a'), 'On birinci', 1, 'VELAG') $$, 'P0001', 'rate_limited', 'hız sınırı: 11. talep reddedilir');
reset role;

-- kilit kipi: konuşma/talep/şirket üst satırları FK KEY SHARE ile çakışmayan kiple kilitlenir (K1, K3)
select ok(pg_get_functiondef('private.messages_after_insert'::regproc) ~ 'for no key update', 'messages_after_insert konuşmayı FOR NO KEY UPDATE ile kilitler');
select ok(pg_get_functiondef('private.rate_limit(text,int,interval)'::regprocedure) ~ 'pg_advisory_xact_lock', 'rate_limit kullanıcı+eylem başına sıraya girer');

select * from finish();
rollback;
