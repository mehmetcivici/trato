-- Trato · iş mantığı ve başarım düzeltmeleri (6 Ara 2026).
-- Kaynak: docs/status/reviews/sql-logic.md (K1, Y1, Y3, Y4–Y7, O1–O4, O6–O8, D1–D4) + Realtime'da quotes.
-- Her madde supabase/tests/12_logic_fixes.test.sql ile önce yeniden üretildi, sonra düzeltildi.
-- İmzalar ve mevcut hata kodları değişmedi; JSON çıktılarına yalnız alan EKLENDİ.
-- Yeniden tanımlanan işlevlerin gövdesi canlı tanımdan (20261206000002/3 dahil) alındı.
-- Yeniden çalıştırılabilir (create or replace / if not exists / alter policy).
--
-- Kilit sırası (20261206000003 ile aynı): sipariş → konteyner → pay → konuşma.

-- ───────────────────────── 0) iş günü (O8) ─────────────────────────
-- Alıcıya dönük son tarihler (teklif geçerliliği, konteyner kesim günü) Caracas takvim günüyle.
-- Hız sınırı pencereleri kayan (now() - interval); bunlara dokunulmadı.
create or replace function private.business_today()
returns date
language sql stable parallel safe
set search_path = ''
as $$ select (now() at time zone 'America/Caracas')::date $$;

revoke execute on function private.business_today() from public;
grant execute on function private.business_today() to anon, authenticated, service_role;

-- ───────────────────────── 1) landed_calc (K1) ─────────────────────────
-- Eski: hacim bir 40HC'yi 0,001 m³ aşınca tam ikinci konteyner sayılıyordu (sofa 71 → 72 adet:
-- 453,63 → 593,46 $/adet). Yeni kural: tam konteynerler FCL + artan hacim için
-- min(artanın LCL bedeli, bir konteyner daha). LCL bedeli = 40HC oranının m³ payı (Ü1 kararı gelene dek).
-- Çıktı: basis 'lcl' (hiç tam konteyner yok) / 'fcl' (en az bir tam konteyner; artan LCL olabilir);
-- containers = kapladığı 40HC sayısı (tavan, eski anlam). EKLENEN alanlar: fcl_containers, lcl_cbm,
-- freight_fcl_usd, freight_lcl_usd (karma durumun dökümü).
create or replace function private.landed_calc(
  p_qty numeric, p_unit_price numeric, p_units_per_carton numeric, p_carton_cbm numeric,
  p_rate_usd numeric, p_usable_cbm numeric, p_duty_pct numeric, p_fee_pct numeric, p_iva_pct numeric)
returns jsonb
language plpgsql immutable parallel safe
set search_path = ''
as $$
declare
  v_goods      numeric := round(p_qty * p_unit_price, 2);
  v_cartons    numeric;
  v_cbm        numeric;
  v_basis      text;
  v_containers numeric;
  v_full       numeric;
  v_rest       numeric;
  v_fcl        numeric;
  v_lcl        numeric;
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
    v_containers := greatest(ceil(v_cbm / p_usable_cbm), 1);
    v_full := floor(v_cbm / p_usable_cbm);
    v_rest := v_cbm - v_full * p_usable_cbm;
    v_lcl  := round(p_rate_usd / p_usable_cbm * v_rest, 2);
    if v_rest > 0 and v_lcl >= p_rate_usd then
      -- artanı LCL göndermek bir konteyner daha tutmaktan pahalı: tam konteyner
      v_full := v_full + 1;
      v_rest := 0;
      v_lcl  := 0;
    end if;
    v_fcl     := round(v_full * p_rate_usd, 2);
    v_freight := v_fcl + v_lcl;
    v_basis   := case when v_full = 0 then 'lcl' else 'fcl' end;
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
    'cbm',              v_cbm,
    'basis',            v_basis,
    'containers',       v_containers,
    'container_share',  case when v_cbm is not null and coalesce(p_usable_cbm, 0) > 0 then round(v_cbm / p_usable_cbm, 3) end,
    'fcl_containers',   v_full,
    'lcl_cbm',          case when v_rest is not null then round(v_rest, 3) end,
    'freight_fcl_usd',  v_fcl,
    'freight_lcl_usd',  v_lcl,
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

