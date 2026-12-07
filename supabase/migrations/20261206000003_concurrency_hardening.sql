-- Trato · eşzamanlılık ve kiracı yalıtımı sertleştirmesi (6 Ara 2026).
-- Her madde supabase/tests/concurrency/run.sh ya da supabase/tests/11_adversarial.test.sql ile
-- önce yeniden üretildi, sonra düzeltildi. İmzalar ve hata kodları değişmedi. Yeniden çalıştırılabilir.
--
-- Kilit sırası (tüm yazma yollarında aynı; kilitlenmeyi önler):
--   sipariş (orders) → konteyner (shared_containers) → pay (container_slots) → konuşma (conversations)
-- Üst satır (konuşma, talep, şirket) kilitlenirken FOR NO KEY UPDATE kullanılır: aynı işlemdeki
-- yabancı anahtar denetiminin aldığı FOR KEY SHARE ile çakışmaz.

-- ───────────── K1: aynı konuşmaya eşzamanlı iki mesaj → deadlock ─────────────
-- messages insert → FK denetimi konuşma satırına KEY SHARE alır; ardından tetikleyici FOR UPDATE
-- ister. İki oturum aynı anda yazınca her biri diğerinin KEY SHARE'ini bekler (40P01).
-- Gövde 20261205000014_wave3.sql ile aynı; yalnız kilit kipi değişti.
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

-- ───────────── K2: hız sınırı paralel isteklerle aşılıyordu ─────────────
-- Sayım ve olay ekleme kilitsizdi: aynı anda gelen N istek aynı eski sayıyı görüp hepsi geçiyordu.
-- Artık kullanıcı+eylem başına işlem sonuna dek süren danışma kilidi: sayım öncekilerin işlenmiş
-- olaylarını görür. Farklı kullanıcılar/eylemler birbirini beklemez.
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
  perform pg_advisory_xact_lock(hashtextextended('trato.rate_limit:' || v_uid::text || ':' || p_action, 0));
  select count(*) into v_n
    from private.rate_events
   where user_id = v_uid and action = p_action and created_at > now() - p_window;
  if v_n >= p_max then
    raise exception 'rate_limited' using errcode = 'P0001', detail = p_action,
      hint = extract(epoch from p_window)::int::text;
  end if;
  insert into private.rate_events (user_id, action) values (v_uid, p_action);
end $$;

-- ───────────── K3: türetilmiş sayaçlarda kayıp güncelleme ─────────────
-- Tetikleyici UPDATE … SET x = (alt sorgu) satır kilidini beklerken alt sorgu eski anlık görüntüyle
-- hesaplanmış kalıyordu: aynı tedarikçiye aynı anda gelen iki değerlendirmeden biri
-- rating_count/rating_avg'a, aynı talebe aynı anda gelen iki tekliften biri quote_count'a girmiyordu.
-- Çözüm: önce üst satırı ayrı bir deyimle kilitle; sonraki UPDATE yeni anlık görüntüyle sayar.
create or replace function private.company_rating()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  v_company uuid := coalesce(new.supplier_company_id, old.supplier_company_id);
begin
  perform 1 from public.companies where id = v_company for no key update;
  update public.companies c
     set rating_avg   = s.avg,
         rating_count = s.cnt
    from (select round(avg(r.rating)::numeric, 2) as avg, count(*)::int as cnt
            from public.reviews r where r.supplier_company_id = v_company) s
   where c.id = v_company;
  return null;
end $$;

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
      perform 1 from public.rfqs where id = v_rfq for no key update;
      update public.rfqs r
         set quote_count = (select count(*) from public.quotes q
                             where q.rfq_id = v_rfq and q.status <> 'withdrawn')
       where r.id = v_rfq;
    end if;
  end loop;
  return null;
end $$;

-- ───────────── K4: konteyner payı ↔ sipariş iptali kilitlenmesi; çift iptal ─────────────
-- advance_order(cancelled) önce siparişi, sonra (pay tetikleyicisiyle) konteyneri kilitliyordu;
-- cancel_container_slot ve reserve_container_slot(p_order) önce konteyneri, sonra siparişi/payı.
-- Ters sıra → 40P01. Ayrıca cancel_container_slot payı kilitsiz okuduğu için aynı pay paralel
-- iptallerde birden çok kez "başarıyla" iptal ediliyordu. Artık hepsi sipariş → konteyner → pay.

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
  v_order public.orders := private.require_order(p_order);   -- sipariş satırı kilitli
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

  if p_status = 'cancelled' then
    -- pay güncellemesinden önce payların konteynerleri (kilit sırası: sipariş → konteyner → pay)
    perform 1 from public.shared_containers sc
     where sc.id in (select s.container_id from public.container_slots s
                      where s.order_id = p_order and s.status <> 'cancelled')
     order by sc.id
       for update;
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

  -- Kilit sırası: önce (kendi) sipariş, sonra konteyner. Başkasının siparişi kilitlenmez;
  -- yetki hatası aşağıda eskisi gibi döner.
  if p_order is not null then
    perform 1 from public.orders where id = p_order and buyer_company_id = v_me.id for update;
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
  if v_slot.order_id is not null then
    perform 1 from public.orders where id = v_slot.order_id for update;
  end if;
  select * into v_c from public.shared_containers where id = v_slot.container_id for update;
  -- kilitler alındıktan sonra güncel pay durumu
  select * into v_slot from public.container_slots where id = p_slot for update;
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

