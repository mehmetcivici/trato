-- Trato · RPC: teklif, sipariş, ödeme, ortak konteyner, değerlendirme.

-- ───────────────────────── send_quote ─────────────────────────
-- p_quote: {incoterm, origin_port, dest_port, lead_time_days, valid_until, payment_terms, notes, freight_usd, rfq_id}
-- p_items: [{product_id, description, qty, unit, unit_price_usd, cbm}]

create or replace function public.send_quote(p_conversation uuid, p_quote jsonb, p_items jsonb)
returns uuid
language plpgsql security definer
set search_path = ''
as $$
declare
  v_conv     public.conversations := private.require_participant(p_conversation);
  v_me       public.companies := private.require_company('supplier');
  v_q        jsonb := coalesce(p_quote, '{}'::jsonb);
  v_rfq      public.rfqs;
  v_rfq_id   uuid := nullif(v_q ->> 'rfq_id', '')::uuid;
  v_origin   text;
  v_dest     text;
  v_valid    date;
  v_lead     int;
  v_freight  numeric;
  v_incoterm public.incoterm;
  v_quote    uuid;
  v_item     jsonb;
  v_idx      int := 0;
  v_prod     public.products;
  v_qty      numeric;
  v_price    numeric;
  v_cbm      numeric;
  v_desc     text;
begin
  if v_me.id <> v_conv.supplier_company_id then
    raise exception 'not_supplier' using errcode = '42501';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'empty_quote' using errcode = '22023';
  end if;
  if jsonb_array_length(p_items) > 100 then
    raise exception 'invalid_item' using errcode = '22023';
  end if;

  if v_rfq_id is not null then
    select * into v_rfq from public.rfqs where id = v_rfq_id;
    if not found or v_rfq.buyer_company_id <> v_conv.buyer_company_id then
      raise exception 'rfq_not_found' using errcode = 'P0002';
    end if;
    if v_rfq.status <> 'open' or v_rfq.expires_at <= now() then
      raise exception 'rfq_closed' using errcode = 'P0001';
    end if;
  end if;

  v_incoterm := coalesce(nullif(v_q ->> 'incoterm', ''), 'FOB')::public.incoterm;
  v_valid    := coalesce(nullif(v_q ->> 'valid_until', '')::date, current_date + 14);
  if v_valid < current_date then
    raise exception 'invalid_valid_until' using errcode = '22023';
  end if;
  v_lead    := coalesce(nullif(v_q ->> 'lead_time_days', '')::int, 30);
  if v_lead < 0 then
    raise exception 'invalid_input' using errcode = '22023', detail = 'lead_time_days';
  end if;
  v_freight := coalesce(nullif(v_q ->> 'freight_usd', '')::numeric, 0);
  if v_freight < 0 then
    raise exception 'invalid_input' using errcode = '22023', detail = 'freight_usd';
  end if;

  v_origin := coalesce(nullif(v_q ->> 'origin_port', ''), v_me.main_port, 'TRMER');
  if not exists (select 1 from public.ports where code = v_origin and role = 'origin') then
    raise exception 'invalid_port' using errcode = '22023', detail = v_origin;
  end if;
  v_dest := coalesce(nullif(v_q ->> 'dest_port', ''), v_rfq.dest_port);
  if v_dest is not null and not exists (select 1 from public.ports where code = v_dest and role = 'destination') then
    raise exception 'invalid_port' using errcode = '22023', detail = v_dest;
  end if;

  insert into public.quotes (conversation_id, supplier_company_id, buyer_company_id, rfq_id, incoterm,
                             origin_port, dest_port, lead_time_days, valid_until, payment_terms, notes, freight_usd)
  values (p_conversation, v_conv.supplier_company_id, v_conv.buyer_company_id, v_rfq_id, v_incoterm,
          v_origin, v_dest, v_lead, v_valid,
          coalesce(v_q ->> 'payment_terms', ''), coalesce(v_q ->> 'notes', ''), v_freight)
  returning id into v_quote;

  for v_item in select * from jsonb_array_elements(p_items)
  loop
    v_idx  := v_idx + 1;
    v_prod := null;
    if nullif(v_item ->> 'product_id', '') is not null then
      select * into v_prod from public.products where id = (v_item ->> 'product_id')::uuid;
      if not found or v_prod.company_id <> v_me.id then
        raise exception 'product_not_owned' using errcode = '42501', detail = v_item ->> 'product_id';
      end if;
    end if;
    v_qty   := nullif(v_item ->> 'qty', '')::numeric;
    v_price := nullif(v_item ->> 'unit_price_usd', '')::numeric;
    if v_qty is null or v_qty <= 0 or v_price is null or v_price < 0 then
      raise exception 'invalid_item' using errcode = '22023', detail = v_idx::text;
    end if;
    v_desc := coalesce(nullif(trim(v_item ->> 'description'), ''), public.l10n(v_prod.title, 'es'));
    if coalesce(v_desc, '') = '' then
      raise exception 'invalid_item' using errcode = '22023', detail = v_idx::text;
    end if;
    v_cbm := nullif(v_item ->> 'cbm', '')::numeric;
    if v_cbm is null and v_prod.id is not null and v_prod.units_per_carton > 0 and v_prod.carton_cbm > 0 then
      v_cbm := round(ceil(v_qty / v_prod.units_per_carton) * v_prod.carton_cbm, 3);
    end if;
    insert into public.quote_items (quote_id, product_id, description, qty, unit, unit_price_usd, cbm, sort)
    values (v_quote, v_prod.id, v_desc, v_qty,
            coalesce(nullif(v_item ->> 'unit', ''), v_prod.unit, 'pcs'), v_price, greatest(coalesce(v_cbm, 0), 0), v_idx);
  end loop;

  insert into public.messages (conversation_id, sender_id, kind, body, lang, quote_id, rfq_id)
  values (p_conversation, auth.uid(), 'quote', '', (select locale from public.profiles where id = auth.uid()),
          v_quote, v_rfq_id);

  return v_quote;
