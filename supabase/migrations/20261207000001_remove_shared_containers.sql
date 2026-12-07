-- Trato · ortak konteyner özelliği kaldırıldı (ürün kararı, 7 Ara 2026).
-- Gönderimi platform düzenlemez; firmalar kendileri ayarlar. İndirilmiş maliyet hesabı
-- (estimate_landed_cost, landed_calc, freight_rates.container_type, FCL/LCL kuralı) TAHMİN olarak kalır.
--
-- Bu dosya yeniden çalıştırılabilir: tüm DROP'lar `if exists`, fonksiyonlar `create or replace`,
-- yayın üyeliği koşullu. Fonksiyon gövdeleri 20261206000002–4 sonrası CANLI tanımlardan
-- (pg_get_functiondef) alınıp yalnız konteyner kısımları çıkarıldı; imzalar değişmedi.

-- ───────────────────────── 1) Realtime yayını ─────────────────────────
do $$
begin
  if exists (select 1 from pg_publication_tables
              where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'shared_containers') then
    alter publication supabase_realtime drop table public.shared_containers;
  end if;
end $$;

-- ───────────────────────── 2) container_closing bildirimleri ─────────────────────────
-- notifications.kind serbest metin (enum/check yok) → yalnız satırlar silinir.
delete from public.notifications where kind = 'container_closing';
drop index if exists public.notifications_container_closing;

-- ───────────────────────── 3) Konteynere dokunan fonksiyonlar (konteynersiz yeni gövde) ─────────────────────────
-- Tablolar düşmeden ÖNCE yeniden tanımlanır (plpgsql gövdeleri derleme anında bağlanmaz ama
-- sıra okunurluk için böyle).

-- advance_order: iptalde konteyner kilidi + pay bırakma + orders.container_id sıfırlama kalktı.
create or replace function public.advance_order(p_order uuid, p_status public.order_status, p_note text default ''::text,
                                                p_attachment_path text default null::text, p_vessel text default null::text,
                                                p_bl_number text default null::text)
 returns void
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_order public.orders := private.require_order(p_order);   -- sipariş satırı kilitli
  v_side  text := case when public.current_company_id() = v_order.supplier_company_id then 'supplier' else 'buyer' end;
  v_ok    boolean;
begin
  v_ok := case
    when p_status = 'cancelled' then
      v_order.status in ('confirmed', 'proforma_sent', 'payment_reported', 'payment_confirmed', 'in_production', 'ready_to_ship')
    when v_side = 'supplier' then
      (v_order.status, p_status) in (('confirmed', 'proforma_sent'), ('payment_confirmed', 'in_production'),
                                     ('in_production', 'ready_to_ship'), ('ready_to_ship', 'shipped'),
                                     ('shipped', 'in_customs'))
    else
      (v_order.status, p_status) in (('shipped', 'delivered'), ('in_customs', 'delivered'))
  end;
  if not coalesce(v_ok, false) then
    raise exception 'invalid_transition' using errcode = 'P0001',
      detail = v_order.status::text || '->' || coalesce(p_status::text, 'null');
  end if;
  if p_attachment_path is not null
     and (left(p_attachment_path, 37) <> p_order::text || '/' or p_attachment_path like '%..%') then
    raise exception 'invalid_attachment' using errcode = '22023';
  end if;

  update public.orders
     set status    = p_status,
         vessel    = coalesce(nullif(trim(p_vessel), ''), vessel),
         bl_number = coalesce(nullif(trim(p_bl_number), ''), bl_number)
   where id = p_order;

  insert into public.order_events (order_id, status, note, attachment_path, actor_id)
  values (p_order, p_status, coalesce(p_note, ''), p_attachment_path, auth.uid());

  perform private.system_message(v_order.conversation_id, 'order_status:' || p_status::text, v_order.quote_id);
end $function$;

-- admin_overview: 'open_containers' alanı kalktı.
create or replace function public.admin_overview()
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
begin
  if not public.is_admin() then
    raise exception 'not_admin' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'companies', (
      select jsonb_build_object(
        'total', count(*),
        'by_kind', jsonb_build_object(
          'supplier', count(*) filter (where kind = 'supplier'),
          'buyer',    count(*) filter (where kind = 'buyer')),
        'by_verification', jsonb_build_object(
          'none',     count(*) filter (where verification = 'none'),
          'pending',  count(*) filter (where verification = 'pending'),
          'verified', count(*) filter (where verification = 'verified'),
          'rejected', count(*) filter (where verification = 'rejected')),
        'supplier_by_verification', jsonb_build_object(
          'none',     count(*) filter (where kind = 'supplier' and verification = 'none'),
          'pending',  count(*) filter (where kind = 'supplier' and verification = 'pending'),
          'verified', count(*) filter (where kind = 'supplier' and verification = 'verified'),
          'rejected', count(*) filter (where kind = 'supplier' and verification = 'rejected')),
        'buyer_by_verification', jsonb_build_object(
          'none',     count(*) filter (where kind = 'buyer' and verification = 'none'),
          'pending',  count(*) filter (where kind = 'buyer' and verification = 'pending'),
          'verified', count(*) filter (where kind = 'buyer' and verification = 'verified'),
          'rejected', count(*) filter (where kind = 'buyer' and verification = 'rejected')))
        from public.companies),
    'active_products', (select count(*) from public.products where status = 'active'),
    'open_rfqs',       (select count(*) from public.rfqs where status = 'open' and expires_at > now()),
    'orders', (
      select jsonb_build_object('total', (select count(*) from public.orders)) ||
             coalesce(jsonb_object_agg(s.status, s.n), '{}'::jsonb)
        from (select o.status::text as status, count(*) as n from public.orders o group by o.status) s),
    'generated_at', now()
  );
