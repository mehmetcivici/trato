-- Trato · RPC: kayıt tamamlama, konuşma, mesaj, admin doğrulaması.
-- Hepsi security definer + search_path = ''. Girişte kimlik/rol/taraf denetimi yapılır.
-- Hata iletisi (SQLERRM) makine kodudur; istemciler çevirir. Bkz. docs/status/backend.md.

-- Ortak giriş denetimi: oturum + şirket. Rolü döndürür.
create or replace function private.require_company(p_kind public.company_kind default null)
returns public.companies
language plpgsql stable security definer
set search_path = ''
as $$
declare
  v_company public.companies;
begin
  if auth.uid() is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  select * into v_company from public.companies where owner_id = auth.uid();
  if not found then
    raise exception 'not_onboarded' using errcode = '42501';
  end if;
  if p_kind is not null and v_company.kind <> p_kind then
    raise exception '%', case p_kind when 'buyer' then 'not_buyer' else 'not_supplier' end
      using errcode = '42501';
  end if;
  return v_company;
end $$;

-- ───────────────────────── complete_onboarding ─────────────────────────

create or replace function public.complete_onboarding(
  p_role         text,
  p_full_name    text,
  p_company_name text,
  p_region       text default null,
  p_city         text default null,
  p_phone        text default null,
  p_locale       text default 'es'
)
returns uuid
language plpgsql security definer
set search_path = ''
as $$
declare
  v_uid     uuid := auth.uid();
  v_profile public.profiles;
  v_company uuid;
  v_kind    public.company_kind;
  v_slug    text;
  v_locale  text := coalesce(nullif(p_locale, ''), case p_role when 'supplier' then 'tr' else 'es' end);
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if p_role is null or p_role not in ('buyer', 'supplier') then
    raise exception 'invalid_role' using errcode = '22023';
  end if;
  if v_locale not in ('es', 'tr', 'en') then
    raise exception 'invalid_locale' using errcode = '22023';
  end if;
  if char_length(coalesce(trim(p_company_name), '')) not between 2 and 120 then
    raise exception 'invalid_company_name' using errcode = '22023';
  end if;
  v_kind := p_role::public.company_kind;

  select * into v_profile from public.profiles where id = v_uid for update;
  if found then
    -- Tekrar çağrı güvenli: aynı rolle tamamlanmışsa mevcut şirketi döndür.
    select c.id into v_company from public.companies c where c.owner_id = v_uid;
    if v_profile.role::text = p_role and v_company is not null then
      return v_company;
    end if;
    if v_profile.role::text <> p_role then
      raise exception 'already_onboarded' using errcode = 'P0001';
    end if;
  else
    insert into public.profiles (id, role, full_name, phone, whatsapp, locale)
    values (v_uid, p_role::public.account_role, coalesce(trim(p_full_name), ''), nullif(trim(p_phone), ''),
            nullif(trim(p_phone), ''), v_locale);
  end if;

  v_slug := coalesce(private.slugify(p_company_name), 'empresa');
  if exists (select 1 from public.companies where slug = v_slug) then
    v_slug := v_slug || '-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 6);
  end if;

  insert into public.companies (owner_id, kind, name, slug, country, region, city, main_port)
  values (v_uid, v_kind, trim(p_company_name), v_slug,
          case v_kind when 'supplier' then 'TR' else 'VE' end,
          nullif(trim(p_region), ''), nullif(trim(p_city), ''),
          case v_kind when 'supplier' then 'TRMER' else 'VELAG' end)
  returning id into v_company;

  insert into public.company_private (company_id) values (v_company);
  return v_company;
end $$;

-- ───────────────────────── admin_set_verification (ek) ─────────────────────────

create or replace function public.admin_set_verification(
  p_company uuid,
  p_status  public.verification_status,
  p_note    text default null
)
returns void
language plpgsql security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'not_admin' using errcode = '42501';
  end if;
  update public.companies
     set verification = p_status,
         verified_at  = case when p_status = 'verified' then now() else null end
   where id = p_company;
  if not found then
    raise exception 'company_not_found' using errcode = 'P0002';
  end if;
  if p_note is not null then
    update public.company_private set verification_note = p_note where company_id = p_company;
  end if;
end $$;

-- ───────────────────────── Konuşma açma ─────────────────────────

create or replace function public.start_conversation(p_supplier_company uuid)
returns uuid
language plpgsql security definer
set search_path = ''
as $$
declare
  v_me public.companies := private.require_company('buyer');
  v_id uuid;
begin
  if not exists (select 1 from public.companies where id = p_supplier_company and kind = 'supplier') then
    raise exception 'supplier_not_found' using errcode = 'P0002';
  end if;
  insert into public.conversations (buyer_company_id, supplier_company_id)
  values (v_me.id, p_supplier_company)
  on conflict (buyer_company_id, supplier_company_id) do nothing
  returning id into v_id;
  if v_id is null then
    select id into v_id from public.conversations
     where buyer_company_id = v_me.id and supplier_company_id = p_supplier_company;
  end if;
  return v_id;
end $$;

-- Tedarikçi alıcıya yalnız açık bir talep üzerinden ulaşır.
create or replace function public.start_conversation_from_rfq(p_rfq uuid)
returns uuid
language plpgsql security definer
set search_path = ''
as $$
declare
  v_me  public.companies := private.require_company('supplier');
  v_rfq public.rfqs;
  v_id  uuid;
