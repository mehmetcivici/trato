-- Trato · hız sınırı, zamanlanmış bakım, oturum bağlamı (my_context).

-- ───────────────────────── Hız sınırı ─────────────────────────
-- Kullanıcı başına kayan pencere. Kilitsiz: olay satırı ekle + son pencereyi say.
-- (Sınırda iki eşzamanlı istek birlikte geçebilir; kötüye kullanımı kesmek için yeterli.)
-- auth.uid() yoksa (service role, tohum yükleyici) sınır uygulanmaz.
--   send_message 30/dk · konuşma açma (iki RPC ortak) 20/saat · send_quote 30/saat · rfq 10/gün
-- Aşımda: 'rate_limited' (P0001), detail = eylem, hint = pencere (sn).

create table private.rate_events (
  user_id    uuid not null,
  action     text not null,
  created_at timestamptz not null default now()
);
create index rate_events_lookup on private.rate_events (user_id, action, created_at desc);
alter table private.rate_events enable row level security;
revoke all on table private.rate_events from public, anon, authenticated;

create or replace function private.rate_limit(p_action text, p_max int, p_window interval)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_n   int;
begin
  if v_uid is null then
    return;
  end if;
  select count(*) into v_n
    from private.rate_events
   where user_id = v_uid and action = p_action and created_at > now() - p_window;
  if v_n >= p_max then
    raise exception 'rate_limited' using errcode = 'P0001', detail = p_action,
      hint = extract(epoch from p_window)::int::text;
  end if;
  insert into private.rate_events (user_id, action) values (v_uid, p_action);
end $$;

-- Mesaj: yalnız kullanıcının yazdığı mesajlar (sistem ve teklif kartı hariç). Tekrar
-- gönderimde (aynı client_id) send_message satır eklemediği için sayılmaz.
create or replace function private.messages_rate_limit()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  if new.sender_id is not null and new.kind not in ('system', 'quote') then
    perform private.rate_limit('send_message', 30, interval '1 minute');
  end if;
  return new;
end $$;
create trigger messages_rate_limit before insert on public.messages
  for each row execute function private.messages_rate_limit();

create or replace function private.quotes_rate_limit()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  perform private.rate_limit('send_quote', 30, interval '1 hour');
  return new;
end $$;
create trigger quotes_rate_limit before insert on public.quotes
  for each row execute function private.quotes_rate_limit();

create or replace function private.rfqs_rate_limit()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  perform private.rate_limit('rfq_insert', 10, interval '1 day');
  return new;
end $$;
create trigger rfqs_rate_limit before insert on public.rfqs
  for each row execute function private.rfqs_rate_limit();

-- Konuşma: yalnız YENİ konuşma açılırken sayılır (mevcut konuşmayı döndürmek serbest).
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
  select id into v_id from public.conversations
   where buyer_company_id = v_me.id and supplier_company_id = p_supplier_company;
  if v_id is not null then
    return v_id;
  end if;
  perform private.rate_limit('start_conversation', 20, interval '1 hour');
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
  select id into v_id from public.conversations
   where buyer_company_id = v_rfq.buyer_company_id and supplier_company_id = v_me.id;
  if v_id is not null then
    return v_id;
  end if;
  perform private.rate_limit('start_conversation', 20, interval '1 hour');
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

revoke execute on function public.start_conversation(uuid), public.start_conversation_from_rfq(uuid) from public, anon;
grant execute on function public.start_conversation(uuid), public.start_conversation_from_rfq(uuid) to authenticated, service_role;

-- ───────────────────────── Bakım ─────────────────────────
-- İdempotent: tekrar çalıştırmak yeni bir şey üretmez.
--   süresi geçen teklif → expired · süresi geçen talep → expired
--   kesim günü geçmiş açık konteyner → closed
--   kesime ≤3 gün kalan açık konteynerdeki her alıcıya, konteyner başına BİR KEZ container_closing
--   2 günden eski hız sınırı olayları silinir

