-- Trato · dalga 3: web istemcisinin ekleri, görsel lisansı, referans verisi.
-- Canlı veritabanına `supabase migration up` ile uygulanır (reset yok, veri korunur).

-- ───────────────────────── Sütunlar ─────────────────────────

-- Son mesajın çevirileri (liste önizlemesi karşı dilde gösterilebilsin).
alter table public.conversations add column last_message_translations jsonb not null default '{}';

-- Görsel lisansı: {title, author, license, license_url, source_url}
alter table public.product_images add column credit jsonb;
alter table public.categories     add column image_credit jsonb;

-- ───────────────────────── Konuşma önizleme çevirisi ─────────────────────────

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
    last_message_translations = case when c.last_message_at is null or new.created_at >= c.last_message_at then new.translations else c.last_message_translations end,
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


-- Çeviri ucu (service role) mesajın translations alanını sonradan yazar: son mesajsa eşitle.
create or replace function private.messages_translations_sync()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  update public.conversations c
     set last_message_translations = coalesce(new.translations, '{}')
   where c.id = new.conversation_id
     and c.last_message_at = new.created_at
     and not exists (select 1 from public.messages m
                      where m.conversation_id = new.conversation_id
                        and m.created_at > new.created_at);
  return null;
end $$;

create trigger messages_translations_sync
  after update of translations on public.messages
  for each row when (old.translations is distinct from new.translations)
  execute function private.messages_translations_sync();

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
      last_message_translations = coalesce(lm.translations, '{}'),
      buyer_last_read_at    = v_b_read,
      supplier_last_read_at = v_s_read,
      buyer_unread = (select count(*) from public.messages m
                       where m.conversation_id = r.id and m.sender_id is not null and m.sender_id <> v_b
                         and (v_b_read is null or m.created_at > v_b_read)),
      supplier_unread = (select count(*) from public.messages m
                          where m.conversation_id = r.id and m.sender_id is not null and m.sender_id <> v_s
                            and (v_s_read is null or m.created_at > v_s_read))
    from (select null::int as dummy) d
    left join lateral (select m.created_at, m.body, m.kind, m.translations from public.messages m
                        where m.conversation_id = r.id order by m.created_at desc, m.id desc limit 1) lm on true
    where c.id = r.id;

    perform private.recalc_response_minutes(r.buyer_company_id);
    perform private.recalc_response_minutes(r.supplier_company_id);
    v_n := v_n + 1;
  end loop;
  return v_n;
end $$;

revoke execute on function public.refresh_conversation_stats(uuid) from public, anon, authenticated;
grant execute on function public.refresh_conversation_stats(uuid) to service_role;

-- Mevcut konuşmalar için doldur.
update public.conversations c
   set last_message_translations = coalesce(lm.translations, '{}')
  from (select distinct on (m.conversation_id) m.conversation_id, m.translations
          from public.messages m order by m.conversation_id, m.created_at desc, m.id desc) lm
 where lm.conversation_id = c.id;

-- ───────────────────────── list_products: p_ids + company_avg_response_minutes ─────────────────────────
-- Var olan çağrılar (adlandırılmış parametrelerle) aynen çalışır; yeni parametre varsayılanlı ve sonda.
drop function public.list_products(text, text, text, text, text, int, int);

create or replace function public.list_products(
  p_dest_port text    default 'VELAG',
  p_query     text    default null,
  p_category  text    default null,
  p_supplier  text    default null,
  p_sort      text    default 'relevance',
  p_limit     int     default 24,
  p_offset    int     default 0,
  p_ids       uuid[]  default null
)
returns table (
  id                   uuid,
  slug                 text,
  title                jsonb,
  image_path           text,
  category_id          uuid,
  category_slug        text,
  company_id           uuid,
  company_name         text,
  company_slug         text,
  company_verification public.verification_status,
  company_region       text,
  moq                  numeric,
  unit                 text,
  fob_port             text,
  lead_time_days       int,
  sample_available     boolean,
  price_moq_usd        numeric,
  price_best_usd       numeric,
  landed_unit_usd      numeric,
  freight_included     boolean,
  dest_port            text,
  transit_days         int,
  created_at           timestamptz,
  rank                 real,
  total_count          bigint,
  duty_confidence      text,
  company_avg_response_minutes int
)
language plpgsql stable security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_dest  text := coalesce(nullif(p_dest_port, ''), 'VELAG');
  v_sort  text := coalesce(nullif(p_sort, ''), 'relevance');
  v_q     text;
  v_tsq   tsquery;
  v_limit int  := least(greatest(coalesce(p_limit, 24), 1), 100);
  v_off   int  := greatest(coalesce(p_offset, 0), 0);
