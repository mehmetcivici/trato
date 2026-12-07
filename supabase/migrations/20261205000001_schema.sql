-- Trato · çekirdek şema.
-- Bu dosya web ve Flutter istemcilerinin ortak SÖZLEŞMESİDİR: tablo/sütun adları
-- buradan okunur. RLS, tetikleyiciler ve RPC'ler sonraki migration'lardadır.
-- Çok dilli metinler jsonb'dir: {"es": "...", "tr": "...", "en": "..."}.

create extension if not exists pg_trgm;
create extension if not exists unaccent;

create type public.account_role        as enum ('buyer', 'supplier', 'admin');
create type public.company_kind        as enum ('buyer', 'supplier');
create type public.verification_status as enum ('none', 'pending', 'verified', 'rejected');
create type public.product_status      as enum ('draft', 'active', 'paused');
create type public.rfq_status          as enum ('open', 'awarded', 'closed', 'expired');
create type public.message_kind        as enum ('text', 'image', 'file', 'product', 'rfq', 'quote', 'system');
create type public.quote_status        as enum ('sent', 'accepted', 'declined', 'withdrawn', 'expired');
create type public.incoterm            as enum ('EXW', 'FOB', 'CFR', 'CIF');
create type public.order_status        as enum (
  'confirmed', 'proforma_sent', 'payment_reported', 'payment_confirmed',
  'in_production', 'ready_to_ship', 'shipped', 'in_customs', 'delivered', 'cancelled'
);
create type public.payment_method      as enum ('zelle', 'usdt', 'wire', 'cash_usd', 'other');
create type public.container_status    as enum ('open', 'closed', 'sailed', 'arrived', 'cancelled');
create type public.slot_status         as enum ('reserved', 'confirmed', 'cancelled');
create type public.port_role           as enum ('origin', 'destination');

-- ───────────────────────── Referans verileri ─────────────────────────

create table public.ports (
  code        text primary key,               -- UN/LOCODE, ör. TRMER, VELAG
  name        text not null,
  country     text not null check (country in ('TR', 'VE')),
  role        public.port_role not null,
  lat         double precision,
  lng         double precision,
  sort        int not null default 0
);

create table public.freight_rates (
  id             uuid primary key default gen_random_uuid(),
  origin_port    text not null references public.ports,
  dest_port      text not null references public.ports,
  container_type text not null check (container_type in ('20DC', '40HC')),
  usd            numeric(10,2) not null check (usd > 0),
  usable_cbm     numeric(6,2) not null check (usable_cbm > 0),  -- 20DC≈28, 40HC≈68
  transit_days   int not null check (transit_days > 0),
  valid_from     date not null default current_date,
  unique (origin_port, dest_port, container_type, valid_from)
);

-- Tahmini gümrük oranları, GTİP faslı (ilk 2 hane) bazında. Bağlayıcı değildir.
create table public.duty_rates (
  hs_chapter     text primary key check (hs_chapter ~ '^[0-9]{2}$'),
  ad_valorem_pct numeric(5,2) not null check (ad_valorem_pct >= 0),
  iva_pct        numeric(5,2) not null default 16,
  customs_fee_pct numeric(5,2) not null default 1,   -- tasa por servicio de aduana
  note           jsonb not null default '{}',
  updated_at     timestamptz not null default now()
);

create table public.fx_rates (
  id         bigint generated always as identity primary key,
  base       text not null default 'USD',
  quote      text not null default 'VES',
  rate       numeric(18,6) not null check (rate > 0),
  source     text not null,                   -- ör. 'BCV'
  fetched_at timestamptz not null default now()
);
create index fx_rates_latest on public.fx_rates (base, quote, fetched_at desc);

