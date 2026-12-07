-- Trato · araştırma verisi (docs/research) ile vergi ve navlun.
--
-- 1) GTİP önekine göre vergi: duty_rates_hs (4 ya da 6 hane). Çözüm sırası:
--    ürün hs_code'una en uzun önek eşleşmesi ('hs') → fasıl ('chapter': hs_code'un ilk 2 hanesi,
--    yoksa kategori hs_chapter) → varsayılan %15, aralık 0–40 ('default', güven 'none').
-- 2) Fasıl ve navlun tablolarına aralık/güven/kaynak sütunları; navlunda usd = aralık ortası.
-- 3) estimate_landed_cost yeni alanlar; list_products'a duty_confidence sütunu.
-- Tercihli anlaşma (TR–VE) ve muafiyet kararnameleri hesaba katılmaz.
-- IVA tabanı = CIF + vergi + Tasa por Determinación del Régimen Aduanero (%1, CIF üzerinden):
-- private.landed_calc zaten böyle hesaplıyor, değişmedi.

alter table public.duty_rates
  add column range_low  numeric(5,2),
  add column range_high numeric(5,2),
  add column confidence text check (confidence in ('low', 'medium', 'high')),
  add column source     text;

create table public.duty_rates_hs (
  hs_prefix      text primary key check (hs_prefix ~ '^[0-9]{4}([0-9]{2})?$'),
  ad_valorem_pct numeric(5,2) not null check (ad_valorem_pct >= 0),
  range_low      numeric(5,2),
  range_high     numeric(5,2),
  confidence     text check (confidence in ('low', 'medium', 'high')),
  source         text,
  note           jsonb not null default '{}',
  updated_at     timestamptz not null default now()
);
create trigger duty_rates_hs_touch before update on public.duty_rates_hs
  for each row execute function private.touch_updated_at();

alter table public.duty_rates_hs enable row level security;
revoke all on table public.duty_rates_hs from anon, authenticated;
grant all on table public.duty_rates_hs to service_role;
grant select on table public.duty_rates_hs to anon, authenticated;
grant insert, update, delete on table public.duty_rates_hs to authenticated;
create policy duty_rates_hs_read on public.duty_rates_hs for select to anon, authenticated using (true);
create policy duty_rates_hs_admin on public.duty_rates_hs for all to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));

alter table public.freight_rates
  add column usd_low    numeric(10,2),
  add column usd_high   numeric(10,2),
  add column as_of      text,            -- kaynağın tarihi, ör. '2026-11'
  add column confidence text check (confidence in ('low', 'medium', 'high')),
  add column source     text;

-- Vergi çözümü — tek yer. SQL + STABLE + SET'siz: list_products içinde satır içi açılır
-- (planlayıcı inline eder; satır başına ayrı sorgu yok). Tüm adlar tam nitelikli.
create or replace function private.duty_resolve(p_hs_code text, p_cat_chapter text)
returns table (
  basis      text,     -- 'hs' | 'chapter' | 'default'
  hs_prefix  text,
  chapter    text,
  duty_pct   numeric,
  range_low  numeric,
  range_high numeric,
  confidence text,     -- 'low' | 'medium' | 'high' | 'none'
  fee_pct    numeric,
  iva_pct    numeric
)
language sql stable
as $$
  select
    case when h.hs_prefix is not null then 'hs' when d.hs_chapter is not null then 'chapter' else 'default' end,
    h.hs_prefix,
    coalesce(left(p_hs_code, 2), p_cat_chapter),
    coalesce(h.ad_valorem_pct, d.ad_valorem_pct, 15),
    case when h.hs_prefix is not null then least(coalesce(h.range_low, h.ad_valorem_pct), h.ad_valorem_pct)
         when d.hs_chapter is not null then least(coalesce(d.range_low, d.ad_valorem_pct), d.ad_valorem_pct)
         else 0 end,
    case when h.hs_prefix is not null then greatest(coalesce(h.range_high, h.ad_valorem_pct), h.ad_valorem_pct)
         when d.hs_chapter is not null then greatest(coalesce(d.range_high, d.ad_valorem_pct), d.ad_valorem_pct)
         else 40 end,
    case when h.hs_prefix is not null then coalesce(h.confidence, 'low')
         when d.hs_chapter is not null then coalesce(d.confidence, 'low')
         else 'none' end,
    coalesce(d.customs_fee_pct, 1),
    coalesce(d.iva_pct, 16)
  from (select 1) as one
  left join lateral (
    select hh.hs_prefix, hh.ad_valorem_pct, hh.range_low, hh.range_high, hh.confidence
      from public.duty_rates_hs hh
     where p_hs_code is not null and p_hs_code like hh.hs_prefix || '%'
     order by length(hh.hs_prefix) desc
     limit 1) h on true
  left join public.duty_rates d on d.hs_chapter = coalesce(left(p_hs_code, 2), p_cat_chapter)
$$;
revoke execute on function private.duty_resolve(text, text) from public;
grant execute on function private.duty_resolve(text, text) to anon, authenticated, service_role;

-- ───────────────────────── estimate_landed_cost (alan eklendi) ─────────────────────────

create or replace function public.estimate_landed_cost(
  p_product   uuid,
  p_qty       numeric default null,
  p_dest_port text    default 'VELAG'
)
returns jsonb
language plpgsql stable security invoker
set search_path = ''
as $$
declare
  v_p        record;
  v_dest     text := coalesce(p_dest_port, 'VELAG');
  v_qty      numeric;
  v_price    numeric;
  v_rate     record;
  v_duty     record;
  v_fx       record;
  v_res      jsonb;
  v_low      jsonb;
  v_high     jsonb;
