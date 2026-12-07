-- Trato · referans tohum verisi (supabase db reset sonrası çalışır).
-- İçerik (kategoriler, şirketler, ürünler, senaryo) seed/load.mjs ile yüklenir.

-- ───────────────────────── Limanlar ─────────────────────────
insert into public.ports (code, name, country, role, lat, lng, sort) values
  ('TRMER', 'Mersin',              'TR', 'origin',      36.7950,  34.6264, 1),
  ('TRIST', 'İstanbul (Ambarlı)',  'TR', 'origin',      40.9660,  28.6870, 2),
  ('TRIZM', 'İzmir',               'TR', 'origin',      38.4440,  27.1450, 3),
  ('VELAG', 'La Guaira',           'VE', 'destination', 10.6030, -66.9350, 1),
  ('VEPBL', 'Puerto Cabello',      'VE', 'destination', 10.4830, -68.0130, 2),
  ('VEMAR', 'Maracaibo',           'VE', 'destination', 10.6800, -71.5970, 3),
  ('VEGUT', 'Guanta',              'VE', 'destination', 10.2400, -64.5950, 4)
on conflict (code) do update set name = excluded.name, lat = excluded.lat, lng = excluded.lng, sort = excluded.sort;

-- Navlun ve gümrük oranları: seed_rates.sql (docs/research verisinden üretilir:
-- node tool/gen-reference-seed.mjs).

-- ───────────────────────── BCV kuru ─────────────────────────
-- ve.dolarapi.com /v1/dolares/oficial (BCV), 5 Ara 2026'da çekildi: 935,4819 Bs/USD,
-- fechaActualizacion 2026-12-04. Canlı güncelleme: web POST /api/fx/refresh.
insert into public.fx_rates (base, quote, rate, source, fetched_at)
values ('USD', 'VES', 935.4819, 'BCV', timestamptz '2026-12-04 00:00:00-04');

-- ───────────────────────── Demo admin ─────────────────────────
-- admin@trato.test / Trato2026! (şirketi yok; doğrulama yönetimi)
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                        raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
                        confirmation_token, recovery_token, email_change_token_new, email_change,
                        email_change_token_current, phone_change, phone_change_token, reauthentication_token)
values ('00000000-0000-0000-0000-000000000000', 'a0000000-0000-4000-8000-000000000001', 'authenticated',
        'authenticated', 'admin@trato.test', extensions.crypt('Trato2026!', extensions.gen_salt('bf')), now(),
        '{"provider":"email","providers":["email"]}', '{"full_name":"Trato Admin"}', now(), now(),
        '', '', '', '', '', '', '', '')
on conflict (id) do nothing;

insert into auth.identities (id, provider_id, user_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
values (gen_random_uuid(), 'a0000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000001',
        '{"sub":"a0000000-0000-4000-8000-000000000001","email":"admin@trato.test","email_verified":true}',
        'email', now(), now(), now())
on conflict do nothing;

insert into public.profiles (id, role, full_name, locale)
values ('a0000000-0000-4000-8000-000000000001', 'admin', 'Trato Admin', 'es')
on conflict (id) do nothing;
