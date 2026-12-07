-- Trato · tetikleyiciler: türetilmiş alanlar, sayaçlar, bildirimler.
-- Tüm tetikleyici işlevleri security definer'dır (istemci doğrudan yazdığında da
-- sayaç tablolarına erişebilsinler) ve search_path boştur.

-- ───────────────────────── updated_at ─────────────────────────

create or replace function private.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end $$;

create trigger products_touch   before update on public.products   for each row execute function private.touch_updated_at();
create trigger orders_touch     before update on public.orders     for each row execute function private.touch_updated_at();
create trigger duty_rates_touch before update on public.duty_rates for each row execute function private.touch_updated_at();

-- ───────────────────────── Ürün arama vektörü ─────────────────────────

create or replace function private.products_search()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  new.search :=
       setweight(to_tsvector('simple', private.fold(concat_ws(' ', new.title ->> 'es', new.title ->> 'tr', new.title ->> 'en'))), 'A')
    || setweight(to_tsvector('simple', private.fold(concat_ws(' ', new.description ->> 'es', new.description ->> 'tr', new.description ->> 'en'))), 'B')
    || setweight(to_tsvector('simple', coalesce(new.hs_code, '')), 'C');
  return new;
end $$;

create trigger products_search
  before insert or update of title, description, hs_code on public.products
  for each row execute function private.products_search();

-- ───────────────────────── Teklif toplamları ─────────────────────────

create or replace function private.quote_items_totals()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  v_quote uuid := coalesce(new.quote_id, old.quote_id);
begin
  update public.quotes q
     set total_usd = coalesce(s.goods, 0) + q.freight_usd,
         total_cbm = coalesce(s.cbm, 0)
    from (select sum(round(i.qty * i.unit_price_usd, 2)) as goods, sum(i.cbm) as cbm
            from public.quote_items i where i.quote_id = v_quote) s
   where q.id = v_quote;
  if tg_op = 'UPDATE' and old.quote_id is distinct from new.quote_id then
    update public.quotes q
       set total_usd = coalesce((select sum(round(i.qty * i.unit_price_usd, 2)) from public.quote_items i where i.quote_id = old.quote_id), 0) + q.freight_usd,
           total_cbm = coalesce((select sum(i.cbm) from public.quote_items i where i.quote_id = old.quote_id), 0)
     where q.id = old.quote_id;
  end if;
  return null;
end $$;

create trigger quote_items_totals
  after insert or update or delete on public.quote_items
  for each row execute function private.quote_items_totals();

create or replace function private.quotes_freight_total()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  new.total_usd := coalesce((select sum(round(i.qty * i.unit_price_usd, 2)) from public.quote_items i where i.quote_id = new.id), 0)
                   + new.freight_usd;
  return new;
end $$;

create trigger quotes_freight_total
  before update of freight_usd on public.quotes
  for each row execute function private.quotes_freight_total();

-- ───────────────────────── RFQ teklif sayısı ─────────────────────────

create or replace function private.rfq_quote_count()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  v_rfq uuid;
begin
  foreach v_rfq in array array[case when tg_op <> 'INSERT' then old.rfq_id end,
                               case when tg_op <> 'DELETE' then new.rfq_id end]
  loop
    if v_rfq is not null then
      update public.rfqs r
         set quote_count = (select count(*) from public.quotes q
                             where q.rfq_id = v_rfq and q.status <> 'withdrawn')
       where r.id = v_rfq;
    end if;
  end loop;
  return null;
end $$;

create trigger quotes_rfq_count
  after insert or delete or update of status, rfq_id on public.quotes
  for each row execute function private.rfq_quote_count();

-- ───────────────────────── Sipariş numarası ─────────────────────────

create or replace function private.order_number()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  if new.number is null or new.number = '' then
    new.number := 'TRT-' || to_char(now(), 'YY') || '-' || lpad(nextval('public.order_number_seq')::text, 6, '0');
  end if;
  return new;
end $$;

create trigger orders_number
  before insert on public.orders
  for each row execute function private.order_number();

-- ───────────────────────── Konteyner doluluğu ─────────────────────────

create or replace function private.container_reserved()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  v_id uuid;
begin
  foreach v_id in array array[case when tg_op <> 'INSERT' then old.container_id end,
                              case when tg_op <> 'DELETE' then new.container_id end]
  loop
    if v_id is not null then
      update public.shared_containers sc
         set reserved_cbm = coalesce((select sum(s.cbm) from public.container_slots s
                                       where s.container_id = v_id and s.status <> 'cancelled'), 0)
       where sc.id = v_id;
    end if;
  end loop;
  return null;
