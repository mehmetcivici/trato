-- Trato · tedarikçi: atomik ürün kaydı, yetim katalog yüklemeleri, payments realtime, resolve_duty.
-- Yeniden çalıştırılabilir (create or replace / if not exists / koşullu yayın ekleme).
--
-- 1) public.save_product(p_id, p_product, p_tiers, p_images) → jsonb {id, slug, status, removed_paths}
--    Ürün + fiyat kademeleri + görsel kayıtları TEK işlemde yazılır (hata → hiçbiri yazılmaz).
--    Kademeler ve görseller tam liste olarak gelir ve eşitlenir: listede olmayan silinir.
--    Görsel sırası = dizideki sıra; ilk görsel (sort 0) kapaktır. Silinen görsellerin yolları
--    `removed_paths` ile döner (istemci depodan en iyi çabayla siler; kalırsa 3. madde temizler).
-- 2) private.catalog_orphans(...) + run_maintenance adımı: ürün görseline bağlı olmayan, 24 saatten
--    eski, kullanıcı yüklemesi (owner_id dolu; tohum yükleyicisi service role → sahipsiz) catalog
--    nesneleri — yalnız tedarikçi şirket önekinde (`<supplier_company_id>/…`).
-- 3) payments → supabase_realtime (RLS: payments_select = siparişin iki tarafı).
-- 4) public.resolve_duty(p_hs_code, p_category) → jsonb: private.duty_resolve'u çağırır
--    (estimate_landed_cost ve list_products ile aynı tek kaynak).

-- ───────────────────────── yardımcılar ─────────────────────────

-- jsonb sayı alanı: yok/null → null; JSON sayısı değilse invalid_input (detail = alan adı).
create or replace function private.jnum(p jsonb, k text)
returns numeric
language plpgsql immutable
set search_path = ''
as $$
begin
  if p is null or p -> k is null or jsonb_typeof(p -> k) = 'null' then
    return null;
  end if;
  if jsonb_typeof(p -> k) <> 'number' then
    raise exception 'invalid_input' using errcode = '22023', detail = k;
  end if;
  return (p ->> k)::numeric;
end $$;

-- Çok dilli metin alanı {es,tr,en}: yalnız bu anahtarlar, değerler dize ve ≤ p_max karakter;
-- p_require_tr → tr boş olamaz. Boş değerler atılır. Hata: invalid_input (detail = p_field).
create or replace function private.l10n_clean(p jsonb, p_field text, p_max int, p_require_tr boolean)
returns jsonb
language plpgsql immutable
set search_path = ''
as $$
declare
  v_out jsonb := '{}'::jsonb;
  v_key text;
  v_val jsonb;