-- ───────────────────────── 2) ortak kademe seçici (Y1) ─────────────────────────
-- Miktara uyan en yüksek eşikli kademe; miktar en düşük eşiğin altındaysa EN PAHALI kademe
-- (geçerli veride en düşük eşikli olanla aynı). Eski yedek "en düşük eşikli" idi ama kademeler
-- doğrudan price_tiers yazımıyla bozulabildiği için pahalı olan güvenli taraftır.
-- Tek satırlık küme döndüren SQL işlevi, SET yan tümcesi YOK: planlayıcı onu çağıran sorguya
-- satır içi açar (LATERAL alt sorgu) → list_products'ta satır başına işlev çağrısı maliyeti yok.
-- (Skaler + SET search_path sürümüyle 5 bin üründe landed_asc 150 → 235 ms, price_asc 16 → 33 ms
-- oluyordu.) Güvenlik: invoker (yetki yükseltmez), tüm adlar şema nitelikli; çağıranlar
-- (estimate_landed_cost, list_products) search_path = '' ile çalışır.
drop function if exists private.tier_price(uuid, numeric);   -- bu dosyanın ilk taslağındaki skaler sürüm
create or replace function private.tier_price_for(p_product uuid, p_qty numeric)
returns table (unit_price_usd numeric)
language sql stable parallel safe
as $$
  select coalesce(
    (select t.unit_price_usd from public.price_tiers t
      where t.product_id = p_product and t.min_qty <= p_qty
      order by t.min_qty desc limit 1),
    (select max(t.unit_price_usd) from public.price_tiers t where t.product_id = p_product))
$$;

revoke execute on function private.tier_price_for(uuid, numeric) from public;
grant execute on function private.tier_price_for(uuid, numeric) to anon, authenticated, service_role;

-- estimate_landed_cost: ortak seçici + uç miktar denetimi (D1: 1e12 → 22003, NaN → ham hata).
create or replace function public.estimate_landed_cost(p_product uuid, p_qty numeric default null, p_dest_port text default 'VELAG')
returns jsonb
language plpgsql stable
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
  if v_qty is null or v_qty = 'NaN'::numeric or v_qty <= 0 or v_qty >= 1e10 then
    raise exception 'invalid_qty' using errcode = '22023';
  end if;

  select tp.unit_price_usd into v_price from private.tier_price_for(v_p.id, v_qty) tp;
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

-- ───────────────────────── 3) list_products (Y1 + Y4) ─────────────────────────
-- landed_asc dışındaki sıralamalarda önce süz + sırala + LIMIT, indirilmiş maliyet (landed_calc,
-- vergi çözümü, kademe/görsel alt sorguları) yalnız sayfa satırları için. Toplam sayı
-- count(*) over () ile süzülmüş temel kümeden (işlev çağrısı yok). landed_asc tüm kümeyi
-- hesaplamak zorunda (önbellek tablosu ayrı iş, Y4-b). İmza ve sütunlar aynı.
create or replace function public.list_products(
  p_dest_port text default 'VELAG', p_query text default null, p_category text default null,
  p_supplier text default null, p_sort text default 'relevance', p_limit int default 24,
  p_offset int default 0, p_ids uuid[] default null)
returns table(id uuid, slug text, title jsonb, image_path text, category_id uuid, category_slug text,
              company_id uuid, company_name text, company_slug text, company_verification public.verification_status,
              company_region text, moq numeric, unit text, fob_port text, lead_time_days int,
              sample_available boolean, price_moq_usd numeric, price_best_usd numeric, landed_unit_usd numeric,
              freight_included boolean, dest_port text, transit_days int, created_at timestamptz, rank real,
              total_count bigint, duty_confidence text, company_avg_response_minutes int)