begin
  select p.id, p.moq, p.unit, p.hs_code, p.fob_port, p.units_per_carton, p.carton_cbm,
         c.hs_chapter as cat_chapter
    into v_p
    from public.products p join public.categories c on c.id = p.category_id
   where p.id = p_product;
  if not found then
    raise exception 'product_not_found' using errcode = 'P0002';
  end if;

  if not exists (select 1 from public.ports where code = v_dest and role = 'destination') then
    raise exception 'invalid_port' using errcode = '22023', detail = v_dest;
  end if;

  v_qty := coalesce(p_qty, v_p.moq);
  if v_qty <= 0 then
    raise exception 'invalid_qty' using errcode = '22023';
  end if;

  v_price := coalesce(
    (select t.unit_price_usd from public.price_tiers t where t.product_id = v_p.id and t.min_qty <= v_qty order by t.min_qty desc limit 1),
    (select t.unit_price_usd from public.price_tiers t where t.product_id = v_p.id order by t.min_qty asc limit 1));
  if v_price is null then
    raise exception 'no_price' using errcode = 'P0001';
  end if;

  select fr.usd, fr.usable_cbm, fr.transit_days, fr.confidence, fr.as_of into v_rate
    from public.freight_rates fr
   where fr.origin_port = v_p.fob_port and fr.dest_port = v_dest
     and fr.container_type = '40HC' and fr.valid_from <= current_date
   order by fr.valid_from desc limit 1;

  select * into v_duty from private.duty_resolve(v_p.hs_code, v_p.cat_chapter);

  select f.rate, f.fetched_at into v_fx
    from public.fx_rates f where f.base = 'USD' and f.quote = 'VES'
   order by f.fetched_at desc limit 1;

  v_res := private.landed_calc(
    v_qty, v_price, v_p.units_per_carton, v_p.carton_cbm,
    v_rate.usd, v_rate.usable_cbm, v_duty.duty_pct, v_duty.fee_pct, v_duty.iva_pct);
  -- Vergi aralığının uçlarıyla aynı hesap (navlun ve diğer kalemler sabit).
  v_low := private.landed_calc(
    v_qty, v_price, v_p.units_per_carton, v_p.carton_cbm,
    v_rate.usd, v_rate.usable_cbm, v_duty.range_low, v_duty.fee_pct, v_duty.iva_pct);
  v_high := private.landed_calc(
    v_qty, v_price, v_p.units_per_carton, v_p.carton_cbm,
    v_rate.usd, v_rate.usable_cbm, v_duty.range_high, v_duty.fee_pct, v_duty.iva_pct);

  return v_res || jsonb_build_object(
    'product_id',     v_p.id,
    'unit',           v_p.unit,
    'moq',            v_p.moq,
    'below_moq',      v_qty < v_p.moq,
    'hs_chapter',     v_duty.chapter,
    'duty_estimated', v_duty.basis = 'default',
    'duty_basis',     v_duty.basis,
    'duty_hs_prefix', v_duty.hs_prefix,
    'duty_range_low', v_duty.range_low,
    'duty_range_high', v_duty.range_high,
    'duty_confidence', v_duty.confidence,
    'total_usd_low',  (v_low ->> 'total_usd')::numeric,
    'total_usd_high', (v_high ->> 'total_usd')::numeric,
    'per_unit_usd_low',  (v_low ->> 'per_unit_usd')::numeric,
    'per_unit_usd_high', (v_high ->> 'per_unit_usd')::numeric,
    'freight_confidence', v_rate.confidence,
    'freight_as_of',  v_rate.as_of,
    'fx_rate',        v_fx.rate,
    'fx_at',          v_fx.fetched_at,
    'total_ves',      case when v_fx.rate is not null then round((v_res ->> 'total_usd')::numeric * v_fx.rate, 2) end,
    'per_unit_ves',   case when v_fx.rate is not null then round((v_res ->> 'total_usd')::numeric * v_fx.rate / v_qty, 2) end,
    'transit_days',   v_rate.transit_days,
    'origin_port',    v_p.fob_port,
    'dest_port',      v_dest,
    'container_type', '40HC',
    'estimate',       true
  );
end $$;


-- ───────────────────────── list_products (duty_confidence sütunu eklendi) ─────────────────────────
-- Dönüş tipi değiştiği için düşürülüp yeniden oluşturulur; imza (parametreler) aynı.
drop function public.list_products(text, text, text, text, text, int, int);

create or replace function public.list_products(
  p_dest_port text    default 'VELAG',
  p_query     text    default null,
  p_category  text    default null,
  p_supplier  text    default null,
  p_sort      text    default 'relevance',
  p_limit     int     default 24,
  p_offset    int     default 0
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
  duty_confidence      text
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
           p.company_id, co.name as co_name, co.slug as co_slug, co.verification as co_ver, co.region as co_region,
           p.moq, p.unit, p.fob_port, p.lead_time_days, p.sample_available, p.hs_code,
           p.units_per_carton, p.carton_cbm, p.created_at,
           case when v_tsq is null then 0::real else ts_rank(p.search, v_tsq) end as rnk
      from public.products p
      join public.categories c on c.id = p.category_id
      join public.companies co on co.id = p.company_id
     where p.status = 'active'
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
         k.duty_conf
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

revoke execute on function public.list_products(text, text, text, text, text, int, int) from public;
grant execute on function public.list_products(text, text, text, text, text, int, int) to anon, authenticated, service_role;
grant execute on function public.estimate_landed_cost(uuid, numeric, text) to anon, authenticated, service_role;
