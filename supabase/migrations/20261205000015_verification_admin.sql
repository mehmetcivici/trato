-- Trato · dalga 4: doğrulama isteği, admin kuyruğu/özeti, tam bildirim yükleri.
-- Canlı veritabanına `supabase migration up --local` ile uygulanır (reset yok).

-- ───────────────────────── Doğrulama isteği ─────────────────────────

alter table public.companies       add column verification_requested_at timestamptz;
alter table public.company_private add column verification_request_note text;  -- şirketin notu (admin notu: verification_note)

-- Sahip kendi isteğinin notunu okuyabilir (company_private select politikası zaten sahibe açık);
-- yazma yalnız request_verification ile.

create or replace function public.request_verification(p_note text default null)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_me   public.companies := private.require_company();
  v_priv public.company_private;
begin
  if v_me.verification in ('pending', 'verified') then
    raise exception 'already_requested' using errcode = 'P0001', detail = v_me.verification::text;
  end if;
  select * into v_priv from public.company_private where company_id = v_me.id;
  if coalesce(trim(v_priv.legal_name), '') = '' or coalesce(trim(v_priv.tax_id), '') = '' then
    raise exception 'missing_company_details' using errcode = 'P0001';
  end if;
  if char_length(coalesce(p_note, '')) > 2000 then
    raise exception 'body_too_long' using errcode = '22023';
  end if;
  update public.companies
     set verification = 'pending', verification_requested_at = now(), verified_at = null
   where id = v_me.id;
  update public.company_private
     set verification_request_note = nullif(trim(p_note), '')
   where company_id = v_me.id;
end $$;

revoke execute on function public.request_verification(text) from public, anon;
grant execute on function public.request_verification(text) to authenticated, service_role;

-- admin_set_verification: aynı imza; sonuç şirket sahibine 'verification_result' bildirimi.
create or replace function public.admin_set_verification(
  p_company uuid,
  p_status  public.verification_status,
  p_note    text default null
)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_owner uuid;
  v_name  text;
begin
  if not public.is_admin() then
    raise exception 'not_admin' using errcode = '42501';
  end if;
  update public.companies
     set verification = p_status,
         verified_at  = case when p_status = 'verified' then now() else null end
   where id = p_company
  returning owner_id, name into v_owner, v_name;
  if not found then
    raise exception 'company_not_found' using errcode = 'P0002';
  end if;
  if p_note is not null then
    update public.company_private set verification_note = p_note where company_id = p_company;
  end if;
  insert into public.notifications (user_id, kind, payload)
  values (v_owner, 'verification_result',
          jsonb_build_object('company_id', p_company, 'company_name', v_name,
                             'status', p_status, 'note', p_note));
end $$;

revoke execute on function public.admin_set_verification(uuid, public.verification_status, text) from public, anon;
grant execute on function public.admin_set_verification(uuid, public.verification_status, text) to authenticated, service_role;

-- ───────────────────────── admin_verification_queue ─────────────────────────
-- Definer görünüm (auth.users ve company_private'a erişir); satırlar yalnız is_admin() true
-- iken döner. security_barrier: kullanıcı süzgeçleri admin süzgecinden önce çalışamaz.
-- Tüm şirketler listelenir; kuyruk için: ?verification=eq.pending&order=verification_requested_at

create or replace view public.admin_verification_queue
with (security_barrier = true)
as
select c.id, c.kind, c.name, c.slug, c.country, c.region, c.city, c.about, c.logo_path, c.website,
       c.founded_year, c.employees_range, c.export_since, c.certifications, c.main_port,
       c.verification, c.verified_at, c.verification_requested_at, c.created_at,
       cp.legal_name, cp.tax_id, cp.address,
       cp.verification_request_note, cp.verification_note as admin_note,
       (select count(*) from public.products p where p.company_id = c.id)::int as product_count,
       (select count(*) from public.products p where p.company_id = c.id and p.status = 'active')::int as active_product_count,
       u.email as owner_email,
       pr.full_name as owner_name,
       pr.phone as owner_phone
  from public.companies c
  left join public.company_private cp on cp.company_id = c.id
  left join public.profiles pr on pr.id = c.owner_id
  left join auth.users u on u.id = c.owner_id
 where (select public.is_admin());

revoke all on public.admin_verification_queue from anon, authenticated;
grant select on public.admin_verification_queue to authenticated, service_role;

-- ───────────────────────── admin_overview ─────────────────────────

create or replace function public.admin_overview()
returns jsonb
language plpgsql stable security definer
set search_path = ''
as $$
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
    'open_containers', (select count(*) from public.shared_containers where status = 'open'),
    'generated_at', now()
  );
end $$;

revoke execute on function public.admin_overview() from public, anon;
grant execute on function public.admin_overview() to authenticated, service_role;

-- ───────────────────────── Bildirim yüklerini tamamlama ─────────────────────────
-- Tek yer: notifications BEFORE INSERT. Üreten tetikleyici/RPC ne yazarsa yazsın, yükte
-- hedefe gitmek için gereken kimlikler eksikse buradan tamamlanır (üretenin yazdığı anahtar
-- korunur). Karşı taraf, bildirimin ALICISINA göre belirlenir.
--   quote_id  → conversation_id, quote_status, total_usd, rfq_id, rfq_title
--   order_id  → order_number (+ eski 'number'), conversation_id, quote_id, status, total_usd, paid_usd
--   her ikisi → counterparty_company_id, counterparty_name
--   container_id → container_code (+ 'code'), origin_port, dest_port, cutoff_date, days_to_cutoff, my_reserved_cbm

create or replace function private.notifications_enrich()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  p        jsonb := coalesce(new.payload, '{}'::jsonb);
  e        jsonb := '{}'::jsonb;
  v_me     uuid;          -- alıcının şirketi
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

  if p ? 'container_id' then
    select sc.* into r from public.shared_containers sc where sc.id = (p ->> 'container_id')::uuid;
    if found then
      e := e || jsonb_build_object('container_code', r.code, 'code', r.code,
                                   'origin_port', r.origin_port, 'dest_port', r.dest_port,
                                   'cutoff_date', r.cutoff_date, 'days_to_cutoff', r.cutoff_date - current_date,
                                   'my_reserved_cbm', (select coalesce(sum(s.cbm), 0) from public.container_slots s
                                                        where s.container_id = r.id and s.status <> 'cancelled'
                                                          and s.buyer_company_id = v_me));
    end if;
  end if;

  new.payload := e || p;   -- üretenin yazdığı anahtarlar önceliklidir
  return new;
end $$;

create trigger notifications_enrich
  before insert on public.notifications
  for each row execute function private.notifications_enrich();