begin
  if not exists (select 1 from public.ports pt where pt.code = v_dest and pt.role = 'destination') then
    raise exception 'invalid_port' using errcode = '22023', detail = v_dest;
  end if;
  if v_sort not in ('relevance', 'newest', 'price_asc', 'landed_asc') then
    raise exception 'invalid_sort' using errcode = '22023', detail = v_sort;
  end if;

  if nullif(trim(p_query), '') is not null then
    select string_agg(w || ':*', ' & ') into v_q
      from (select regexp_replace(x, '[^a-z0-9]', '', 'g') as w
              from regexp_split_to_table(private.fold(p_query), '\s+') as x) s
     where w <> '';
    if v_q is not null then
      v_tsq := to_tsquery('simple', v_q);
    end if;
  end if;

  return query
  with base as (
    select p.id, p.slug, p.title, p.category_id, c.slug as cat_slug, c.hs_chapter as cat_chapter,
           p.company_id, co.name as co_name, co.slug as co_slug, co.verification as co_ver, co.region as co_region, co.avg_response_minutes as co_resp,
           p.moq, p.unit, p.fob_port, p.lead_time_days, p.sample_available, p.hs_code,
           p.units_per_carton, p.carton_cbm, p.created_at,
           case when v_tsq is null then 0::real else ts_rank(p.search, v_tsq) end as rnk
      from public.products p
      join public.categories c on c.id = p.category_id
      join public.companies co on co.id = p.company_id
     where (p.status = 'active' or p_ids is not null)   -- p_ids: sohbet kartları; görünürlüğü RLS belirler
       and (p_ids is null or p.id = any(p_ids))
       and (v_tsq is null or p.search @@ v_tsq)
       and (p_category is null
            or c.slug = p_category or c.id::text = p_category
            or c.parent_id in (select pc.id from public.categories pc where pc.slug = p_category or pc.id::text = p_category))
       and (p_supplier is null or co.slug = p_supplier or co.id::text = p_supplier)
  ),
  priced as (
    select b.*,
           coalesce(
             (select t.unit_price_usd from public.price_tiers t where t.product_id = b.id and t.min_qty <= b.moq order by t.min_qty desc limit 1),
             (select t.unit_price_usd from public.price_tiers t where t.product_id = b.id order by t.min_qty asc limit 1)) as price_moq,
           (select min(t.unit_price_usd) from public.price_tiers t where t.product_id = b.id) as price_best,
           (select pi.path from public.product_images pi where pi.product_id = b.id order by pi.sort, pi.id limit 1) as img,
           fr.usd as rate_usd, fr.usable_cbm, fr.transit_days as transit,
           dr.duty_pct, dr.fee_pct, dr.iva_pct, dr.confidence as duty_conf
      from base b
      left join lateral (
        select r.usd, r.usable_cbm, r.transit_days from public.freight_rates r
         where r.origin_port = b.fob_port and r.dest_port = v_dest
           and r.container_type = '40HC' and r.valid_from <= current_date
         order by r.valid_from desc limit 1) fr on true
      left join lateral private.duty_resolve(b.hs_code, b.cat_chapter) dr on true
  ),
  calc as (
    select pr.*,
           case when pr.price_moq is not null then
             private.landed_calc(pr.moq, pr.price_moq, pr.units_per_carton, pr.carton_cbm,
                                 pr.rate_usd, pr.usable_cbm, pr.duty_pct, pr.fee_pct, pr.iva_pct)
           end as lc
      from priced pr
  )
  select k.id, k.slug, k.title, k.img, k.category_id, k.cat_slug,
         k.company_id, k.co_name, k.co_slug, k.co_ver, k.co_region,
         k.moq, k.unit, k.fob_port, k.lead_time_days, k.sample_available,
         k.price_moq, k.price_best,
         (k.lc ->> 'per_unit_usd')::numeric,
         coalesce((k.lc ->> 'freight_included')::boolean, false),
         v_dest, k.transit, k.created_at, k.rnk,
         count(*) over (),
         k.duty_conf,
         k.co_resp
    from calc k
   order by
     case when v_sort = 'price_asc'  then k.price_moq end asc nulls last,
     -- navlun hariç tutarlar yapay olarak ucuz görünür: navlunu bilinenler önce
     case when v_sort = 'landed_asc' then not coalesce((k.lc ->> 'freight_included')::boolean, false) end asc,
     case when v_sort = 'landed_asc' then (k.lc ->> 'per_unit_usd')::numeric end asc nulls last,
     case when v_sort = 'relevance'  then k.rnk end desc,
     k.created_at desc, k.id
   limit v_limit offset v_off;
