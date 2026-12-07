-- Trato · satır düzeyi güvenlik ve tablo yetkileri.
-- İlke: her tabloda RLS açık, politika yoksa ret. Tablo yetkileri de en dar hâline
-- çekilir: önce anon/authenticated'dan her şey alınır, sonra gereken açılır.
-- Mesaj/teklif/sipariş/ödeme/konteyner payı/değerlendirme yazımı yalnız RPC iledir.

do $$
declare t text;
begin
  foreach t in array array[
    'ports','freight_rates','duty_rates','fx_rates','categories',
    'profiles','companies','company_private',
    'products','product_images','price_tiers','favorites',
    'rfqs','conversations','quotes','quote_items','messages',
    'shared_containers','orders','order_events','payments','container_slots',
    'reviews','notifications']
  loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on table public.%I from anon, authenticated', t);
    execute format('grant all on table public.%I to service_role', t);
  end loop;
end $$;

revoke all on sequence public.order_number_seq from anon, authenticated;

-- ───────────────────────── Referans verileri: herkes okur, admin yazar ─────────────────────────

do $$
declare t text;
begin
  foreach t in array array['ports','freight_rates','duty_rates','fx_rates','categories']
  loop
    execute format('grant select on table public.%I to anon, authenticated', t);
    execute format('grant insert, update, delete on table public.%I to authenticated', t);
    execute format($p$create policy %1$s_read on public.%1$I for select to anon, authenticated using (true)$p$, t);
    execute format($p$create policy %1$s_admin on public.%1$I for all to authenticated
                     using ((select public.is_admin())) with check ((select public.is_admin()))$p$, t);
  end loop;
end $$;

-- ───────────────────────── Profiller ─────────────────────────
-- Ekleme complete_onboarding ile. Rol değiştirilemez (sütun yetkisi yok).

grant select on table public.profiles to authenticated;
grant update (full_name, phone, whatsapp, locale, data_saver) on table public.profiles to authenticated;

create policy profiles_select on public.profiles for select to authenticated using (
  id = (select auth.uid())
  or (select public.is_admin())
  or private.is_counterpart_profile(id)
);
create policy profiles_update on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- ───────────────────────── Şirketler ─────────────────────────
-- Tedarikçiler herkese açık. Alıcı şirketi: sahibi, admin ve ortak konuşması olan tedarikçi.
-- Doğrulama/puan/yanıt süresi/tür sütunları istemciden yazılamaz (sütun yetkisi verilmez);
-- admin doğrulamayı admin_set_verification RPC'siyle yapar.

grant select on table public.companies to anon, authenticated;
grant update (name, region, city, about, logo_path, cover_path, founded_year, employees_range,
              export_since, certifications, main_port, website)
  on table public.companies to authenticated;

create policy companies_select on public.companies for select to anon, authenticated using (
  kind = 'supplier'
  or owner_id = (select auth.uid())
  or (select public.is_admin())
  or private.is_counterpart_of(id)
);
create policy companies_update on public.companies for update to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));

grant select on table public.company_private to authenticated;
grant update (tax_id, legal_name, address) on table public.company_private to authenticated;

create policy company_private_select on public.company_private for select to authenticated using (
  company_id = (select public.current_company_id()) or (select public.is_admin())
);
create policy company_private_update on public.company_private for update to authenticated
  using (company_id = (select public.current_company_id()))
  with check (company_id = (select public.current_company_id()));

-- ───────────────────────── Katalog ─────────────────────────
-- Aktif ürünler herkese açık; tedarikçi kendi ürünlerini (her durumda) görür ve yönetir.

grant select on table public.products to anon, authenticated;
grant insert (id, company_id, category_id, slug, title, description, specs, hs_code, unit, moq, fob_port,
              lead_time_days, units_per_carton, carton_cbm, carton_kg, sample_available, status)
  on table public.products to authenticated;
grant update (category_id, slug, title, description, specs, hs_code, unit, moq, fob_port,
              lead_time_days, units_per_carton, carton_cbm, carton_kg, sample_available, status)
  on table public.products to authenticated;
grant delete on table public.products to authenticated;

create policy products_select on public.products for select to anon, authenticated using (
  status = 'active'
  or company_id = (select public.current_company_id())
  or (select public.is_admin())
);
create policy products_insert on public.products for insert to authenticated with check (
  company_id = (select public.current_company_id())
  and (select public.current_company_kind()) = 'supplier'
);
create policy products_update on public.products for update to authenticated
  using (company_id = (select public.current_company_id()))
  with check (company_id = (select public.current_company_id()));
create policy products_delete on public.products for delete to authenticated
  using (company_id = (select public.current_company_id()));