end $$;

-- ───────────────────────── respond_quote ─────────────────────────

create or replace function public.respond_quote(p_quote uuid, p_accept boolean)
returns uuid
language plpgsql security definer
set search_path = ''
as $$
declare
  v_me    public.companies := private.require_company('buyer');
  v_q     public.quotes;
  v_order uuid;
begin
  select * into v_q from public.quotes where id = p_quote for update;
  if not found or v_q.buyer_company_id <> v_me.id then
    raise exception 'not_participant' using errcode = '42501';
  end if;
  if v_q.status <> 'sent' then
    raise exception 'invalid_transition' using errcode = 'P0001', detail = v_q.status::text;
  end if;
  if v_q.valid_until < current_date then
    raise exception 'quote_expired' using errcode = 'P0001';
  end if;
  if p_accept is null then
    raise exception 'invalid_input' using errcode = '22023';
  end if;

  if p_accept then
    insert into public.orders (quote_id, conversation_id, buyer_company_id, supplier_company_id, status, total_usd)
    values (v_q.id, v_q.conversation_id, v_q.buyer_company_id, v_q.supplier_company_id, 'confirmed', v_q.total_usd)
    returning id into v_order;

    insert into public.order_events (order_id, status, note, actor_id)
    values (v_order, 'confirmed', '', auth.uid());

    update public.quotes set status = 'accepted', responded_at = now() where id = v_q.id;

    if v_q.rfq_id is not null then
      update public.rfqs set status = 'awarded' where id = v_q.rfq_id and status = 'open';
    end if;

    perform private.system_message(v_q.conversation_id, 'quote_accepted', v_q.id);
    return v_order;
  else
    update public.quotes set status = 'declined', responded_at = now() where id = v_q.id;
    perform private.system_message(v_q.conversation_id, 'quote_declined', v_q.id);
    return null;
  end if;
end $$;

create or replace function public.withdraw_quote(p_quote uuid)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_me public.companies := private.require_company('supplier');
  v_q  public.quotes;
begin
  select * into v_q from public.quotes where id = p_quote for update;
  if not found or v_q.supplier_company_id <> v_me.id then
    raise exception 'not_participant' using errcode = '42501';
  end if;
  if v_q.status <> 'sent' then
    raise exception 'invalid_transition' using errcode = 'P0001', detail = v_q.status::text;
  end if;
  update public.quotes set status = 'withdrawn', responded_at = now() where id = v_q.id;
  perform private.system_message(v_q.conversation_id, 'quote_withdrawn', v_q.id);
end $$;