create or replace function public.run_maintenance()
returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  v_quotes int; v_rfqs int; v_closed int; v_notes int; v_events int;
begin
  update public.quotes set status = 'expired' where status = 'sent' and valid_until < current_date;
  get diagnostics v_quotes = row_count;

  update public.rfqs set status = 'expired' where status = 'open' and expires_at <= now();
  get diagnostics v_rfqs = row_count;

  update public.shared_containers set status = 'closed' where status = 'open' and cutoff_date < current_date;
  get diagnostics v_closed = row_count;

  insert into public.notifications (user_id, kind, payload)
  select distinct co.owner_id, 'container_closing',
         jsonb_build_object('container_id', sc.id, 'code', sc.code, 'cutoff_date', sc.cutoff_date)
    from public.shared_containers sc
    join public.container_slots s on s.container_id = sc.id and s.status <> 'cancelled'
    join public.companies co on co.id = s.buyer_company_id
   where sc.status = 'open' and sc.cutoff_date between current_date and current_date + 3
     and not exists (select 1 from public.notifications n
                      where n.user_id = co.owner_id and n.kind = 'container_closing'
                        and n.payload ->> 'container_id' = sc.id::text);
  get diagnostics v_notes = row_count;

  delete from private.rate_events where created_at < now() - interval '2 days';
  get diagnostics v_events = row_count;

  return jsonb_build_object('quotes_expired', v_quotes, 'rfqs_expired', v_rfqs,
                            'containers_closed', v_closed, 'container_notices', v_notes,
                            'rate_events_purged', v_events);
end $$;

revoke execute on function public.run_maintenance() from public, anon, authenticated;
grant execute on function public.run_maintenance() to service_role;

-- pg_cron: her 10 dakikada bir. cron.schedule aynı adla tekrar çağrılınca işi günceller.
create extension if not exists pg_cron;
select cron.schedule('trato-maintenance', '*/10 * * * *', 'select public.run_maintenance()');

-- ───────────────────────── my_context ─────────────────────────
-- İstemci her açılışta çağırır:
--   {email, profile: profiles satırı | null, company: companies satırı | null,
--    unread_messages: int, unread_notifications: int}
-- Oturum yoksa: email/profile/company null, sayaçlar 0. profile null → kayıt tamamlama ekranı.

create or replace function public.my_context()
returns jsonb
language plpgsql stable security definer
set search_path = ''
as $$
declare
  v_uid     uuid := auth.uid();
  v_email   text;
  v_profile public.profiles;
  v_company public.companies;
begin
  if v_uid is null then
    return jsonb_build_object('email', null, 'profile', null, 'company', null,
                              'unread_messages', 0, 'unread_notifications', 0);
  end if;
  select u.email into v_email from auth.users u where u.id = v_uid;
  select * into v_profile from public.profiles where id = v_uid;
  if not found then
    return jsonb_build_object('email', v_email, 'profile', null, 'company', null,
                              'unread_messages', 0, 'unread_notifications', 0);
  end if;
  select * into v_company from public.companies where owner_id = v_uid;
  return jsonb_build_object(
    'email',   v_email,
    'profile', to_jsonb(v_profile),
    'company', case when v_company.id is null then null else to_jsonb(v_company) end,
    'unread_messages', coalesce((
      select sum(case when c.buyer_company_id = v_company.id then c.buyer_unread else c.supplier_unread end)
        from public.conversations c
       where v_company.id in (c.buyer_company_id, c.supplier_company_id)), 0)::int,
    'unread_notifications', (
      select count(*) from public.notifications n where n.user_id = v_uid and n.read_at is null)::int
  );
end $$;

revoke execute on function public.my_context() from public;
grant execute on function public.my_context() to anon, authenticated, service_role;

create index if not exists notifications_unread on public.notifications (user_id) where read_at is null;
