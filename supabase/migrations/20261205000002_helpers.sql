-- Trato · yardımcılar.
-- Çekirdek şema pg_trgm/unaccent'i public'e kurmuştu; public şeması PostgREST ile dışa
-- açık olduğu için eklentileri `extensions` şemasına taşıyoruz (Supabase önerisi).

alter extension pg_trgm  set schema extensions;
alter extension unaccent set schema extensions;

-- İç işlevler (tetikleyiciler, hesap) dışa açık olmayan `private` şemasında durur.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to anon, authenticated, service_role;

-- Yeni işlevler varsayılan olarak kimseye açılmasın; erişim her işlev için ayrıca verilir.
alter default privileges for role postgres revoke execute on functions from public;
alter default privileges for role postgres in schema public revoke execute on functions from anon, authenticated;
alter default privileges for role postgres in schema private revoke execute on functions from anon, authenticated;

-- ───────────────────────── Genel yardımcılar ─────────────────────────

-- Çok dilli jsonb alanından metin: istenen dil → es → en → tr.
create or replace function public.l10n(p_value jsonb, p_lang text default 'es')
returns text
language sql immutable parallel safe
set search_path = ''
as $$
  select coalesce(
    nullif(p_value ->> p_lang, ''),
    nullif(p_value ->> 'es', ''),
    nullif(p_value ->> 'en', ''),
    nullif(p_value ->> 'tr', ''),
    '')
$$;

-- Arama için katlama: aksan/Türkçe harf kaldır, küçült.
create or replace function private.fold(p_text text)
returns text
language sql stable parallel safe
set search_path = ''
as $$
  select lower(extensions.unaccent('extensions.unaccent'::regdictionary, coalesce(p_text, '')))
$$;

create or replace function private.slugify(p_text text)
returns text
language sql stable
set search_path = ''
as $$
  select nullif(trim(both '-' from regexp_replace(private.fold(p_text), '[^a-z0-9]+', '-', 'g')), '')
$$;

-- ───────────────────────── Geçerli kullanıcı ─────────────────────────
-- security definer: RLS politikalarında özyinelemesiz kullanılır.

create or replace function public.current_company_id()
returns uuid
language sql stable security definer
set search_path = ''
as $$
  select c.id from public.companies c where c.owner_id = (select auth.uid())
$$;

create or replace function public.current_company_kind()
returns public.company_kind
language sql stable security definer
set search_path = ''
as $$
  select c.kind from public.companies c where c.owner_id = (select auth.uid())
$$;

create or replace function public.current_account_role()
returns public.account_role
language sql stable security definer
set search_path = ''
as $$
  select p.role from public.profiles p where p.id = (select auth.uid())
$$;

create or replace function public.is_admin()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select coalesce((select p.role = 'admin' from public.profiles p where p.id = (select auth.uid())), false)
$$;

-- Şirket sahibi (bildirimler için).
create or replace function private.company_owner(p_company uuid)
returns uuid
language sql stable security definer
set search_path = ''
as $$
  select c.owner_id from public.companies c where c.id = p_company
$$;

-- Geçerli kullanıcı bu konuşmanın tarafı mı?
create or replace function private.is_conversation_participant(p_conversation uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.conversations c
    where c.id = p_conversation
      and (select public.current_company_id()) in (c.buyer_company_id, c.supplier_company_id)
  )
$$;

-- Depolama yolları metin olduğu için metin sürümleri (geçersiz uuid hata vermesin).
create or replace function private.is_conversation_participant_text(p_conversation text)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.conversations c
    where c.id::text = p_conversation
      and (select public.current_company_id()) in (c.buyer_company_id, c.supplier_company_id)
  )
$$;

create or replace function private.is_order_participant_text(p_order text)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.orders o
    where o.id::text = p_order
      and (select public.current_company_id()) in (o.buyer_company_id, o.supplier_company_id)
  )
$$;

-- Geçerli tedarikçi, bu alıcı şirketle ortak bir konuşmaya sahip mi?
create or replace function private.is_counterpart_of(p_company uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.conversations c
    where (c.buyer_company_id = p_company and c.supplier_company_id = (select public.current_company_id()))
       or (c.supplier_company_id = p_company and c.buyer_company_id = (select public.current_company_id()))
  )
$$;

-- Profil (kişi) karşı tarafa görünür mü? (sohbette ad/WhatsApp gösterimi için)
create or replace function private.is_counterpart_profile(p_profile uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.companies co
    where co.owner_id = p_profile and private.is_counterpart_of(co.id)
  )
$$;

-- Sipariş numarası dizisi: TRT-YY-000001
create sequence if not exists public.order_number_seq;