language plpgsql stable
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

  if v_sort = 'landed_asc' then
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
             tp.unit_price_usd as price_moq,
             (select min(t.unit_price_usd) from public.price_tiers t where t.product_id = b.id) as price_best,
             (select pi.path from public.product_images pi where pi.product_id = b.id order by pi.sort, pi.id limit 1) as img,
             fr.usd as rate_usd, fr.usable_cbm, fr.transit_days as transit,
             dr.duty_pct, dr.fee_pct, dr.iva_pct, dr.confidence as duty_conf
        from base b
        left join lateral private.tier_price_for(b.id, b.moq) tp on true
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
       -- navlun hariç tutarlar yapay olarak ucuz görünür: navlunu bilinenler önce
       not coalesce((k.lc ->> 'freight_included')::boolean, false) asc,
       (k.lc ->> 'per_unit_usd')::numeric asc nulls last,
       k.created_at desc, k.id
     limit v_limit offset v_off;
  else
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
       where (p.status = 'active' or p_ids is not null)
         and (p_ids is null or p.id = any(p_ids))
         and (v_tsq is null or p.search @@ v_tsq)
         and (p_category is null
              or c.slug = p_category or c.id::text = p_category
              or c.parent_id in (select pc.id from public.categories pc where pc.slug = p_category or pc.id::text = p_category))
         and (p_supplier is null or co.slug = p_supplier or co.id::text = p_supplier)
    ),
    page as (
      select x.*
        from (select b.*, count(*) over () as tot, sp.unit_price_usd as sort_price
                from base b
                left join lateral (select tp.unit_price_usd from private.tier_price_for(b.id, b.moq) tp
                                    where v_sort = 'price_asc') sp on true) x
       order by x.sort_price asc nulls last,
                case when v_sort = 'relevance' then x.rnk end desc,
                x.created_at desc, x.id
       limit v_limit offset v_off
    ),
    priced as (
      select pg.*,
             tp.unit_price_usd as price_moq,
             (select min(t.unit_price_usd) from public.price_tiers t where t.product_id = pg.id) as price_best,
             (select pi.path from public.product_images pi where pi.product_id = pg.id order by pi.sort, pi.id limit 1) as img,
             fr.usd as rate_usd, fr.usable_cbm, fr.transit_days as transit,
             dr.duty_pct, dr.fee_pct, dr.iva_pct, dr.confidence as duty_conf
        from page pg
        left join lateral private.tier_price_for(pg.id, pg.moq) tp on true
        left join lateral (
          select r.usd, r.usable_cbm, r.transit_days from public.freight_rates r
           where r.origin_port = pg.fob_port and r.dest_port = v_dest
             and r.container_type = '40HC' and r.valid_from <= current_date
           order by r.valid_from desc limit 1) fr on true
        left join lateral private.duty_resolve(pg.hs_code, pg.cat_chapter) dr on true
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
           k.tot,
           k.duty_conf,
           k.co_resp
      from calc k
     order by k.sort_price asc nulls last,
              case when v_sort = 'relevance' then k.rnk end desc,
              k.created_at desc, k.id;
  end if;
end $$;

-- ───────────────────────── 4) send_quote (Y3 + O8) ─────────────────────────
-- EXW/FOB'da navlun alıcıdadır: freight_usd > 0 → invalid_input (details 'freight_usd').
-- Sessizce 0'a çekilmez (istemciler zaten yalnız CFR/CIF'te navlun gönderiyor).
-- valid_until karşılaştırması iş günüyle (Caracas).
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
  v_today    date := private.business_today();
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
  v_valid    := coalesce(nullif(v_q ->> 'valid_until', '')::date, v_today + 14);
  if v_valid < v_today then
    raise exception 'invalid_valid_until' using errcode = '22023';
  end if;
  v_lead    := coalesce(nullif(v_q ->> 'lead_time_days', '')::int, 30);
  if v_lead < 0 then
    raise exception 'invalid_input' using errcode = '22023', detail = 'lead_time_days';
  end if;
  v_freight := coalesce(nullif(v_q ->> 'freight_usd', '')::numeric, 0);
  if v_freight < 0 or (v_freight > 0 and v_incoterm in ('EXW', 'FOB')) then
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

-- respond_quote: geçerlilik iş günüyle (O8). Gövde aksi hâlde aynı.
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
  if v_q.valid_until < private.business_today() then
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