end $function$;

-- run_maintenance: konteyner kapatma ve container_closing üretimi kalktı;
-- dönüşten 'containers_closed' ve 'container_notices' alanları çıktı.
create or replace function public.run_maintenance()
 returns jsonb
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_quotes int; v_rfqs int; v_events int; v_orphans int;
  v_today date := private.business_today();
begin
  update public.quotes set status = 'expired' where status = 'sent' and valid_until < v_today;
  get diagnostics v_quotes = row_count;

  update public.rfqs set status = 'expired' where status = 'open' and expires_at <= now();
  get diagnostics v_rfqs = row_count;

  delete from private.rate_events where created_at < now() - interval '2 days';
  get diagnostics v_events = row_count;

  v_orphans := private.purge_catalog_orphans(interval '24 hours', 1000);

  -- catalog_orphans_purged yalnız silme olduysa yazılır (önceki dönüş biçimi korunur).
  return jsonb_build_object('quotes_expired', v_quotes, 'rfqs_expired', v_rfqs,
                            'rate_events_purged', v_events)
         || case when v_orphans > 0 then jsonb_build_object('catalog_orphans_purged', v_orphans) else '{}'::jsonb end;
end $function$;

-- notifications_enrich: container_id dalı (container_code, code, origin_port, dest_port,
-- cutoff_date, days_to_cutoff, my_reserved_cbm) kalktı.
create or replace function private.notifications_enrich()
 returns trigger
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  p        jsonb := coalesce(new.payload, '{}'::jsonb);
  e        jsonb := '{}'::jsonb;
  v_me     uuid;          -- bildirim alıcısının şirketi
  v_buyer  uuid;
  v_sup    uuid;
  r        record;
begin
  select c.id into v_me from public.companies c where c.owner_id = new.user_id;

  if p ? 'order_id' then
    select o.* into r from public.orders o where o.id = (p ->> 'order_id')::uuid;
    if found then
      e := e || jsonb_build_object('order_number', r.number, 'number', r.number,
                                   'conversation_id', r.conversation_id, 'quote_id', r.quote_id,
                                   'status', r.status, 'total_usd', r.total_usd, 'paid_usd', r.paid_usd);
      v_buyer := r.buyer_company_id; v_sup := r.supplier_company_id;
    end if;
  end if;

  if p ? 'quote_id' and nullif(p ->> 'quote_id', '') is not null then
    select q.*, rf.title as rfq_title into r
      from public.quotes q left join public.rfqs rf on rf.id = q.rfq_id
     where q.id = (p ->> 'quote_id')::uuid;
    if found then
      e := jsonb_build_object('conversation_id', r.conversation_id, 'quote_status', r.status,
                              'total_usd', r.total_usd, 'rfq_id', r.rfq_id, 'rfq_title', r.rfq_title) || e;
      v_buyer := coalesce(v_buyer, r.buyer_company_id); v_sup := coalesce(v_sup, r.supplier_company_id);
    end if;
  end if;

  if v_buyer is not null then
    select c.id, c.name into r from public.companies c
     where c.id = case when v_me = v_buyer then v_sup else v_buyer end;
    e := e || jsonb_build_object('counterparty_company_id', r.id, 'counterparty_name', r.name);
  end if;

  new.payload := e || p;   -- üretenin yazdığı anahtarlar önceliklidir
  return new;
end $function$;

-- ───────────────────────── 4) RPC'ler, görünüm, tetikleyici, tablolar ─────────────────────────
drop function if exists public.reserve_container_slot(uuid, numeric, uuid);
drop function if exists public.cancel_container_slot(uuid);

drop view if exists public.container_board;

-- container_slots_reserved tetikleyicisi, container_slots_* dizinleri ve RLS politikaları tabloyla düşer.
drop table if exists public.container_slots;
drop function if exists private.container_reserved();

drop index if exists public.orders_container;
alter table public.orders drop column if exists container_id;   -- orders_container_id_fkey ile birlikte

-- shared_containers_* politikaları, code/pkey dizinleri tabloyla düşer.
drop table if exists public.shared_containers;

-- Yalnız bu tablolarda kullanılan enum tipleri.
drop type if exists public.slot_status;
drop type if exists public.container_status;