-- ───────────── K5: complete_onboarding eşzamanlı çağrıda 23505 ─────────────
-- (a) Aynı kullanıcı iki kez (çift tıklama / iki sekme): ikinci çağrı profiles PK'sinde ham
--     23505 alıyordu; sözleşme "tekrar çağrı güvenli, mevcut şirketi döndür" diyor.
-- (b) Farklı kullanıcılar aynı şirket adıyla aynı anda: slug denetimi kilitsizdi, biri
--     companies_slug_key'de 23505 ile kayıt olamıyordu.
create or replace function public.complete_onboarding(
  p_role         text,
  p_full_name    text,
  p_company_name text,
  p_region       text default null,
  p_city         text default null,
  p_phone        text default null,
  p_locale       text default 'es'
)
returns uuid
language plpgsql security definer
set search_path = ''
as $$
declare
  v_uid     uuid := auth.uid();
  v_profile public.profiles;
  v_company uuid;
  v_kind    public.company_kind;
  v_base    text;
  v_slug    text;
  v_try     int := 0;
  v_con     text;
  v_locale  text := coalesce(nullif(p_locale, ''), case p_role when 'supplier' then 'tr' else 'es' end);
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if p_role is null or p_role not in ('buyer', 'supplier') then
    raise exception 'invalid_role' using errcode = '22023';
  end if;
  if v_locale not in ('es', 'tr', 'en') then
    raise exception 'invalid_locale' using errcode = '22023';
  end if;
  if char_length(coalesce(trim(p_company_name), '')) not between 2 and 120 then
    raise exception 'invalid_company_name' using errcode = '22023';
  end if;
  v_kind := p_role::public.company_kind;

  -- Profil yoksa eklenir (varsa dokunulmaz), sonra satır kilitlenir: aynı kullanıcının
  -- eşzamanlı çağrıları burada sıraya girer, ikincisi birincinin şirketini görür.
  insert into public.profiles (id, role, full_name, phone, whatsapp, locale)
  values (v_uid, p_role::public.account_role, coalesce(trim(p_full_name), ''), nullif(trim(p_phone), ''),
          nullif(trim(p_phone), ''), v_locale)
  on conflict (id) do nothing;
  select * into v_profile from public.profiles where id = v_uid for no key update;
  if v_profile.role::text <> p_role then
    raise exception 'already_onboarded' using errcode = 'P0001';
  end if;
  select c.id into v_company from public.companies c where c.owner_id = v_uid;
  if v_company is not null then
    return v_company;
  end if;

  v_base := coalesce(private.slugify(p_company_name), 'empresa');
  v_slug := v_base;
  if exists (select 1 from public.companies where slug = v_slug) then
    v_slug := v_base || '-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 6);
  end if;

  loop
    begin
      insert into public.companies (owner_id, kind, name, slug, country, region, city, main_port)
      values (v_uid, v_kind, trim(p_company_name), v_slug,
              case v_kind when 'supplier' then 'TR' else 'VE' end,
              nullif(trim(p_region), ''), nullif(trim(p_city), ''),
              case v_kind when 'supplier' then 'TRMER' else 'VELAG' end)
      returning id into v_company;
      exit;
    exception when unique_violation then
      get stacked diagnostics v_con = constraint_name;
      v_try := v_try + 1;
      if v_con is distinct from 'companies_slug_key' or v_try >= 5 then
        raise;
      end if;
      v_slug := v_base || '-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 6);
    end;
  end loop;

  insert into public.company_private (company_id) values (v_company);
  return v_company;
end $$;

-- ───────────── Y1: başka şirketin depo dosyasını kendi kaydına bağlama ─────────────
-- product_images.path ve companies.logo_path/cover_path serbest metindi: tedarikçi PostgREST ile
-- başka tedarikçinin `catalog/<onun_id>/…` görselini kendi ürününe / logosuna bağlayabiliyordu
-- (save_product RPC'si ve web eylemi bunu engelliyor, doğrudan tablo yazımı engellemiyordu).
-- Sözleşme: yollar `<kendi company_id>/…`, `..` yok. Definer RPC'ler (save_product) etkilenmez.

drop policy if exists product_images_write on public.product_images;
create policy product_images_write on public.product_images for all to authenticated
  using (exists (select 1 from public.products p where p.id = product_id
                  and p.company_id = (select public.current_company_id())))
  with check (exists (select 1 from public.products p where p.id = product_id
                       and p.company_id = (select public.current_company_id()))
              and path like (select public.current_company_id())::text || '/%'
              and path not like '%..%');

drop policy if exists companies_update on public.companies;
create policy companies_update on public.companies for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid())
              and (logo_path  is null or (logo_path  like id::text || '/%' and logo_path  not like '%..%'))
              and (cover_path is null or (cover_path like id::text || '/%' and cover_path not like '%..%')));