-- ───────────────────────── 5) ödeme (O1, O2, O3) ─────────────────────────
-- report_payment: tutar ≤ (toplam − onaylı ödemeler) × 1,10 → aksi invalid_input ('amount_usd').
-- Sipariş durumu ödeme satırından ÖNCE güncellenir: payments_notify → notifications_enrich
-- güncel status'u okur (eskiden 'proforma_sent' taşıyordu).
create or replace function public.report_payment(p_order uuid, p_method public.payment_method, p_amount_usd numeric,
                                                 p_reference text default '', p_proof_path text default null)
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
  -- kalan bakiye (onaylı ödemeler düşülür) + %10 pay; sipariş satırı require_order'da kilitli
  if p_amount_usd = 'NaN'::numeric
     or round(p_amount_usd, 2) > round(greatest(v_order.total_usd - v_order.paid_usd, 0) * 1.10, 2) then
    raise exception 'invalid_input' using errcode = '22023', detail = 'amount_usd';
  end if;
  if p_method is null then
    raise exception 'invalid_input' using errcode = '22023', detail = 'method';
  end if;
  if p_proof_path is not null
     and (left(p_proof_path, 37) <> p_order::text || '/' or p_proof_path like '%..%') then
    raise exception 'invalid_attachment' using errcode = '22023';
  end if;

  if v_order.status = 'proforma_sent' then
    update public.orders set status = 'payment_reported' where id = p_order;
  end if;

  insert into public.payments (order_id, method, amount_usd, reference, proof_path, reported_by)
  values (p_order, p_method, round(p_amount_usd, 2), coalesce(p_reference, ''), p_proof_path, auth.uid())
  returning id into v_payment;

  if v_order.status = 'proforma_sent' then
    insert into public.order_events (order_id, status, note, attachment_path, actor_id)
    values (p_order, 'payment_reported', coalesce(p_reference, ''), p_proof_path, auth.uid());
    perform private.system_message(v_order.conversation_id, 'order_status:payment_reported', v_order.quote_id);
  end if;
  return v_payment;
end $$;

-- confirm_payment: sipariş (paid_usd + durum) ödeme onayından ÖNCE yazılır → payment_confirmed
-- bildirimi güncel status/paid_usd taşır. payment_confirmed eşiği (Y2/Ü3) DEĞİŞMEDİ: karar bekliyor.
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

  update public.orders
     set paid_usd = (select coalesce(sum(amount_usd), 0) from public.payments
                      where order_id = v_order.id and confirmed_at is not null) + v_pay.amount_usd,
         status   = case when status = 'payment_reported' then 'payment_confirmed'::public.order_status else status end
   where id = v_order.id;
  update public.payments set confirmed_by = auth.uid(), confirmed_at = now() where id = p_payment;

  if v_order.status = 'payment_reported' then
    insert into public.order_events (order_id, status, note, actor_id)
    values (v_order.id, 'payment_confirmed', '', auth.uid());
    perform private.system_message(v_order.conversation_id, 'order_status:payment_confirmed', v_order.quote_id);
  end if;
end $$;

-- orders_notify: payment_reported / payment_confirmed geçişlerinde karşı taraf zaten
-- payment_* bildirimini alıyor (payments_notify) → order_status bildirimi üretilmez (O3).
create or replace function private.orders_notify()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
begin
  if new.status is distinct from old.status
     and new.status not in ('payment_reported', 'payment_confirmed') then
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

-- ───────────────────────── 6) reserve_container_slot (O4, D2, O8) ─────────────────────────
-- Sipariş bağlanıyorsa: konteynerin çıkış limanı = teklifin çıkışı, teklifte varış varsa = konteynerin
-- varışı (aksi invalid_port, detail = siparişin uymayan limanı); ayrılan m³ ≥ siparişin m³'ü
-- (quotes.total_cbm; aksi invalid_cbm, detail = gereken m³). round(p_cbm, 3) = 0 → invalid_cbm
-- (eskiden ham CHECK hatası). Kesim günü iş günüyle. Kilit sırası 000003 ile aynı.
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
  v_q        record;
  v_slot     uuid;