end $$;


revoke execute on function public.list_products(text, text, text, text, text, int, int, uuid[]) from public;
grant execute on function public.list_products(text, text, text, text, text, int, int, uuid[]) to anon, authenticated, service_role;

-- ───────────────────────── container_board: anonim dilimler ─────────────────────────
-- slices: [{"cbm": 4.2, "mine": false}, …] oluşturulma sırasıyla; iptaller hariç; alıcı kimliği yok.
create or replace view public.container_board
with (security_barrier = true)
as
select sc.id, sc.code, sc.origin_port, op.name as origin_name, sc.dest_port, dp.name as dest_name,
       sc.container_type, sc.capacity_cbm, sc.freight_usd,
       round(sc.freight_usd / sc.capacity_cbm, 2) as freight_per_cbm_usd,
       sc.cutoff_date, sc.etd, sc.eta, (sc.eta - sc.etd) as transit_days,
       (sc.cutoff_date - current_date) as days_to_cutoff,
       sc.status, sc.reserved_cbm,
       greatest(sc.capacity_cbm - sc.reserved_cbm, 0) as available_cbm,
       round(100 * sc.reserved_cbm / sc.capacity_cbm, 1) as fill_pct,
       coalesce(s.participants, 0)::int as participants,
       coalesce(s.my_cbm, 0) as my_reserved_cbm,
       coalesce(s.slices, '[]'::jsonb) as slices
  from public.shared_containers sc
  join public.ports op on op.code = sc.origin_port
  join public.ports dp on dp.code = sc.dest_port
  left join lateral (
    select count(distinct sl.buyer_company_id) as participants,
           sum(sl.cbm) filter (where sl.buyer_company_id = (select public.current_company_id())) as my_cbm,
           jsonb_agg(jsonb_build_object(
                       'cbm', sl.cbm,
                       'mine', coalesce(sl.buyer_company_id = (select public.current_company_id()), false))
                     order by sl.created_at, sl.id) as slices
      from public.container_slots sl
     where sl.container_id = sc.id and sl.status <> 'cancelled'
  ) s on true
 where sc.status <> 'cancelled';

revoke all on public.container_board from anon, authenticated;
grant select on public.container_board to anon, authenticated, service_role;

-- ───────────────────────── product_detail ─────────────────────────
-- Ürün sayfası tek gidiş-dönüş. security INVOKER: görünürlük RLS'ten (anon taslak göremez).
-- Bulunamazsa null.

create or replace function public.product_detail(p_slug text, p_dest_port text default 'VELAG')
returns jsonb
language plpgsql stable security invoker
set search_path = ''
as $$
declare
  v_p    public.products;
  v_cat  public.categories;
  v_dest text := coalesce(nullif(p_dest_port, ''), 'VELAG');
  v_has_price boolean;
begin
  select * into v_p from public.products where slug = p_slug;
  if not found then
    return null;
  end if;
  select * into v_cat from public.categories where id = v_p.category_id;
  v_has_price := exists (select 1 from public.price_tiers t where t.product_id = v_p.id);

  return jsonb_build_object(
    'product', to_jsonb(v_p) - 'search',
    'category', jsonb_build_object(
      'id', v_cat.id, 'slug', v_cat.slug, 'name', v_cat.name, 'hs_chapter', v_cat.hs_chapter,
      'parent', (select jsonb_build_object('id', pc.id, 'slug', pc.slug, 'name', pc.name)
                   from public.categories pc where pc.id = v_cat.parent_id)),
    'images', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', i.id, 'path', i.path,
               'thumb_path', regexp_replace(i.path, '(\.[A-Za-z0-9]+)$', '-thumb\1'),
               'sort', i.sort, 'credit', i.credit) order by i.sort, i.id)
        from public.product_images i where i.product_id = v_p.id), '[]'::jsonb),
    'tiers', coalesce((
      select jsonb_agg(jsonb_build_object(
               'min_qty', t.min_qty,
               'unit_price_usd', t.unit_price_usd,
               'landed_unit_usd', (x.e ->> 'per_unit_usd')::numeric,
               'landed_unit_usd_low', (x.e ->> 'per_unit_usd_low')::numeric,
               'landed_unit_usd_high', (x.e ->> 'per_unit_usd_high')::numeric,
               'freight_included', (x.e ->> 'freight_included')::boolean) order by t.min_qty)
        from public.price_tiers t
        cross join lateral (select public.estimate_landed_cost(v_p.id, t.min_qty, v_dest) as e) x
       where t.product_id = v_p.id), '[]'::jsonb),
    'company', (select to_jsonb(d) from public.supplier_directory d where d.id = v_p.company_id),
    'landed', case when v_has_price then public.estimate_landed_cost(v_p.id, null, v_dest) end,
    'more_from_supplier', coalesce((
      select jsonb_agg(to_jsonb(l) order by l.created_at desc, l.id)
        from (select * from public.list_products(p_dest_port => v_dest, p_supplier => v_p.company_id::text,
                                                 p_sort => 'newest', p_limit => 7) lp
               where lp.id <> v_p.id
               order by lp.created_at desc, lp.id
               limit 6) l), '[]'::jsonb)
  );