begin
  if p is null or jsonb_typeof(p) = 'null' then
    p := '{}'::jsonb;
  end if;
  if jsonb_typeof(p) <> 'object' then
    raise exception 'invalid_input' using errcode = '22023', detail = p_field;
  end if;
  for v_key, v_val in select * from jsonb_each(p) loop
    if v_key not in ('es', 'tr', 'en') or jsonb_typeof(v_val) not in ('string', 'null') then
      raise exception 'invalid_input' using errcode = '22023', detail = p_field;
    end if;
    if jsonb_typeof(v_val) = 'string' and btrim(v_val #>> '{}') <> '' then
      if char_length(btrim(v_val #>> '{}')) > p_max then
        raise exception 'invalid_input' using errcode = '22023', detail = p_field;
      end if;
      v_out := v_out || jsonb_build_object(v_key, btrim(v_val #>> '{}'));
    end if;
  end loop;
  if p_require_tr and coalesce(v_out ->> 'tr', '') = '' then
    raise exception 'invalid_input' using errcode = '22023', detail = p_field;
  end if;
  return v_out;
end $$;

-- Ürün adresi: başlıktan (es → tr → en) sade ad (≤60) + 6 hane rastgele ek.
create or replace function private.product_slug(p_title jsonb)
returns text
language sql volatile
set search_path = ''
as $$
  select coalesce(
           nullif(rtrim(left(coalesce(private.slugify(coalesce(nullif(btrim(p_title ->> 'es'), ''),
                                                                nullif(btrim(p_title ->> 'tr'), ''),
                                                                nullif(btrim(p_title ->> 'en'), ''))), ''), 60), '-'), ''),
           'producto')
         || '-' || left(replace(gen_random_uuid()::text, '-', ''), 6)
$$;

-- ───────────────────────── 1) save_product ─────────────────────────
-- p_id: null → yeni ürün; dolu → kendi şirketinin ürünü (değilse product_not_found).
-- p_product: {category_id, title{es,tr,en}, description{…}, specs[{k{…},v}], hs_code, unit, moq,
--             fob_port, lead_time_days, units_per_carton, carton_cbm, carton_kg, sample_available, status}
-- p_tiers:   [{min_qty, unit_price_usd}]  — miktar artan, fiyat azalan, ilk = MOQ, en çok 10
-- p_images:  ["<company_id>/….jpg", …]    — sıra = gösterim sırası, ilk = kapak, en çok 12
-- Hatalar (web formuyla aynı kodlar): not_authenticated, not_onboarded, not_supplier, product_not_found,
--   no_price (yayında ama kademe yok), invalid_input (detail = alan: title, description, specs, category_id,
--   hs_code, unit, moq, fob_port, lead_time_days, units_per_carton, carton_cbm, carton_kg, status,
--   price_tiers, images). Kısıt ihlali (23514 vb.) olduğu gibi yükselir.

create or replace function public.save_product(
  p_id      uuid,
  p_product jsonb,
  p_tiers   jsonb default '[]'::jsonb,
  p_images  jsonb default '[]'::jsonb
)
returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  v_me      public.companies := private.require_company('supplier');
  v_p       jsonb := coalesce(p_product, '{}'::jsonb);
  v_tiers   jsonb := coalesce(p_tiers, '[]'::jsonb);
  v_imgs    jsonb := coalesce(p_images, '[]'::jsonb);
  v_id      uuid;
  v_slug    text;
  v_title   jsonb;
  v_desc    jsonb;
  v_specs   jsonb := '[]'::jsonb;
  v_spec    jsonb;
  v_cat     uuid;
  v_hs      text;
  v_unit    text;
  v_moq     numeric;
  v_port    text;
  v_lead    numeric;
  v_upc     numeric;
  v_cbm     numeric;
  v_kg      numeric;
  v_sample  boolean;
  v_status  public.product_status;
  v_t       jsonb;
  v_q       numeric;
  v_pr      numeric;
  v_qs      numeric[] := '{}';
  v_ps      numeric[] := '{}';
  v_img     jsonb;
  v_path    text;
  v_paths   text[] := '{}';
  v_removed text[];
  v_try     int := 0;
begin
  if public.current_account_role() is distinct from 'supplier' then
    raise exception 'not_supplier' using errcode = '42501';
  end if;
  if jsonb_typeof(v_p) <> 'object' then
    raise exception 'invalid_input' using errcode = '22023', detail = 'product';
  end if;

  -- ── alanlar ──
  v_title := private.l10n_clean(v_p -> 'title', 'title', 160, true);
  v_desc  := private.l10n_clean(v_p -> 'description', 'description', 4000, false);

  if v_p -> 'specs' is not null and jsonb_typeof(v_p -> 'specs') <> 'null' then
    if jsonb_typeof(v_p -> 'specs') <> 'array' or jsonb_array_length(v_p -> 'specs') > 30 then
      raise exception 'invalid_input' using errcode = '22023', detail = 'specs';
    end if;
    for v_spec in select * from jsonb_array_elements(v_p -> 'specs') loop
      if jsonb_typeof(v_spec) <> 'object' or jsonb_typeof(v_spec -> 'v') is distinct from 'string'
         or btrim(v_spec ->> 'v') = '' or char_length(v_spec ->> 'v') > 200 then
        raise exception 'invalid_input' using errcode = '22023', detail = 'specs';
      end if;
      v_specs := v_specs || jsonb_build_array(jsonb_build_object(
        'k', private.l10n_clean(v_spec -> 'k', 'specs', 80, true),
        'v', btrim(v_spec ->> 'v')));
    end loop;
  end if;

  begin
    v_cat := nullif(v_p ->> 'category_id', '')::uuid;
  exception when invalid_text_representation then
    raise exception 'invalid_input' using errcode = '22023', detail = 'category_id';
  end;
  if v_cat is null or not exists (select 1 from public.categories c where c.id = v_cat) then
    raise exception 'invalid_input' using errcode = '22023', detail = 'category_id';
  end if;

  v_hs := nullif(regexp_replace(coalesce(v_p ->> 'hs_code', ''), '[[:space:].-]', '', 'g'), '');
  if v_hs is not null and v_hs !~ '^[0-9]{4,12}$' then
    raise exception 'invalid_input' using errcode = '22023', detail = 'hs_code';
  end if;

  v_unit := coalesce(nullif(v_p ->> 'unit', ''), 'pcs');
  if v_unit not in ('pcs', 'kg', 'm2', 'm', 'set', 'box', 'ton') then
    raise exception 'invalid_input' using errcode = '22023', detail = 'unit';
  end if;

  v_moq := private.jnum(v_p, 'moq');
  if v_moq is null or v_moq <= 0 or v_moq >= 1e10 then
    raise exception 'invalid_input' using errcode = '22023', detail = 'moq';
  end if;
  v_moq := round(v_moq, 2);
  if v_moq <= 0 then
    raise exception 'invalid_input' using errcode = '22023', detail = 'moq';
  end if;

  v_port := v_p ->> 'fob_port';
  if v_port is null or not exists (select 1 from public.ports pt where pt.code = v_port and pt.role = 'origin') then
    raise exception 'invalid_input' using errcode = '22023', detail = 'fob_port';
  end if;

  v_lead := private.jnum(v_p, 'lead_time_days');
  if v_lead is null or v_lead <> trunc(v_lead) or v_lead < 0 or v_lead > 365 then
    raise exception 'invalid_input' using errcode = '22023', detail = 'lead_time_days';
  end if;

  v_upc := private.jnum(v_p, 'units_per_carton');
  if v_upc is not null and (v_upc <= 0 or v_upc >= 1e8) then
    raise exception 'invalid_input' using errcode = '22023', detail = 'units_per_carton';
  end if;
  v_cbm := private.jnum(v_p, 'carton_cbm');
  if v_cbm is not null and (v_cbm <= 0 or v_cbm >= 1e4) then
    raise exception 'invalid_input' using errcode = '22023', detail = 'carton_cbm';
  end if;
  v_kg := private.jnum(v_p, 'carton_kg');
  if v_kg is not null and (v_kg <= 0 or v_kg >= 1e6) then
    raise exception 'invalid_input' using errcode = '22023', detail = 'carton_kg';
  end if;

  if v_p -> 'sample_available' is not null and jsonb_typeof(v_p -> 'sample_available') not in ('boolean', 'null') then
    raise exception 'invalid_input' using errcode = '22023', detail = 'sample_available';
  end if;
  v_sample := coalesce((v_p ->> 'sample_available')::boolean, false);

  if coalesce(v_p ->> 'status', 'draft') not in ('draft', 'active', 'paused') then
    raise exception 'invalid_input' using errcode = '22023', detail = 'status';
  end if;
  v_status := coalesce(v_p ->> 'status', 'draft')::public.product_status;

  -- ── kademeler: miktar artan, fiyat azalan, ilk = MOQ ──
  if jsonb_typeof(v_tiers) <> 'array' or jsonb_array_length(v_tiers) > 10 then
    raise exception 'invalid_input' using errcode = '22023', detail = 'price_tiers';
  end if;
  for v_t in select * from jsonb_array_elements(v_tiers) loop
    if jsonb_typeof(v_t) <> 'object' then
      raise exception 'invalid_input' using errcode = '22023', detail = 'price_tiers';
    end if;
    v_q  := round(private.jnum(v_t, 'min_qty'), 2);
    v_pr := round(private.jnum(v_t, 'unit_price_usd'), 4);
    if v_q is null or v_pr is null or v_q <= 0 or v_pr <= 0 or v_q >= 1e10 or v_pr >= 1e8
       or (cardinality(v_qs) = 0 and v_q <> v_moq)
       or (cardinality(v_qs) > 0 and (v_q <= v_qs[cardinality(v_qs)] or v_pr >= v_ps[cardinality(v_ps)])) then
      raise exception 'invalid_input' using errcode = '22023', detail = 'price_tiers';
    end if;
    v_qs := v_qs || v_q;
    v_ps := v_ps || v_pr;
  end loop;
  if v_status = 'active' and cardinality(v_qs) = 0 then
    raise exception 'no_price' using errcode = 'P0001';
  end if;

  -- ── görseller: yalnız yol listesi (tekil, ≤12) ──
  if jsonb_typeof(v_imgs) <> 'array' or jsonb_array_length(v_imgs) > 12 then
    raise exception 'invalid_input' using errcode = '22023', detail = 'images';
  end if;
  for v_img in select * from jsonb_array_elements(v_imgs) loop
    if jsonb_typeof(v_img) <> 'string' then
      raise exception 'invalid_input' using errcode = '22023', detail = 'images';
    end if;
    v_path := v_img #>> '{}';
    if v_path = any(v_paths) then
      raise exception 'invalid_input' using errcode = '22023', detail = 'images';
    end if;
    v_paths := v_paths || v_path;
  end loop;

  -- ── ürün satırı ──
  if p_id is null then
    v_id := gen_random_uuid();
    loop
      v_slug := private.product_slug(v_title);
      begin
        insert into public.products (id, company_id, category_id, slug, title, description, specs, hs_code, unit, moq,
                                     fob_port, lead_time_days, units_per_carton, carton_cbm, carton_kg,
                                     sample_available, status)
        values (v_id, v_me.id, v_cat, v_slug, v_title, v_desc, v_specs, v_hs, v_unit, v_moq,
                v_port, v_lead::int, v_upc, v_cbm, v_kg, v_sample, v_status);
        exit;
      exception when unique_violation then
        v_try := v_try + 1;
        if v_try >= 5 then
          raise exception 'duplicate' using errcode = '23505', detail = 'slug';
        end if;
      end;
    end loop;
  else
    select p.slug into v_slug from public.products p
     where p.id = p_id and p.company_id = v_me.id
       for update;
    if not found then
      raise exception 'product_not_found' using errcode = 'P0002';
    end if;
    v_id := p_id;
    update public.products
       set category_id = v_cat, title = v_title, description = v_desc, specs = v_specs, hs_code = v_hs,
           unit = v_unit, moq = v_moq, fob_port = v_port, lead_time_days = v_lead::int,
           units_per_carton = v_upc, carton_cbm = v_cbm, carton_kg = v_kg,
           sample_available = v_sample, status = v_status
     where id = v_id;
  end if;

  -- Yeni görsel: kendi şirket öneki, '..' yok ve catalog kovasında gerçekten var.
  -- Üründe zaten kayıtlı yol (önek ne olursa olsun) korunabilir.
  foreach v_path in array v_paths loop
    if not exists (select 1 from public.product_images pi where pi.product_id = v_id and pi.path = v_path)
       and (v_path not like v_me.id::text || '/%'
            or v_path like '%..%'
            or char_length(v_path) > 512
            or not exists (select 1 from storage.objects o where o.bucket_id = 'catalog' and o.name = v_path)) then
      raise exception 'invalid_input' using errcode = '22023', detail = 'images';
    end if;
  end loop;

  -- ── kademeleri eşitle ──
  delete from public.price_tiers t where t.product_id = v_id and t.min_qty <> all (v_qs);
  insert into public.price_tiers (product_id, min_qty, unit_price_usd)
  select v_id, u.q, u.p from unnest(v_qs, v_ps) as u(q, p)
  on conflict (product_id, min_qty) do update set unit_price_usd = excluded.unit_price_usd
   where public.price_tiers.unit_price_usd is distinct from excluded.unit_price_usd;

  -- ── görselleri eşitle (sort = dizideki sıra; 0 = kapak) ──
  with gone as (
    delete from public.product_images pi
     where pi.product_id = v_id and pi.path <> all (v_paths)
    returning pi.path)
  select coalesce(array_agg(path order by path), '{}') into v_removed from gone;

  update public.product_images pi
     set sort = u.ord - 1
    from unnest(v_paths) with ordinality as u(path, ord)
   where pi.product_id = v_id and pi.path = u.path and pi.sort is distinct from (u.ord - 1)::int;

  insert into public.product_images (product_id, path, sort)
  select v_id, u.path, (u.ord - 1)::int
    from unnest(v_paths) with ordinality as u(path, ord)
   where not exists (select 1 from public.product_images pi where pi.product_id = v_id and pi.path = u.path);

  return jsonb_build_object('id', v_id, 'slug', v_slug, 'status', v_status, 'removed_paths', to_jsonb(v_removed));
end $$;

revoke execute on function public.save_product(uuid, jsonb, jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.save_product(uuid, jsonb, jsonb, jsonb) to authenticated, service_role;
revoke execute on function private.jnum(jsonb, text), private.l10n_clean(jsonb, text, int, boolean),
  private.product_slug(jsonb) from public, anon, authenticated;
grant execute on function private.jnum(jsonb, text), private.l10n_clean(jsonb, text, int, boolean),
  private.product_slug(jsonb) to service_role;

-- ───────────────────────── 2) yetim katalog yüklemeleri ─────────────────────────
-- Aday küme (SELECT ile doğrulanabilir): catalog kovası, ilk klasör bir TEDARİKÇİ şirket kimliği,
-- kullanıcı yüklemesi (owner_id dolu — tohum yükleyicisi service role ile sahipsiz yükler),
-- p_min_age'den eski, ne kendisi ne de (…-thumb.<uzantı> ise) tam boy eşi bir product_images yolu.

create index if not exists product_images_path on public.product_images (path);

create or replace function private.catalog_orphans(
  p_min_age interval default interval '24 hours',
  p_limit   int      default 1000
)
returns table (id uuid, name text, owner_id text, created_at timestamptz)
language sql stable security definer
set search_path = ''
as $$
  select o.id, o.name, o.owner_id, o.created_at
    from storage.objects o
    join public.companies c
      on c.kind = 'supplier' and c.id::text = split_part(o.name, '/', 1)
   where o.bucket_id = 'catalog'
     and o.owner_id is not null
     and o.created_at < now() - p_min_age
     and not exists (
       select 1 from public.product_images pi
        where pi.path = o.name
           or pi.path = regexp_replace(o.name, '-thumb(\.[A-Za-z0-9]+)$', '\1'))
   order by o.created_at
   limit greatest(coalesce(p_limit, 1000), 0)
$$;
revoke execute on function private.catalog_orphans(interval, int) from public, anon, authenticated;
grant execute on function private.catalog_orphans(interval, int) to service_role;

-- Silme: storage.protect_delete doğrudan silmeyi engeller; yalnız bu işlem içinde açılır.
-- NOT: satır silinir, depolama arka ucundaki (dosya/S3) bayt Storage API kullanılmadığı için kalır;
-- nesne artık API'den sunulmaz ve listelenmez.
create or replace function private.purge_catalog_orphans(
  p_min_age interval default interval '24 hours',
  p_limit   int      default 1000
)
returns int
language plpgsql security definer
set search_path = ''
as $$
declare
  v_n int;
begin
  perform set_config('storage.allow_delete_query', 'true', true);
  delete from storage.objects o
   using private.catalog_orphans(p_min_age, p_limit) x
   where o.id = x.id;
  get diagnostics v_n = row_count;
  perform set_config('storage.allow_delete_query', 'false', true);
  return v_n;
end $$;
revoke execute on function private.purge_catalog_orphans(interval, int) from public, anon, authenticated;
grant execute on function private.purge_catalog_orphans(interval, int) to service_role;

-- run_maintenance: 20261205000013 ile aynı adımlar + yetim katalog temizliği (catalog_orphans_purged).
create or replace function public.run_maintenance()
returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  v_quotes int; v_rfqs int; v_closed int; v_notes int; v_events int; v_orphans int;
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

  v_orphans := private.purge_catalog_orphans(interval '24 hours', 1000);

  -- catalog_orphans_purged yalnız silme olduysa yazılır (önceki dönüş biçimi korunur).
  return jsonb_build_object('quotes_expired', v_quotes, 'rfqs_expired', v_rfqs,
                            'containers_closed', v_closed, 'container_notices', v_notes,
                            'rate_events_purged', v_events)
         || case when v_orphans > 0 then jsonb_build_object('catalog_orphans_purged', v_orphans) else '{}'::jsonb end;
end $$;

revoke execute on function public.run_maintenance() from public, anon, authenticated;
grant execute on function public.run_maintenance() to service_role;

-- ───────────────────────── 3) payments realtime ─────────────────────────
-- postgres_changes RLS'e tabidir: payments_select (siparişin iki tarafı) zaten tanımlı.
do $$
begin
  if not exists (select 1 from pg_publication_tables
                  where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'payments') then
    alter publication supabase_realtime add table public.payments;
  end if;
end $$;

-- ───────────────────────── 4) resolve_duty ─────────────────────────
-- Herkese açık: GTİP (nokta/boşluk/tire atılır, 4–12 hane) ve isteğe bağlı kategori (GTİP yoksa
-- fasıl için). Çözüm private.duty_resolve'dadır (tek kaynak): hs öneki → fasıl → varsayılan.

create or replace function public.resolve_duty(p_hs_code text, p_category uuid default null)
returns jsonb
language plpgsql stable security invoker
set search_path = ''
as $$
declare
  v_hs text := nullif(regexp_replace(coalesce(p_hs_code, ''), '[[:space:].-]', '', 'g'), '');
  v_ch text;
  r    record;
begin
  if v_hs is not null and v_hs !~ '^[0-9]{4,12}$' then
    raise exception 'invalid_input' using errcode = '22023', detail = 'hs_code';
  end if;
  if p_category is not null then
    select c.hs_chapter into v_ch from public.categories c where c.id = p_category;
  end if;
  select * into r from private.duty_resolve(v_hs, v_ch);
  return jsonb_build_object(
    'basis', r.basis, 'hs_code', v_hs, 'hs_prefix', r.hs_prefix, 'chapter', r.chapter,
    'duty_pct', r.duty_pct, 'range_low', r.range_low, 'range_high', r.range_high,
    'confidence', r.confidence, 'fee_pct', r.fee_pct, 'iva_pct', r.iva_pct);
end $$;

revoke execute on function public.resolve_duty(text, uuid) from public, anon, authenticated;
grant execute on function public.resolve_duty(text, uuid) to anon, authenticated, service_role;