begin
  if p_cbm is null or p_cbm = 'NaN'::numeric or round(p_cbm, 3) <= 0 then
    raise exception 'invalid_cbm' using errcode = '22023';
  end if;

  -- Kilit sırası: önce (kendi) sipariş, sonra konteyner. Başkasının siparişi kilitlenmez;
  -- yetki hatası aşağıda eskisi gibi döner.
  if p_order is not null then
    perform 1 from public.orders where id = p_order and buyer_company_id = v_me.id for update;
  end if;

  select * into v_c from public.shared_containers where id = p_container for update;
  if not found then
    raise exception 'container_not_found' using errcode = 'P0002';
  end if;
  if v_c.status <> 'open' or v_c.cutoff_date < private.business_today() then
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
    select q.origin_port, q.dest_port, q.total_cbm into v_q from public.quotes q where q.id = v_order.quote_id;
    if v_q.origin_port is distinct from v_c.origin_port then
      raise exception 'invalid_port' using errcode = '22023', detail = v_q.origin_port;
    end if;
    if v_q.dest_port is not null and v_q.dest_port <> v_c.dest_port then
      raise exception 'invalid_port' using errcode = '22023', detail = v_q.dest_port;
    end if;
    if coalesce(v_q.total_cbm, 0) > 0 and round(p_cbm, 3) < v_q.total_cbm then
      raise exception 'invalid_cbm' using errcode = '22023', detail = v_q.total_cbm::text;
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

-- ───────────────────────── 7) iş günü: bakım, bildirim zenginleştirme, konteyner panosu (O8, D3) ─────────────────────────
create or replace function public.run_maintenance()
returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  v_quotes int; v_rfqs int; v_closed int; v_notes int; v_events int; v_orphans int;
  v_today date := private.business_today();
begin
  update public.quotes set status = 'expired' where status = 'sent' and valid_until < v_today;
  get diagnostics v_quotes = row_count;

  update public.rfqs set status = 'expired' where status = 'open' and expires_at <= now();
  get diagnostics v_rfqs = row_count;

  update public.shared_containers set status = 'closed' where status = 'open' and cutoff_date < v_today;
  get diagnostics v_closed = row_count;

  insert into public.notifications (user_id, kind, payload)
  select distinct co.owner_id, 'container_closing',
         jsonb_build_object('container_id', sc.id, 'code', sc.code, 'cutoff_date', sc.cutoff_date)
    from public.shared_containers sc
    join public.container_slots s on s.container_id = sc.id and s.status <> 'cancelled'
    join public.companies co on co.id = s.buyer_company_id
   where sc.status = 'open' and sc.cutoff_date between v_today and v_today + 3
     and not exists (select 1 from public.notifications n
                      where n.user_id = co.owner_id and n.kind = 'container_closing'
                        and n.payload ->> 'container_id' = sc.id::text);
  get diagnostics v_notes = row_count;

  delete from private.rate_events where created_at < now() - interval '2 days';
  get diagnostics v_events = row_count;

  v_orphans := private.purge_catalog_orphans(interval '24 hours', 1000);

  -- catalog_orphans_purged yalnız silme olduysa yazılır (önceki dönüş biçimi korunur).
  return jsonb_build_object('quotes_expired', v_quotes, 'rfqs_expired', v_rfqs,
                            'containers_closed', v_closed, 'container_notices', v_notes,
                            'rate_events_purged', v_events)
         || case when v_orphans > 0 then jsonb_build_object('catalog_orphans_purged', v_orphans) else '{}'::jsonb end;
end $$;

-- D3: tekil "container_closing" denetimi jsonb üstünden tam tarama yapıyordu.
create index if not exists notifications_container_closing
  on public.notifications (user_id, (payload ->> 'container_id')) where kind = 'container_closing';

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
                                   'cutoff_date', r.cutoff_date, 'days_to_cutoff', r.cutoff_date - private.business_today(),
                                   'my_reserved_cbm', (select coalesce(sum(s.cbm), 0) from public.container_slots s
                                                        where s.container_id = r.id and s.status <> 'cancelled'
                                                          and s.buyer_company_id = v_me));
    end if;
  end if;

  new.payload := e || p;   -- üretenin yazdığı anahtarlar önceliklidir
  return new;