-- ───────────────────────── advance_order ─────────────────────────
-- Geçişler:
--   tedarikçi: confirmed→proforma_sent, payment_confirmed→in_production→ready_to_ship→shipped→in_customs
--   alıcı:     shipped→delivered, in_customs→delivered
--   iki taraf: shipped öncesi her durumdan → cancelled
-- (payment_reported / payment_confirmed yalnız report_payment / confirm_payment ile.)

create or replace function private.require_order(p_order uuid)
returns public.orders
language plpgsql security definer
set search_path = ''
as $$
declare
  v_me    public.companies := private.require_company();
  v_order public.orders;
begin
  select * into v_order from public.orders where id = p_order for update;
  if not found or v_me.id not in (v_order.buyer_company_id, v_order.supplier_company_id) then
    raise exception 'not_participant' using errcode = '42501';
  end if;
  return v_order;
end $$;

create or replace function public.advance_order(
  p_order           uuid,
  p_status          public.order_status,
  p_note            text default '',
  p_attachment_path text default null,
  p_vessel          text default null,
  p_bl_number       text default null
)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_order public.orders := private.require_order(p_order);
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

  if p_status = 'cancelled' then
    update public.container_slots set status = 'cancelled'
     where order_id = p_order and status <> 'cancelled';
    update public.orders set container_id = null where id = p_order;
  end if;

  perform private.system_message(v_order.conversation_id, 'order_status:' || p_status::text, v_order.quote_id);
end $$;

-- ───────────────────────── Ödemeler ─────────────────────────

create or replace function public.report_payment(
  p_order      uuid,
  p_method     public.payment_method,
  p_amount_usd numeric,
  p_reference  text default '',
  p_proof_path text default null
)
returns uuid
language plpgsql security definer
set search_path = ''
as $$
declare
  v_order   public.orders := private.require_order(p_order);
  v_payment uuid;
begin
  if public.current_company_id() <> v_order.buyer_company_id then
    raise exception 'not_buyer' using errcode = '42501';
  end if;
  if v_order.status not in ('proforma_sent', 'payment_reported', 'payment_confirmed', 'in_production', 'ready_to_ship') then
    raise exception 'order_not_payable' using errcode = 'P0001', detail = v_order.status::text;
  end if;
  if p_amount_usd is null or p_amount_usd <= 0 then
    raise exception 'invalid_amount' using errcode = '22023';
  end if;
  if p_method is null then
    raise exception 'invalid_input' using errcode = '22023', detail = 'method';
  end if;
  if p_proof_path is not null
     and (left(p_proof_path, 37) <> p_order::text || '/' or p_proof_path like '%..%') then
    raise exception 'invalid_attachment' using errcode = '22023';
  end if;

  insert into public.payments (order_id, method, amount_usd, reference, proof_path, reported_by)
  values (p_order, p_method, round(p_amount_usd, 2), coalesce(p_reference, ''), p_proof_path, auth.uid())
  returning id into v_payment;

  if v_order.status = 'proforma_sent' then
    update public.orders set status = 'payment_reported' where id = p_order;
    insert into public.order_events (order_id, status, note, attachment_path, actor_id)
    values (p_order, 'payment_reported', coalesce(p_reference, ''), p_proof_path, auth.uid());
    perform private.system_message(v_order.conversation_id, 'order_status:payment_reported', v_order.quote_id);
  end if;
  return v_payment;
end $$;

create or replace function public.confirm_payment(p_payment uuid)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_me    public.companies := private.require_company('supplier');
  v_pay   public.payments;
  v_order public.orders;
begin
  select * into v_pay from public.payments where id = p_payment for update;
  if not found then
    raise exception 'not_participant' using errcode = '42501';
  end if;
  select * into v_order from public.orders where id = v_pay.order_id for update;
  if v_order.supplier_company_id <> v_me.id then
    raise exception 'not_participant' using errcode = '42501';
  end if;
  if v_pay.confirmed_at is not null then
    raise exception 'payment_already_confirmed' using errcode = 'P0001';
  end if;
  if v_order.status = 'cancelled' then
    raise exception 'order_not_payable' using errcode = 'P0001', detail = v_order.status::text;
  end if;

  update public.payments set confirmed_by = auth.uid(), confirmed_at = now() where id = p_payment;
  update public.orders
     set paid_usd = (select coalesce(sum(amount_usd), 0) from public.payments
                      where order_id = v_order.id and confirmed_at is not null),
         status   = case when status = 'payment_reported' then 'payment_confirmed'::public.order_status else status end
   where id = v_order.id;

  if v_order.status = 'payment_reported' then
    insert into public.order_events (order_id, status, note, actor_id)
    values (v_order.id, 'payment_confirmed', '', auth.uid());
    perform private.system_message(v_order.conversation_id, 'order_status:payment_confirmed', v_order.quote_id);
  end if;