end $$;

create trigger container_slots_reserved
  after insert or delete or update of cbm, status, container_id on public.container_slots
  for each row execute function private.container_reserved();

-- ───────────────────────── Şirket puanı ─────────────────────────

create or replace function private.company_rating()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  v_company uuid := coalesce(new.supplier_company_id, old.supplier_company_id);
begin
  update public.companies c
     set rating_avg   = s.avg,
         rating_count = s.cnt
    from (select round(avg(r.rating)::numeric, 2) as avg, count(*)::int as cnt
            from public.reviews r where r.supplier_company_id = v_company) s
   where c.id = v_company;
  return null;
end $$;

create trigger reviews_rating
  after insert or update or delete on public.reviews
  for each row execute function private.company_rating();

-- ───────────────────────── Yanıt süresi ─────────────────────────
-- Bir şirketin ortalama yanıt süresi (dk): karşı tarafın kesintisiz mesaj dizisinin ilk
-- mesajından, şirketin ilk yanıtına kadar geçen süre; son 180 gün, en fazla son 200 yanıt.

create or replace function private.recalc_response_minutes(p_company uuid)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_owner uuid := private.company_owner(p_company);
  v_avg int;
begin
  with msgs as (
    select m.conversation_id, m.created_at, (m.sender_id = v_owner) as mine
      from public.messages m
      join public.conversations c on c.id = m.conversation_id
     where p_company in (c.buyer_company_id, c.supplier_company_id)
       and m.sender_id is not null
       and m.created_at > now() - interval '180 days'
  ), flagged as (
    select *, case when lag(mine) over w is distinct from mine then 1 else 0 end as brk
      from msgs window w as (partition by conversation_id order by created_at)
  ), islands as (
    select *, sum(brk) over (partition by conversation_id order by created_at rows unbounded preceding) as island
      from flagged
  ), starts as (
    select conversation_id, island, bool_and(mine) as mine, min(created_at) as t0
      from islands group by conversation_id, island
  ), resp as (
    select extract(epoch from (b.t0 - a.t0)) / 60.0 as mins, b.t0
      from starts a
      join starts b on b.conversation_id = a.conversation_id and b.island = a.island + 1
     where not a.mine and b.mine
     order by b.t0 desc
     limit 200
  )
  select round(avg(mins))::int into v_avg from resp;

  update public.companies set avg_response_minutes = v_avg where id = p_company;
end $$;

-- ───────────────────────── Mesaj → konuşma ─────────────────────────

create or replace function private.messages_after_insert()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  v_conv   public.conversations;
  v_side   text;           -- 'buyer' | 'supplier' | 'system'
  v_prev_sender uuid;
  v_preview text;
  v_inc_buyer    boolean;
  v_inc_supplier boolean;