end $$;

-- container_board: days_to_cutoff iş günüyle; diğer sütunlar birebir aynı.
create or replace view public.container_board with (security_barrier = true) as
 select sc.id,
    sc.code,
    sc.origin_port,
    op.name as origin_name,
    sc.dest_port,
    dp.name as dest_name,
    sc.container_type,
    sc.capacity_cbm,
    sc.freight_usd,
    round(sc.freight_usd / sc.capacity_cbm, 2) as freight_per_cbm_usd,
    sc.cutoff_date,
    sc.etd,
    sc.eta,
    sc.eta - sc.etd as transit_days,
    sc.cutoff_date - private.business_today() as days_to_cutoff,
    sc.status,
    sc.reserved_cbm,
    greatest(sc.capacity_cbm - sc.reserved_cbm, 0::numeric) as available_cbm,
    round(100::numeric * sc.reserved_cbm / sc.capacity_cbm, 1) as fill_pct,
    coalesce(s.participants, 0::bigint)::integer as participants,
    coalesce(s.my_cbm, 0::numeric) as my_reserved_cbm,
    coalesce(s.slices, '[]'::jsonb) as slices
   from public.shared_containers sc
     join public.ports op on op.code = sc.origin_port
     join public.ports dp on dp.code = sc.dest_port
     left join lateral ( select count(distinct sl.buyer_company_id) as participants,
            sum(sl.cbm) filter (where sl.buyer_company_id = (( select public.current_company_id() as current_company_id))) as my_cbm,
            jsonb_agg(jsonb_build_object('cbm', sl.cbm, 'mine', coalesce(sl.buyer_company_id = (( select public.current_company_id() as current_company_id)), false)) order by sl.created_at, sl.id) as slices
           from public.container_slots sl
          where sl.container_id = sc.id and sl.status <> 'cancelled'::public.slot_status) s on true
  where sc.status <> 'cancelled'::public.container_status;

-- ───────────────────────── 8) RLS: satır başına işlev yerine tek seferlik küme (Y5, O6) ─────────────────────────
-- Küme işlevleri security definer: anon'un conversations okuma yetkisi olmadığı için politika
-- alt sorgusu doğrudan tabloya bakamaz. "x in (select f())" ilişkisizdir → planlayıcı f'yi bir kez
-- çalıştırır (hashed SubPlan / semi-join). Eski yardımcılar (is_counterpart_of …) yerinde kalır.
create or replace function private.my_conversation_ids()
returns setof uuid
language sql stable security definer
set search_path = ''
as $$
  select c.id from public.conversations c
   where (select public.current_company_id()) in (c.buyer_company_id, c.supplier_company_id)
$$;

create or replace function private.my_order_ids()
returns setof uuid
language sql stable security definer
set search_path = ''
as $$
  select o.id from public.orders o
   where (select public.current_company_id()) in (o.buyer_company_id, o.supplier_company_id)
$$;

create or replace function private.my_counterpart_company_ids()
returns setof uuid
language sql stable security definer
set search_path = ''
as $$
  select c.supplier_company_id from public.conversations c where c.buyer_company_id = (select public.current_company_id())
  union
  select c.buyer_company_id from public.conversations c where c.supplier_company_id = (select public.current_company_id())
$$;

create or replace function private.my_counterpart_profile_ids()
returns setof uuid
language sql stable security definer
set search_path = ''
as $$
  select co.owner_id from public.companies co
   where co.owner_id is not null
     and co.id in (select private.my_counterpart_company_ids())
$$;

revoke execute on function private.my_conversation_ids(), private.my_order_ids(),
  private.my_counterpart_company_ids(), private.my_counterpart_profile_ids() from public;
grant execute on function private.my_counterpart_company_ids(), private.my_counterpart_profile_ids()
  to anon, authenticated, service_role;
revoke execute on function private.my_conversation_ids(), private.my_order_ids() from anon;
grant execute on function private.my_conversation_ids(), private.my_order_ids()
  to authenticated, service_role;

alter policy messages_select on public.messages
  using (conversation_id in (select private.my_conversation_ids()));