create table public.categories (
  id         uuid primary key default gen_random_uuid(),
  parent_id  uuid references public.categories on delete cascade,
  slug       text not null unique,
  name       jsonb not null,
  hs_chapter text,                             -- varsayılan fasıl (ürün hs_code'u yoksa)
  image_path text,
  sort       int not null default 0
);

-- ───────────────────────── Hesaplar ─────────────────────────

create table public.profiles (
  id         uuid primary key references auth.users on delete cascade,
  role       public.account_role not null,
  full_name  text not null default '',
  phone      text,
  whatsapp   text,
  locale     text not null default 'es' check (locale in ('es', 'tr', 'en')),
  data_saver boolean not null default false,
  created_at timestamptz not null default now()
);

-- v1: her kullanıcının tek şirketi vardır (owner_id unique).
create table public.companies (
  id            uuid primary key default gen_random_uuid(),
  owner_id      uuid not null unique references public.profiles on delete cascade,
  kind          public.company_kind not null,
  name          text not null check (char_length(name) between 2 and 120),
  slug          text not null unique,
  country       text not null check (country in ('TR', 'VE')),
  region        text,                          -- VE: estado · TR: il
  city          text,
  about         jsonb not null default '{}',
  logo_path     text,
  cover_path    text,
  founded_year  int,
  employees_range text,                        -- '1-10','11-50','51-200','201-500','500+'
  export_since  int,
  certifications text[] not null default '{}',
  main_port     text references public.ports,
  website       text,
  verification  public.verification_status not null default 'none',
  verified_at   timestamptz,
  avg_response_minutes int,                    -- mesaj tetikleyicisi günceller
  rating_avg    numeric(3,2),
  rating_count  int not null default 0,
  created_at    timestamptz not null default now(),
  constraint companies_kind_country check (
    (kind = 'supplier' and country = 'TR') or (kind = 'buyer' and country = 'VE')
  )
);
create index companies_kind on public.companies (kind, verification);

-- Herkese açık olmayan şirket bilgileri (yalnız sahibi ve admin görür).
create table public.company_private (
  company_id  uuid primary key references public.companies on delete cascade,
  tax_id      text,                            -- VE: RIF · TR: vergi no
  legal_name  text,
  address     text,
  verification_note text
);

-- ───────────────────────── Katalog ─────────────────────────

create table public.products (
  id            uuid primary key default gen_random_uuid(),
  company_id    uuid not null references public.companies on delete cascade,
  category_id   uuid not null references public.categories,
  slug          text not null unique,
  title         jsonb not null,
  description   jsonb not null default '{}',
  specs         jsonb not null default '[]',   -- [{"k": {"es":…,"tr":…,"en":…}, "v": "…"}]
  hs_code       text check (hs_code ~ '^[0-9]{4,12}$'),
  unit          text not null default 'pcs',   -- pcs, kg, m2, m, set, box, ton
  moq           numeric(12,2) not null check (moq > 0),
  fob_port      text not null references public.ports,
  lead_time_days int not null check (lead_time_days >= 0),
  units_per_carton numeric(10,2),
  carton_cbm    numeric(8,4),                  -- koli hacmi (m³)
  carton_kg     numeric(8,2),
  sample_available boolean not null default false,
  status        public.product_status not null default 'draft',
  search        tsvector,                      -- tetikleyici doldurur (3 dil + unaccent)
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create index products_company  on public.products (company_id);
create index products_category on public.products (category_id) where status = 'active';
create index products_search   on public.products using gin (search);

create table public.product_images (
  id         uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products on delete cascade,
  path       text not null,                    -- storage 'catalog' kovası; küçük sürüm: <ad>-thumb.<uzantı>
  sort       int not null default 0
);

-- Kademeli FOB fiyatı (USD/birim). En düşük min_qty = MOQ.
create table public.price_tiers (
  product_id     uuid not null references public.products on delete cascade,
  min_qty        numeric(12,2) not null check (min_qty > 0),
  unit_price_usd numeric(12,4) not null check (unit_price_usd > 0),
  primary key (product_id, min_qty)
);

create table public.favorites (
  profile_id uuid not null references public.profiles on delete cascade,
  product_id uuid not null references public.products on delete cascade,
  created_at timestamptz not null default now(),
  primary key (profile_id, product_id)
);

-- ───────────────────────── Teklif talepleri (RFQ) ─────────────────────────

create table public.rfqs (
  id               uuid primary key default gen_random_uuid(),
  buyer_company_id uuid not null references public.companies on delete cascade,
  category_id      uuid references public.categories,
  title            text not null check (char_length(title) between 4 and 160),
  details          text not null default '',
  lang             text not null default 'es' check (lang in ('es', 'tr', 'en')),
  translations     jsonb not null default '{}', -- {"tr": {"title":…, "details":…}, …}
  qty              numeric(12,2) not null check (qty > 0),
  unit             text not null default 'pcs',
  target_price_usd numeric(12,4),
  dest_port        text not null references public.ports,
  needed_by        date,
  status           public.rfq_status not null default 'open',
  quote_count      int not null default 0,
  created_at       timestamptz not null default now(),
  expires_at       timestamptz not null default now() + interval '30 days'
);
create index rfqs_open on public.rfqs (created_at desc) where status = 'open';

-- ───────────────────────── Mesajlaşma ─────────────────────────

-- Bir alıcı şirket ile bir tedarikçi şirket arasında tek konuşma vardır.
create table public.conversations (
  id                   uuid primary key default gen_random_uuid(),
  buyer_company_id     uuid not null references public.companies on delete cascade,
  supplier_company_id  uuid not null references public.companies on delete cascade,
  last_message_at      timestamptz,
  last_message_preview text,
  last_message_kind    public.message_kind,
  buyer_last_read_at    timestamptz,
  supplier_last_read_at timestamptz,
  buyer_unread         int not null default 0,
  supplier_unread      int not null default 0,
  created_at           timestamptz not null default now(),
  unique (buyer_company_id, supplier_company_id)
);
create index conversations_buyer    on public.conversations (buyer_company_id, last_message_at desc);
create index conversations_supplier on public.conversations (supplier_company_id, last_message_at desc);

create table public.quotes (
  id                  uuid primary key default gen_random_uuid(),
  conversation_id     uuid not null references public.conversations on delete cascade,
  supplier_company_id uuid not null references public.companies,
  buyer_company_id    uuid not null references public.companies,
  rfq_id              uuid references public.rfqs on delete set null,
  status              public.quote_status not null default 'sent',
  incoterm            public.incoterm not null default 'FOB',
  origin_port         text not null references public.ports,
  dest_port           text references public.ports,
  lead_time_days      int not null check (lead_time_days >= 0),
  valid_until         date not null,
  payment_terms       text not null default '',
  notes               text not null default '',
  freight_usd         numeric(12,2) not null default 0,  -- CFR/CIF ise
  total_usd           numeric(14,2) not null default 0,  -- tetikleyici hesaplar
  total_cbm           numeric(10,3) not null default 0,
  created_at          timestamptz not null default now(),
  responded_at        timestamptz
);
create index quotes_conversation on public.quotes (conversation_id, created_at desc);

create table public.quote_items (
  id             uuid primary key default gen_random_uuid(),
  quote_id       uuid not null references public.quotes on delete cascade,
  product_id     uuid references public.products on delete set null,
  description    text not null,
  qty            numeric(12,2) not null check (qty > 0),
  unit           text not null default 'pcs',
  unit_price_usd numeric(12,4) not null check (unit_price_usd >= 0),
  cbm            numeric(10,3) not null default 0,
  sort           int not null default 0
);

create table public.messages (
  id              uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations on delete cascade,
  sender_id       uuid references public.profiles on delete set null, -- system: null
  kind            public.message_kind not null default 'text',
  body            text not null default '',
  lang            text check (lang in ('es', 'tr', 'en')),
  translations    jsonb not null default '{}', -- {"tr": "…", "es": "…"}
  attachment_path text,
  attachment_meta jsonb,                       -- {name, size, mime, w, h}
  product_id      uuid references public.products on delete set null,
  rfq_id          uuid references public.rfqs on delete set null,
  quote_id        uuid references public.quotes on delete set null,
  system_event    text,                        -- kind='system': 'quote_accepted', 'order_status:shipped' …
  client_id       uuid not null default gen_random_uuid(), -- çevrimdışı kuyruk için tekillik
  created_at      timestamptz not null default now(),
  unique (conversation_id, client_id)
);
create index messages_conversation on public.messages (conversation_id, created_at);

-- ───────────────────────── Ortak konteyner ─────────────────────────

create table public.shared_containers (
  id             uuid primary key default gen_random_uuid(),
  code           text not null unique,         -- ör. MER-LAG-0126
  origin_port    text not null references public.ports,
  dest_port      text not null references public.ports,
  container_type text not null default '40HC' check (container_type in ('20DC', '40HC')),
  capacity_cbm   numeric(6,2) not null check (capacity_cbm > 0),
  freight_usd    numeric(10,2) not null check (freight_usd > 0), -- konteynerin toplam navlunu
  cutoff_date    date not null,                -- yükleme için son gün
  etd            date not null,
  eta            date not null,
  status         public.container_status not null default 'open',
  reserved_cbm   numeric(8,3) not null default 0, -- tetikleyici günceller
  created_at     timestamptz not null default now()
);

-- ───────────────────────── Siparişler ─────────────────────────

create table public.orders (
  id                  uuid primary key default gen_random_uuid(),
  number              text not null unique,    -- TRT-26-000123
  quote_id            uuid not null unique references public.quotes,
  conversation_id     uuid not null references public.conversations,
  buyer_company_id    uuid not null references public.companies,
  supplier_company_id uuid not null references public.companies,
  status              public.order_status not null default 'confirmed',
  total_usd           numeric(14,2) not null,
  paid_usd            numeric(14,2) not null default 0, -- onaylanan ödemeler toplamı
  container_id        uuid references public.shared_containers on delete set null,
  vessel              text,
  bl_number           text,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);
create index orders_buyer    on public.orders (buyer_company_id, created_at desc);
create index orders_supplier on public.orders (supplier_company_id, created_at desc);

create table public.order_events (
  id              uuid primary key default gen_random_uuid(),
  order_id        uuid not null references public.orders on delete cascade,
  status          public.order_status not null,
  note            text not null default '',
  attachment_path text,
  actor_id        uuid references public.profiles on delete set null,
  created_at      timestamptz not null default now()
);
create index order_events_order on public.order_events (order_id, created_at);

-- Ödeme platform dışında yapılır; burada yalnız kaydı ve dekontu tutulur.
create table public.payments (
  id           uuid primary key default gen_random_uuid(),
  order_id     uuid not null references public.orders on delete cascade,
  method       public.payment_method not null,
  amount_usd   numeric(14,2) not null check (amount_usd > 0),
  reference    text not null default '',
  proof_path   text,
  reported_by  uuid not null references public.profiles,
  reported_at  timestamptz not null default now(),
  confirmed_by uuid references public.profiles,
  confirmed_at timestamptz
);
create index payments_order on public.payments (order_id);

create table public.container_slots (
  id               uuid primary key default gen_random_uuid(),
  container_id     uuid not null references public.shared_containers on delete cascade,
  buyer_company_id uuid not null references public.companies on delete cascade,
  order_id         uuid references public.orders on delete set null,
  cbm              numeric(8,3) not null check (cbm > 0),
  status           public.slot_status not null default 'reserved',
  created_at       timestamptz not null default now()
);
create index container_slots_container on public.container_slots (container_id);

-- Değerlendirme yalnız teslim edilmiş sipariş için, sipariş başına bir kez.
create table public.reviews (
  order_id            uuid primary key references public.orders on delete cascade,
  buyer_company_id    uuid not null references public.companies,
  supplier_company_id uuid not null references public.companies,
  rating              int not null check (rating between 1 and 5),
  comment             text not null default '',
  created_at          timestamptz not null default now()
);

create table public.notifications (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles on delete cascade,
  kind       text not null,                    -- 'quote_received','quote_accepted','order_status','payment_reported','payment_confirmed','rfq_quote','container_closing'
  payload    jsonb not null default '{}',
  read_at    timestamptz,
  created_at timestamptz not null default now()
);
create index notifications_user on public.notifications (user_id, created_at desc);