end $$;

revoke execute on function public.product_detail(text, text) from public;
grant execute on function public.product_detail(text, text) to anon, authenticated, service_role;

-- ───────────────────────── reference_data ─────────────────────────
-- İstemcinin açılışta çektiği referans verisi tek çağrıda.

create or replace function public.reference_data()
returns jsonb
language sql stable security invoker
set search_path = ''
as $$
  select jsonb_build_object(
    'ports', coalesce((select jsonb_agg(to_jsonb(p) order by p.role, p.sort, p.code) from public.ports p), '[]'::jsonb),
    'categories', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', c.id, 'slug', c.slug, 'name', c.name, 'hs_chapter', c.hs_chapter,
               'image_path', c.image_path, 'image_credit', c.image_credit, 'sort', c.sort,
               'product_count', (select count(*) from public.products p where p.category_id = c.id and p.status = 'active'),
               'children', coalesce((
                 select jsonb_agg(jsonb_build_object(
                          'id', k.id, 'slug', k.slug, 'name', k.name, 'hs_chapter', k.hs_chapter,
                          'image_path', k.image_path, 'image_credit', k.image_credit, 'sort', k.sort,
                          'product_count', (select count(*) from public.products p where p.category_id = k.id and p.status = 'active'))
                        order by k.sort, k.slug)
                   from public.categories k where k.parent_id = c.id), '[]'::jsonb))
             order by c.sort, c.slug)
        from public.categories c where c.parent_id is null), '[]'::jsonb),
    'fx', (select jsonb_build_object('base', f.base, 'quote', f.quote, 'rate', f.rate, 'source', f.source,
                                     'fetched_at', f.fetched_at)
             from public.fx_rates f where f.base = 'USD' and f.quote = 'VES'
            order by f.fetched_at desc limit 1),
    'constants', jsonb_build_object(
      'usable_cbm', jsonb_build_object('20DC', 28, '40HC', 68),
      'landed_container_type', '40HC',
      'default_dest_port', 'VELAG',
      'insurance_pct', 0.5,
      'customs_fee_pct', 1,
      'iva_pct', 16,
      'default_duty_pct', 15,
      'default_duty_range', jsonb_build_array(0, 40),
      'locales', jsonb_build_array('es', 'tr', 'en'),
      'units', jsonb_build_array('pcs', 'kg', 'm2', 'm', 'set', 'box', 'ton'),
      'employees_ranges', jsonb_build_array('1-10', '11-50', '51-200', '201-500', '500+'),
      'order_statuses', jsonb_build_array('confirmed', 'proforma_sent', 'payment_reported', 'payment_confirmed',
                                          'in_production', 'ready_to_ship', 'shipped', 'in_customs', 'delivered', 'cancelled'),
      'payment_methods', jsonb_build_array('zelle', 'usdt', 'wire', 'cash_usd', 'other'),
      'incoterms', jsonb_build_array('EXW', 'FOB', 'CFR', 'CIF'),
      'rate_limits', jsonb_build_object('send_message_per_minute', 30, 'start_conversation_per_hour', 20,
                                        'send_quote_per_hour', 30, 'rfq_per_day', 10)),
    'generated_at', now()
  )
$$;

revoke execute on function public.reference_data() from public;
grant execute on function public.reference_data() to anon, authenticated, service_role;