alter policy companies_select on public.companies
  using ((kind = 'supplier'::public.company_kind)
         or (owner_id = (select auth.uid()))
         or (select public.is_admin())
         or (id in (select private.my_counterpart_company_ids())));

alter policy profiles_select on public.profiles
  using ((id = (select auth.uid()))
         or (select public.is_admin())
         or (id in (select private.my_counterpart_profile_ids())));

alter policy rfqs_select on public.rfqs
  using ((buyer_company_id = (select public.current_company_id()))
         or (select public.is_admin())
         or (buyer_company_id in (select private.my_counterpart_company_ids())));

-- Depolama: klasör adı (metin) kullanıcının konuşma/sipariş kimlikleriyle (metin) karşılaştırılır —
-- eski c.id::text = $1 karşılaştırması her nesnede tam tarama yapıyordu. Anlam aynı (metin eşitliği).
alter policy chat_read on storage.objects
  using (bucket_id = 'chat' and (storage.foldername(name))[1] in (select x::text from private.my_conversation_ids() x));
alter policy chat_insert on storage.objects
  with check (bucket_id = 'chat' and (storage.foldername(name))[1] in (select x::text from private.my_conversation_ids() x));
alter policy docs_read on storage.objects
  using (bucket_id = 'docs' and (storage.foldername(name))[1] in (select x::text from private.my_order_ids() x));
alter policy docs_insert on storage.objects
  with check (bucket_id = 'docs' and (storage.foldername(name))[1] in (select x::text from private.my_order_ids() x));

-- Eski metin yardımcıları (başka yerde çağrılırsa) dizin kullansın; büyük harfli/bozuk metin eskisi gibi eşleşmez.
create or replace function private.is_conversation_participant_text(p_conversation text)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select p_conversation ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
     and exists (
    select 1 from public.conversations c
    where c.id = p_conversation::uuid
      and (select public.current_company_id()) in (c.buyer_company_id, c.supplier_company_id))
$$;

create or replace function private.is_order_participant_text(p_order text)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select p_order ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
     and exists (
    select 1 from public.orders o
    where o.id = p_order::uuid
      and (select public.current_company_id()) in (o.buyer_company_id, o.supplier_company_id))
$$;

-- ───────────────────────── 9) yanıt süresi artımlı (Y6) ─────────────────────────
-- Her yanıt bir örnek satırıdır; ortalama son 180 gündeki son 200 örnekten (eski tanımla aynı).
-- Yanıt mesajında yalnız bu yanıtın süresi bulunur (iki dizin araması) + 200 satırlık ortalama.
-- recalc_response_minutes(şirket) tam yeniden kurulumdur (refresh_conversation_stats / tohum).
create table if not exists private.response_samples (
  company_id      uuid not null references public.companies on delete cascade,
  responded_at    timestamptz not null,
  conversation_id uuid not null references public.conversations on delete cascade,
  minutes         numeric not null,
  primary key (company_id, responded_at, conversation_id)
);
create index if not exists response_samples_conversation on private.response_samples (conversation_id);
revoke all on private.response_samples from public, anon, authenticated;

create or replace function private.response_avg_refresh(p_company uuid)
returns void
language sql security definer
set search_path = ''
as $$
  update public.companies c
     set avg_response_minutes = s.v
    from (select round(avg(x.minutes))::int as v
            from (select r.minutes from private.response_samples r
                   where r.company_id = p_company and r.responded_at > now() - interval '180 days'
                   order by r.responded_at desc limit 200) x) s
   where c.id = p_company and c.avg_response_minutes is distinct from s.v;
$$;

create or replace function private.recalc_response_minutes(p_company uuid)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_owner uuid := private.company_owner(p_company);
begin
  delete from private.response_samples where company_id = p_company;
  insert into private.response_samples (company_id, responded_at, conversation_id, minutes)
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
  )
  select p_company, b.t0, b.conversation_id, extract(epoch from (b.t0 - a.t0)) / 60.0
    from starts a
    join starts b on b.conversation_id = a.conversation_id and b.island = a.island + 1
   where not a.mine and b.mine
  on conflict do nothing;

  perform private.response_avg_refresh(p_company);