end $$;

-- ───────────────────────── Ortak konteyner ─────────────────────────
-- Kapasite, konteyner satırı FOR UPDATE ile kilitlenerek denetlenir: eşzamanlı iki
-- ayırtma sırayla işlenir, ikincisi birincinin payını görür.

create or replace function public.reserve_container_slot(p_container uuid, p_cbm numeric, p_order uuid default null)
returns uuid
language plpgsql security definer
set search_path = ''
as $$
declare
  v_me       public.companies := private.require_company('buyer');
  v_c        public.shared_containers;
  v_reserved numeric;
  v_order    public.orders;
  v_slot     uuid;
begin
  if p_cbm is null or p_cbm <= 0 then
    raise exception 'invalid_cbm' using errcode = '22023';
  end if;

  select * into v_c from public.shared_containers where id = p_container for update;
  if not found then
    raise exception 'container_not_found' using errcode = 'P0002';
  end if;
  if v_c.status <> 'open' or v_c.cutoff_date < current_date then
    raise exception 'container_closed' using errcode = 'P0001';
  end if;

  if p_order is not null then
    select * into v_order from public.orders where id = p_order for update;
    if not found or v_order.buyer_company_id <> v_me.id then
      raise exception 'not_participant' using errcode = '42501';
    end if;
    if v_order.status in ('shipped', 'in_customs', 'delivered', 'cancelled') then
      raise exception 'invalid_transition' using errcode = 'P0001', detail = v_order.status::text;
    end if;
    if exists (select 1 from public.container_slots s where s.order_id = p_order and s.status <> 'cancelled') then
      raise exception 'order_already_booked' using errcode = 'P0001';
    end if;
  end if;

  select coalesce(sum(s.cbm), 0) into v_reserved
    from public.container_slots s
   where s.container_id = p_container and s.status <> 'cancelled';
  if v_reserved + p_cbm > v_c.capacity_cbm then
    raise exception 'container_full' using errcode = 'P0001',
      detail = (v_c.capacity_cbm - v_reserved)::text;
  end if;

  insert into public.container_slots (container_id, buyer_company_id, order_id, cbm)
  values (p_container, v_me.id, p_order, round(p_cbm, 3))
  returning id into v_slot;

  if p_order is not null then
    update public.orders set container_id = p_container where id = p_order;
  end if;
  return v_slot;
end $$;

create or replace function public.cancel_container_slot(p_slot uuid)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_me   public.companies := private.require_company('buyer');
  v_slot public.container_slots;
  v_c    public.shared_containers;
begin
  select * into v_slot from public.container_slots where id = p_slot;
  if not found or v_slot.buyer_company_id <> v_me.id then
    raise exception 'not_participant' using errcode = '42501';
  end if;
  select * into v_c from public.shared_containers where id = v_slot.container_id for update;
  if v_slot.status = 'cancelled' then
    raise exception 'invalid_transition' using errcode = 'P0001', detail = 'cancelled';
  end if;
  if v_c.status <> 'open' then
    raise exception 'container_closed' using errcode = 'P0001';
  end if;
  update public.container_slots set status = 'cancelled' where id = p_slot;
  if v_slot.order_id is not null then
    update public.orders set container_id = null where id = v_slot.order_id and container_id = v_slot.container_id;
  end if;
end $$;

-- ───────────────────────── Değerlendirme ─────────────────────────

create or replace function public.submit_review(p_order uuid, p_rating int, p_comment text default '')
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_order public.orders := private.require_order(p_order);
begin
  if public.current_company_id() <> v_order.buyer_company_id then
    raise exception 'not_buyer' using errcode = '42501';
  end if;
  if v_order.status <> 'delivered' then
    raise exception 'order_not_delivered' using errcode = 'P0001';
  end if;
  if p_rating is null or p_rating not between 1 and 5 then
    raise exception 'invalid_rating' using errcode = '22023';
  end if;
  if char_length(coalesce(p_comment, '')) > 2000 then
    raise exception 'body_too_long' using errcode = '22023';
  end if;
  insert into public.reviews (order_id, buyer_company_id, supplier_company_id, rating, comment)
  values (p_order, v_order.buyer_company_id, v_order.supplier_company_id, p_rating, coalesce(p_comment, ''));