-- Görsel ve fiyat kademesi: görünürlük ürününkine bağlı (alt sorguda products RLS'i işler).
grant select on table public.product_images, public.price_tiers to anon, authenticated;
grant insert, update, delete on table public.product_images, public.price_tiers to authenticated;

create policy product_images_select on public.product_images for select to anon, authenticated using (
  exists (select 1 from public.products p where p.id = product_id)
);
create policy product_images_write on public.product_images for all to authenticated
  using (exists (select 1 from public.products p where p.id = product_id
                  and p.company_id = (select public.current_company_id())))
  with check (exists (select 1 from public.products p where p.id = product_id
                       and p.company_id = (select public.current_company_id())));

create policy price_tiers_select on public.price_tiers for select to anon, authenticated using (
  exists (select 1 from public.products p where p.id = product_id)
);
create policy price_tiers_write on public.price_tiers for all to authenticated
  using (exists (select 1 from public.products p where p.id = product_id
                  and p.company_id = (select public.current_company_id())))
  with check (exists (select 1 from public.products p where p.id = product_id
                       and p.company_id = (select public.current_company_id())));

grant select, insert, delete on table public.favorites to authenticated;
create policy favorites_own on public.favorites for all to authenticated
  using (profile_id = (select auth.uid())) with check (profile_id = (select auth.uid()));

-- ───────────────────────── Teklif talepleri ─────────────────────────
-- Tablo yalnız sahibine, admin'e ve ortak konuşması olan tedarikçiye açık.
-- Halka açık pano: rfq_board görünümü (alıcı kimliği yok).

grant select on table public.rfqs to authenticated;
-- expires_at istemciye kapalı (varsayılan 30 gün); süresiz talep açılamasın.
grant insert (category_id, buyer_company_id, title, details, lang, qty, unit, target_price_usd, dest_port, needed_by)
  on table public.rfqs to authenticated;
grant update (category_id, title, details, lang, qty, unit, target_price_usd, dest_port, needed_by, status)
  on table public.rfqs to authenticated;

create policy rfqs_select on public.rfqs for select to authenticated using (
  buyer_company_id = (select public.current_company_id())
  or (select public.is_admin())
  or private.is_counterpart_of(buyer_company_id)
);
create policy rfqs_insert on public.rfqs for insert to authenticated with check (
  buyer_company_id = (select public.current_company_id())
  and (select public.current_company_kind()) = 'buyer'
);
create policy rfqs_update on public.rfqs for update to authenticated
  using (buyer_company_id = (select public.current_company_id()))
  with check (buyer_company_id = (select public.current_company_id()) and status in ('open', 'closed'));

-- ───────────────────────── Konuşma, mesaj, teklif ─────────────────────────
-- Yalnız iki taraf okur. Yazma RPC ile (send_message, send_quote…).

grant select on table public.conversations, public.messages, public.quotes, public.quote_items to authenticated;

create policy conversations_select on public.conversations for select to authenticated using (
  (select public.current_company_id()) in (buyer_company_id, supplier_company_id)
);
create policy messages_select on public.messages for select to authenticated using (
  private.is_conversation_participant(conversation_id)
);
create policy quotes_select on public.quotes for select to authenticated using (
  (select public.current_company_id()) in (buyer_company_id, supplier_company_id)
);
create policy quote_items_select on public.quote_items for select to authenticated using (
  exists (select 1 from public.quotes q where q.id = quote_id)
);

-- ───────────────────────── Siparişler ve ödemeler ─────────────────────────

grant select on table public.orders, public.order_events, public.payments to authenticated;

create policy orders_select on public.orders for select to authenticated using (
  (select public.current_company_id()) in (buyer_company_id, supplier_company_id)
);
create policy order_events_select on public.order_events for select to authenticated using (
  exists (select 1 from public.orders o where o.id = order_id)
);
create policy payments_select on public.payments for select to authenticated using (
  exists (select 1 from public.orders o where o.id = order_id)
);

-- ───────────────────────── Ortak konteyner ─────────────────────────
-- Konteyner satırı alıcı kimliği içermez: herkese açık; admin yönetir.
-- Paylar (slot) yalnız sahibine ve admin'e; ayırtma RPC ile.

grant select on table public.shared_containers to anon, authenticated;
grant insert (id, code, origin_port, dest_port, container_type, capacity_cbm, freight_usd, cutoff_date, etd, eta, status)
  on table public.shared_containers to authenticated;
grant update (code, origin_port, dest_port, container_type, capacity_cbm, freight_usd, cutoff_date, etd, eta, status)
  on table public.shared_containers to authenticated;

create policy shared_containers_read on public.shared_containers for select to anon, authenticated using (true);
create policy shared_containers_admin_insert on public.shared_containers for insert to authenticated
  with check ((select public.is_admin()));
create policy shared_containers_admin_update on public.shared_containers for update to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));

grant select on table public.container_slots to authenticated;
create policy container_slots_select on public.container_slots for select to authenticated using (
  buyer_company_id = (select public.current_company_id()) or (select public.is_admin())
);

-- ───────────────────────── Değerlendirme ve bildirim ─────────────────────────
-- Değerlendirmenin halka açık yüzü supplier_reviews görünümüdür (alıcı kimliği yok).

grant select on table public.reviews to authenticated;
create policy reviews_select on public.reviews for select to authenticated using (
  (select public.current_company_id()) in (buyer_company_id, supplier_company_id)
  or (select public.is_admin())
);

grant select, delete on table public.notifications to authenticated;
grant update (read_at) on table public.notifications to authenticated;
create policy notifications_own on public.notifications for select to authenticated
  using (user_id = (select auth.uid()));
create policy notifications_update on public.notifications for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy notifications_delete on public.notifications for delete to authenticated
  using (user_id = (select auth.uid()));
