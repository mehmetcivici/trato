-- Trato · indirilmiş maliyet (Puesto en Venezuela) ve ürün listesi.
--
-- Formül tek yerde: private.landed_calc. estimate_landed_cost ve list_products onu çağırır.
--   goods     = qty × kademe fiyatı
--   cartons   = ceil(qty / units_per_carton);  cbm = cartons × carton_cbm
--   navlun    = cbm < usable_cbm ise (rate / usable_cbm) × cbm ('lcl'),
--               değilse ceil(cbm / usable_cbm) × rate ('fcl') — 40HC oranı, fob_port → varış limanı
--   sigorta   = %0,5 × (goods + navlun);  CIF = goods + navlun + sigorta
--   vergi     = CIF × fasıl oranı (hs_code ilk 2 hane → kategori hs_chapter → %15)
--   hizmet    = CIF × customs_fee_pct (varsayılan %1)
--   IVA       = iva_pct (varsayılan %16) × (CIF + vergi + hizmet)
-- Her kalem 2 haneye yuvarlanır, toplam yuvarlanmış kalemlerin toplamıdır (döküm toplamı tutar).
-- Paketleme verisi ya da navlun oranı yoksa navlun 0 sayılmaz: freight_usd = null,
-- freight_included = false (toplam navlun hariçtir).
--
-- Bu iki RPC security INVOKER'dır: yalnız herkese açık tabloları okurlar ve ürün
-- görünürlüğü RLS ile belirlenir (sahibi taslak ürününü hesaplatabilir, başkası göremez).

create or replace function private.landed_calc(
  p_qty              numeric,
  p_unit_price       numeric,
  p_units_per_carton numeric,
  p_carton_cbm       numeric,
  p_rate_usd         numeric,
  p_usable_cbm       numeric,
  p_duty_pct         numeric,
  p_fee_pct          numeric,
  p_iva_pct          numeric
)
returns jsonb
language plpgsql immutable parallel safe
set search_path = ''
as $$
declare
  v_goods      numeric := round(p_qty * p_unit_price, 2);
  v_cartons    numeric;
  v_cbm        numeric;
  v_basis      text;
  v_containers int;
  v_freight    numeric;
  v_ins        numeric;
  v_cif        numeric;
  v_duty       numeric;
  v_fee        numeric;
  v_iva        numeric;
  v_total      numeric;
begin
  if coalesce(p_units_per_carton, 0) > 0 and coalesce(p_carton_cbm, 0) > 0 then
    v_cartons := ceil(p_qty / p_units_per_carton);
    v_cbm     := round(v_cartons * p_carton_cbm, 3);
  end if;

  if v_cbm is not null and p_rate_usd is not null and coalesce(p_usable_cbm, 0) > 0 then
    v_containers := greatest(ceil(v_cbm / p_usable_cbm), 1)::int;
    if v_cbm < p_usable_cbm then
      v_basis   := 'lcl';
      v_freight := round(p_rate_usd / p_usable_cbm * v_cbm, 2);
    else
      v_basis   := 'fcl';
      v_freight := round(v_containers * p_rate_usd, 2);
    end if;
  end if;

  v_ins   := round(0.005 * (v_goods + coalesce(v_freight, 0)), 2);
  v_cif   := v_goods + coalesce(v_freight, 0) + v_ins;
  v_duty  := round(v_cif * p_duty_pct / 100, 2);
  v_fee   := round(v_cif * p_fee_pct / 100, 2);
  v_iva   := round((v_cif + v_duty + v_fee) * p_iva_pct / 100, 2);
  v_total := v_cif + v_duty + v_fee + v_iva;

  return jsonb_build_object(
    'qty',              p_qty,
    'unit_price_usd',   p_unit_price,
    'goods_usd',        v_goods,
    'cartons',          v_cartons,
    'cbm',              case when v_cbm is null then null else v_cbm end,
    'basis',            v_basis,
    'containers',       v_containers,
    'container_share',  case when v_cbm is not null and coalesce(p_usable_cbm, 0) > 0 then round(v_cbm / p_usable_cbm, 3) end,
    'freight_usd',      v_freight,
    'freight_included', v_freight is not null,
    'insurance_usd',    v_ins,
    'cif_usd',          v_cif,
    'duty_pct',         p_duty_pct,
    'duty_usd',         v_duty,
    'customs_fee_pct',  p_fee_pct,
    'customs_fee_usd',  v_fee,
    'iva_pct',          p_iva_pct,
    'iva_usd',          v_iva,
    'total_usd',        v_total,
    'per_unit_usd',     round(v_total / p_qty, 4)
  );
end $$;

-- ───────────────────────── estimate_landed_cost ─────────────────────────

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
  v_chapter  text;
  v_duty     record;
  v_fx       record;
  v_res      jsonb;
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

  select fr.usd, fr.usable_cbm, fr.transit_days into v_rate
    from public.freight_rates fr
   where fr.origin_port = v_p.fob_port and fr.dest_port = v_dest
     and fr.container_type = '40HC' and fr.valid_from <= current_date
   order by fr.valid_from desc limit 1;

  v_chapter := coalesce(left(v_p.hs_code, 2), v_p.cat_chapter);
  select d.ad_valorem_pct, d.customs_fee_pct, d.iva_pct into v_duty
    from public.duty_rates d where d.hs_chapter = v_chapter;

  select f.rate, f.fetched_at into v_fx
    from public.fx_rates f where f.base = 'USD' and f.quote = 'VES'
   order by f.fetched_at desc limit 1;

  v_res := private.landed_calc(
    v_qty, v_price, v_p.units_per_carton, v_p.carton_cbm,
    v_rate.usd, v_rate.usable_cbm,
    coalesce(v_duty.ad_valorem_pct, 15), coalesce(v_duty.customs_fee_pct, 1), coalesce(v_duty.iva_pct, 16));

  return v_res || jsonb_build_object(
    'product_id',     v_p.id,
    'unit',           v_p.unit,
    'moq',            v_p.moq,
    'below_moq',      v_qty < v_p.moq,
    'hs_chapter',     v_chapter,
    'duty_estimated', v_duty.ad_valorem_pct is null,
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

-- ───────────────────────── list_products ─────────────────────────
-- Ürün kartları + MOQ'daki indirilmiş birim maliyet; tek sorgu (lateral birleşimler).
-- p_category / p_supplier: slug ya da uuid (metin). Kategori alt kategorileri de kapsar.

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
  total_count          bigint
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
           coalesce(dr.ad_valorem_pct, 15) as duty_pct,
           coalesce(dr.customs_fee_pct, 1) as fee_pct,
           coalesce(dr.iva_pct, 16) as iva_pct
      from base b
      left join lateral (
        select r.usd, r.usable_cbm, r.transit_days from public.freight_rates r
         where r.origin_port = b.fob_port and r.dest_port = v_dest
           and r.container_type = '40HC' and r.valid_from <= current_date
         order by r.valid_from desc limit 1) fr on true
      left join public.duty_rates dr on dr.hs_chapter = coalesce(left(b.hs_code, 2), b.cat_chapter)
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
         count(*) over ()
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
