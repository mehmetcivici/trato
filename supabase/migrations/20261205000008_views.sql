-- Trato · halka açık görünümler.
--
-- supplier_directory: security_invoker (tedarikçi satırları zaten herkese açık; RLS işler).
-- rfq_board, container_board, supplier_reviews: alttaki tablolar (rfqs, container_slots,
--   reviews) herkese açık değil, bu yüzden görünüm sahibinin (postgres) yetkisiyle çalışır.
--   Bu görünümler yalnız alıcı kimliği İÇERMEYEN sütunları seçer ve kendi WHERE
--   süzgecini uygular. security_barrier: kullanıcı süzgeçleri görünüm süzgecinden önce
--   çalışıp gizli satırlara dokunamasın.

create or replace view public.supplier_directory
with (security_invoker = true)
as
select c.id, c.name, c.slug, c.region, c.city, c.about, c.logo_path, c.cover_path,
       c.founded_year, c.employees_range, c.export_since, c.certifications, c.main_port, c.website,
       c.verification, c.verified_at, c.avg_response_minutes, c.rating_avg, c.rating_count, c.created_at,
       coalesce(p.product_count, 0)::int as product_count,
       coalesce(p.category_slugs, '{}') as category_slugs,
       p.min_lead_time_days
  from public.companies c
  left join lateral (
    select count(*) as product_count,
           array_agg(distinct cat.slug) as category_slugs,
           min(pr.lead_time_days) as min_lead_time_days
      from public.products pr join public.categories cat on cat.id = pr.category_id
     where pr.company_id = c.id and pr.status = 'active'
  ) p on true
 where c.kind = 'supplier';

create or replace view public.rfq_board
with (security_barrier = true)
as
select r.id, r.category_id, cat.slug as category_slug, cat.name as category_name,
       r.title, r.details, r.lang, r.translations, r.qty, r.unit, r.target_price_usd,
       r.dest_port, r.needed_by, r.quote_count, r.created_at, r.expires_at,
       b.region as buyer_region,
       (b.verification = 'verified') as buyer_verified,
       coalesce(r.buyer_company_id = (select public.current_company_id()), false) as is_mine,
       exists (select 1 from public.quotes q
                where q.rfq_id = r.id and q.supplier_company_id = (select public.current_company_id())
                  and q.status <> 'withdrawn') as quoted_by_me
  from public.rfqs r
  join public.companies b on b.id = r.buyer_company_id
  left join public.categories cat on cat.id = r.category_id
 where r.status = 'open' and r.expires_at > now();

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
       coalesce(s.my_cbm, 0) as my_reserved_cbm
  from public.shared_containers sc
  join public.ports op on op.code = sc.origin_port
  join public.ports dp on dp.code = sc.dest_port
  left join lateral (
    select count(distinct sl.buyer_company_id) as participants,
           sum(sl.cbm) filter (where sl.buyer_company_id = (select public.current_company_id())) as my_cbm
      from public.container_slots sl
     where sl.container_id = sc.id and sl.status <> 'cancelled'
  ) s on true
 where sc.status <> 'cancelled';

-- Değerlendirmelerin halka açık yüzü (alıcı kimliği yerine yalnız eyalet).
create or replace view public.supplier_reviews
with (security_barrier = true)
as
select r.order_id as id, r.supplier_company_id, r.rating, r.comment, r.created_at,
       b.region as buyer_region
  from public.reviews r
  join public.companies b on b.id = r.buyer_company_id;

revoke all on public.supplier_directory, public.rfq_board, public.container_board, public.supplier_reviews
  from anon, authenticated;
grant select on public.supplier_directory, public.rfq_board, public.container_board, public.supplier_reviews
  to anon, authenticated, service_role;