begin
  select * into v_conv from public.conversations where id = new.conversation_id for update;

  if new.sender_id is null then
    v_side := 'system';
  elsif new.sender_id = private.company_owner(v_conv.buyer_company_id) then
    v_side := 'buyer';
  elsif new.sender_id = private.company_owner(v_conv.supplier_company_id) then
    v_side := 'supplier';
  else
    v_side := 'system';
  end if;

  -- Sistem mesajını işlemi yapan taraf zaten biliyor: yalnız diğer tarafın sayacı artar.
  v_inc_buyer    := v_side = 'supplier'
                    or (v_side = 'system' and auth.uid() is distinct from private.company_owner(v_conv.buyer_company_id));
  v_inc_supplier := v_side = 'buyer'
                    or (v_side = 'system' and auth.uid() is distinct from private.company_owner(v_conv.supplier_company_id));

  v_preview := left(regexp_replace(coalesce(new.body, ''), '\s+', ' ', 'g'), 140);

  update public.conversations c set
    last_message_at      = case when c.last_message_at is null or new.created_at >= c.last_message_at then new.created_at else c.last_message_at end,
    last_message_preview = case when c.last_message_at is null or new.created_at >= c.last_message_at then v_preview else c.last_message_preview end,
    last_message_kind    = case when c.last_message_at is null or new.created_at >= c.last_message_at then new.kind else c.last_message_kind end,
    buyer_unread = c.buyer_unread
      + case when v_inc_buyer
              and (c.buyer_last_read_at is null or new.created_at > c.buyer_last_read_at) then 1 else 0 end,
    supplier_unread = c.supplier_unread
      + case when v_inc_supplier
              and (c.supplier_last_read_at is null or new.created_at > c.supplier_last_read_at) then 1 else 0 end,
    buyer_last_read_at    = case when v_side = 'buyer'    then greatest(coalesce(c.buyer_last_read_at, new.created_at), new.created_at) else c.buyer_last_read_at end,
    supplier_last_read_at = case when v_side = 'supplier' then greatest(coalesce(c.supplier_last_read_at, new.created_at), new.created_at) else c.supplier_last_read_at end
  where c.id = new.conversation_id;

  -- Yanıt süresi: önceki insan mesajı karşı taraftansa gönderen şirketin ortalamasını yenile.
  if v_side in ('buyer', 'supplier') then
    select m.sender_id into v_prev_sender
      from public.messages m
     where m.conversation_id = new.conversation_id
       and m.sender_id is not null
       and m.id <> new.id
       and m.created_at <= new.created_at
     order by m.created_at desc
     limit 1;
    if v_prev_sender is not null and v_prev_sender <> new.sender_id then
      perform private.recalc_response_minutes(
        case v_side when 'buyer' then v_conv.buyer_company_id else v_conv.supplier_company_id end);
    end if;
  end if;

  -- Teklif kartı mesajı → alıcıya bildirim.
  if new.kind = 'quote' and new.quote_id is not null then
    insert into public.notifications (user_id, kind, payload)
    select private.company_owner(q.buyer_company_id),
           case when q.rfq_id is null then 'quote_received' else 'rfq_quote' end,
           jsonb_build_object('quote_id', q.id, 'conversation_id', q.conversation_id,
                              'supplier_company_id', q.supplier_company_id,
                              'supplier_name', s.name, 'total_usd', q.total_usd, 'rfq_id', q.rfq_id)
      from public.quotes q join public.companies s on s.id = q.supplier_company_id
     where q.id = new.quote_id;
  end if;

  return null;
end $$;

create trigger messages_after_insert
  after insert on public.messages
  for each row execute function private.messages_after_insert();

-- ───────────────────────── Bildirimler ─────────────────────────

create or replace function private.quotes_notify()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  if new.status is distinct from old.status and new.status in ('accepted', 'declined') then
    insert into public.notifications (user_id, kind, payload)
    select private.company_owner(new.supplier_company_id),
           case new.status when 'accepted' then 'quote_accepted' else 'quote_declined' end,
           jsonb_build_object('quote_id', new.id, 'conversation_id', new.conversation_id,
                              'buyer_company_id', new.buyer_company_id, 'total_usd', new.total_usd,
                              'order_id', (select o.id from public.orders o where o.quote_id = new.id));
  end if;
  return null;
end $$;

create trigger quotes_notify
  after update of status on public.quotes
  for each row execute function private.quotes_notify();

-- Sipariş durumu değişince işlemi yapmayan tarafa (sistem ise iki tarafa) bildirim.
create or replace function private.orders_notify()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
begin
  if new.status is distinct from old.status then
    insert into public.notifications (user_id, kind, payload)
    select u.owner, 'order_status',
           jsonb_build_object('order_id', new.id, 'number', new.number, 'status', new.status,
                              'previous_status', old.status, 'conversation_id', new.conversation_id)
      from (values (private.company_owner(new.buyer_company_id)),
                   (private.company_owner(new.supplier_company_id))) as u(owner)
     where u.owner is not null and u.owner is distinct from v_actor;
  end if;
  return null;
end $$;

create trigger orders_notify
  after update of status on public.orders
  for each row execute function private.orders_notify();

create or replace function private.payments_notify()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  v_order public.orders;
begin
  select * into v_order from public.orders where id = new.order_id;
  if tg_op = 'INSERT' then
    insert into public.notifications (user_id, kind, payload)
    values (private.company_owner(v_order.supplier_company_id), 'payment_reported',
            jsonb_build_object('payment_id', new.id, 'order_id', v_order.id, 'number', v_order.number,
                               'amount_usd', new.amount_usd, 'method', new.method));
  elsif new.confirmed_at is not null and old.confirmed_at is null then
    insert into public.notifications (user_id, kind, payload)
    values (private.company_owner(v_order.buyer_company_id), 'payment_confirmed',
            jsonb_build_object('payment_id', new.id, 'order_id', v_order.id, 'number', v_order.number,
                               'amount_usd', new.amount_usd));
  end if;
  return null;
end $$;

create trigger payments_notify
  after insert or update of confirmed_at on public.payments
  for each row execute function private.payments_notify();