end $$;

-- Tek yanıtın kaydı: gönderenin bu konuşmadaki önceki mesajından sonra karşı tarafın yazdığı
-- ilk mesaj = karşı tarafın kesintisiz dizisinin başı.
create or replace function private.record_response(p_conversation uuid, p_company uuid, p_sender uuid,
                                                   p_message uuid, p_at timestamptz)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_mine timestamptz;
  v_t0   timestamptz;
begin
  select m.created_at into v_mine
    from public.messages m
   where m.sender_id = p_sender and m.conversation_id = p_conversation
     and m.id <> p_message and m.created_at <= p_at
   order by m.created_at desc limit 1;

  select m.created_at into v_t0
    from public.messages m
   where m.conversation_id = p_conversation
     and m.created_at <= p_at and (v_mine is null or m.created_at > v_mine)
     and m.sender_id is not null and m.sender_id <> p_sender
   order by m.created_at asc limit 1;

  if v_t0 is null then
    return;
  end if;
  insert into private.response_samples (company_id, responded_at, conversation_id, minutes)
  values (p_company, p_at, p_conversation, extract(epoch from (p_at - v_t0)) / 60.0)
  on conflict do nothing;
  perform private.response_avg_refresh(p_company);
end $$;

revoke execute on function private.response_avg_refresh(uuid), private.recalc_response_minutes(uuid),
  private.record_response(uuid, uuid, uuid, uuid, timestamptz) from public, anon, authenticated;

-- Gövde 20261206000003 ile aynı; yalnız yanıt süresi bloğu artımlı kayda çevrildi.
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
  select * into v_conv from public.conversations where id = new.conversation_id for no key update;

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

  -- Yanıt süresi: önceki insan mesajı karşı taraftansa bu yanıtı örnek olarak kaydet (artımlı).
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
      perform private.record_response(
        new.conversation_id,
        case v_side when 'buyer' then v_conv.buyer_company_id else v_conv.supplier_company_id end,
        new.sender_id, new.id, new.created_at);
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

-- ───────────────────────── 10) dizinler (Y7, O7, D4) ─────────────────────────
create index if not exists quotes_supplier     on public.quotes (supplier_company_id, created_at desc);
create index if not exists quotes_buyer        on public.quotes (buyer_company_id, created_at desc);
create index if not exists messages_product    on public.messages (product_id) where product_id is not null;
create index if not exists messages_rfq        on public.messages (rfq_id) where rfq_id is not null;
-- sender_id önde: FK (SET NULL) silme araması + yanıt süresi için "gönderenin bu konuşmadaki son mesajı"
create index if not exists messages_sender     on public.messages (sender_id, conversation_id, created_at);
create index if not exists quote_items_product on public.quote_items (product_id) where product_id is not null;
create index if not exists favorites_product   on public.favorites (product_id);
create index if not exists orders_container    on public.orders (container_id) where container_id is not null;
create index if not exists orders_conversation on public.orders (conversation_id);
-- UNIQUE (origin_port, dest_port, container_type, valid_from) diziniyle aynı sütunlar (geriye taranır).
drop index if exists public.freight_rates_lookup;

-- Mevcut verideki yanıt süresi örneklerini kur (tohumsuz sıfırdan kurulumda boş geçer).
do $$
declare r record;
begin
  for r in select c.id from public.companies c
            where exists (select 1 from public.conversations v where c.id in (v.buyer_company_id, v.supplier_company_id))
              and not exists (select 1 from private.response_samples s where s.company_id = c.id)
  loop
    perform private.recalc_response_minutes(r.id);
  end loop;
end $$;

-- ───────────────────────── 11) Realtime: quotes ─────────────────────────
-- Web sohbeti aynı kanalda quotes UPDATE dinliyor; tablo yayında olmayınca kanalın tamamı
-- reddediliyordu. quotes_select RLS yalnız iki tarafı gösterir (postgres_changes buna tabi).
do $$
begin
  if not exists (select 1 from pg_publication_tables
                  where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'quotes') then
    alter publication supabase_realtime add table public.quotes;
  end if;
end $$;