exception
  when unique_violation then
    raise exception 'already_reviewed' using errcode = 'P0001';
end $$;

-- ───────────────────────── Bakım (service_role / zamanlayıcı) ─────────────────────────
-- Süresi geçen teklif/talepleri işaretler, kesim tarihine ≤3 gün kalan konteynerlerdeki
-- alıcılara günde bir 'container_closing' bildirimi üretir.

create or replace function public.run_maintenance()
returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  v_quotes int; v_rfqs int; v_notes int;
begin
  update public.quotes set status = 'expired' where status = 'sent' and valid_until < current_date;
  get diagnostics v_quotes = row_count;
  update public.rfqs set status = 'expired' where status = 'open' and expires_at <= now();
  get diagnostics v_rfqs = row_count;

  insert into public.notifications (user_id, kind, payload)
  select distinct co.owner_id, 'container_closing',
         jsonb_build_object('container_id', sc.id, 'code', sc.code, 'cutoff_date', sc.cutoff_date)
    from public.shared_containers sc
    join public.container_slots s on s.container_id = sc.id and s.status <> 'cancelled'
    join public.companies co on co.id = s.buyer_company_id
   where sc.status = 'open' and sc.cutoff_date between current_date and current_date + 3
     and not exists (select 1 from public.notifications n
                      where n.user_id = co.owner_id and n.kind = 'container_closing'
                        and n.payload ->> 'container_id' = sc.id::text
                        and n.created_at > now() - interval '20 hours');
  get diagnostics v_notes = row_count;
  return jsonb_build_object('quotes_expired', v_quotes, 'rfqs_expired', v_rfqs, 'container_notices', v_notes);
end $$;

-- Türetilmiş konuşma alanlarını baştan hesaplar (tohum yükleyicisi geçmişe tarihli veri
-- yazdıktan sonra kullanır). Yalnız service_role. Okunma kuralı: her taraf kendi son
-- mesajına kadar okumuş sayılır; sonrasındaki karşı taraf mesajları (sistem hariç) okunmamıştır.
create or replace function public.refresh_conversation_stats(p_conversation uuid default null)
returns int
language plpgsql security definer
set search_path = ''
as $$
declare
  r       record;
  v_b     uuid;
  v_s     uuid;
  v_b_read timestamptz;
  v_s_read timestamptz;
  v_n     int := 0;
begin
  for r in select c.id, c.buyer_company_id, c.supplier_company_id from public.conversations c
            where p_conversation is null or c.id = p_conversation
  loop
    v_b := private.company_owner(r.buyer_company_id);
    v_s := private.company_owner(r.supplier_company_id);
    select max(m.created_at) into v_b_read from public.messages m where m.conversation_id = r.id and m.sender_id = v_b;
    select max(m.created_at) into v_s_read from public.messages m where m.conversation_id = r.id and m.sender_id = v_s;

    update public.conversations c set
      last_message_at      = lm.created_at,
      last_message_preview = left(regexp_replace(coalesce(lm.body, ''), '\s+', ' ', 'g'), 140),
      last_message_kind    = lm.kind,
      buyer_last_read_at    = v_b_read,
      supplier_last_read_at = v_s_read,
      buyer_unread = (select count(*) from public.messages m
                       where m.conversation_id = r.id and m.sender_id is not null and m.sender_id <> v_b
                         and (v_b_read is null or m.created_at > v_b_read)),
      supplier_unread = (select count(*) from public.messages m
                          where m.conversation_id = r.id and m.sender_id is not null and m.sender_id <> v_s
                            and (v_s_read is null or m.created_at > v_s_read))
    from (select null::int as dummy) d
    left join lateral (select m.created_at, m.body, m.kind from public.messages m
                        where m.conversation_id = r.id order by m.created_at desc, m.id desc limit 1) lm on true
    where c.id = r.id;

    perform private.recalc_response_minutes(r.buyer_company_id);
    perform private.recalc_response_minutes(r.supplier_company_id);
    v_n := v_n + 1;
  end loop;
  return v_n;
end $$;