begin
  select * into v_rfq from public.rfqs where id = p_rfq;
  if not found then
    raise exception 'rfq_not_found' using errcode = 'P0002';
  end if;
  if v_rfq.status <> 'open' or v_rfq.expires_at <= now() then
    raise exception 'rfq_closed' using errcode = 'P0001';
  end if;
  insert into public.conversations (buyer_company_id, supplier_company_id)
  values (v_rfq.buyer_company_id, v_me.id)
  on conflict (buyer_company_id, supplier_company_id) do nothing
  returning id into v_id;
  if v_id is null then
    select id into v_id from public.conversations
     where buyer_company_id = v_rfq.buyer_company_id and supplier_company_id = v_me.id;
  end if;
  return v_id;
end $$;

-- ───────────────────────── Mesaj ─────────────────────────

create or replace function private.require_participant(p_conversation uuid)
returns public.conversations
language plpgsql stable security definer
set search_path = ''
as $$
declare
  v_me   public.companies := private.require_company();
  v_conv public.conversations;
begin
  select * into v_conv from public.conversations where id = p_conversation;
  if not found or v_me.id not in (v_conv.buyer_company_id, v_conv.supplier_company_id) then
    raise exception 'not_participant' using errcode = '42501';
  end if;
  return v_conv;
end $$;

create or replace function public.send_message(
  p_conversation    uuid,
  p_body            text,
  p_lang            text,
  p_client_id       uuid,
  p_kind            public.message_kind default 'text',
  p_product         uuid  default null,
  p_rfq             uuid  default null,
  p_attachment_path text  default null,
  p_attachment_meta jsonb default null
)
returns public.messages
language plpgsql security definer
set search_path = ''
as $$
declare
  v_conv   public.conversations := private.require_participant(p_conversation);
  v_kind   public.message_kind := coalesce(p_kind, 'text');
  v_body   text := coalesce(p_body, '');
  v_lang   text;
  v_client uuid := coalesce(p_client_id, gen_random_uuid());
  v_msg    public.messages;
begin
  -- Tekrar gönderim: aynı client_id → mevcut satır (denetimlerden önce; kuyruk güvenli olsun).
  select * into v_msg from public.messages
   where conversation_id = p_conversation and client_id = v_client;
  if found then
    return v_msg;
  end if;

  if v_kind in ('quote', 'system') then
    raise exception 'invalid_kind' using errcode = '22023';
  end if;
  if char_length(v_body) > 4000 then
    raise exception 'body_too_long' using errcode = '22023';
  end if;
  if v_kind in ('image', 'file') and p_attachment_path is null then
    raise exception 'invalid_attachment' using errcode = '22023';
  end if;
  if p_attachment_path is not null
     and (left(p_attachment_path, 37) <> p_conversation::text || '/' or p_attachment_path like '%..%') then
    raise exception 'invalid_attachment' using errcode = '22023';
  end if;
  if v_kind = 'product' and p_product is null then
    raise exception 'product_not_found' using errcode = 'P0002';
  end if;
  if p_product is not null and not exists (
       select 1 from public.products p
        where p.id = p_product
          and (p.status = 'active' or p.company_id = v_conv.supplier_company_id)) then
    raise exception 'product_not_found' using errcode = 'P0002';
  end if;
  if v_kind = 'rfq' and p_rfq is null then
    raise exception 'rfq_not_found' using errcode = 'P0002';
  end if;
  if p_rfq is not null and not exists (
       select 1 from public.rfqs r where r.id = p_rfq and r.buyer_company_id = v_conv.buyer_company_id) then
    raise exception 'rfq_not_found' using errcode = 'P0002';
  end if;
  if v_kind = 'text' and trim(v_body) = '' then
    raise exception 'empty_message' using errcode = '22023';
  end if;

  v_lang := coalesce(nullif(p_lang, ''), (select locale from public.profiles where id = auth.uid()), 'es');
  if v_lang not in ('es', 'tr', 'en') then
    raise exception 'invalid_locale' using errcode = '22023';
  end if;

  insert into public.messages (conversation_id, sender_id, kind, body, lang, attachment_path,
                               attachment_meta, product_id, rfq_id, client_id)
  values (p_conversation, auth.uid(), v_kind, v_body, v_lang, p_attachment_path,
          p_attachment_meta, p_product, p_rfq, v_client)
  on conflict (conversation_id, client_id) do nothing
  returning * into v_msg;

  if v_msg.id is null then  -- eşzamanlı aynı client_id
    select * into v_msg from public.messages
     where conversation_id = p_conversation and client_id = v_client;
  end if;
  return v_msg;
end $$;

create or replace function public.mark_conversation_read(p_conversation uuid)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_conv public.conversations := private.require_participant(p_conversation);
  v_me   uuid := public.current_company_id();
begin
  if v_me = v_conv.buyer_company_id then
    update public.conversations set buyer_unread = 0, buyer_last_read_at = now() where id = p_conversation;
  else
    update public.conversations set supplier_unread = 0, supplier_last_read_at = now() where id = p_conversation;
  end if;
end $$;

-- Sistem mesajı (yalnız iç kullanım).
create or replace function private.system_message(
  p_conversation uuid, p_event text, p_quote uuid default null, p_body text default ''
)
returns void
language sql security definer
set search_path = ''
as $$
  insert into public.messages (conversation_id, sender_id, kind, body, system_event, quote_id)
  values (p_conversation, null, 'system', coalesce(p_body, ''), p_event, p_quote);
$$;
