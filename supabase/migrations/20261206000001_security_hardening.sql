-- Trato · güvenlik sertleştirmesi (docs/status/security.md: Y1, O2, D5). Yeniden çalıştırılabilir.

-- ───────────── Y1: kullanıcı metni uzunluk sınırları ─────────────
-- Sınırlar web formlarındaki maxLength değerleriyle uyumlu; mevcut en uzun değerler çok altında
-- (rfq.details 339, mesaj 280, about 953, ürün başlığı 218, açıklama 652, özellikler 506 karakter).
-- Çok dilli jsonb alanlarda toplam `length(col::text)` sınırlanır (en fazla 3 dil + anahtar/ayraç payı).
alter table public.rfqs drop constraint if exists rfqs_details_len;
alter table public.rfqs add constraint rfqs_details_len check (char_length(details) <= 4000);

alter table public.messages drop constraint if exists messages_body_len;
alter table public.messages add constraint messages_body_len check (char_length(body) <= 4000);

alter table public.companies drop constraint if exists companies_about_len;
alter table public.companies add constraint companies_about_len check (length(about::text) <= 6500);  -- 3 x 2000 + pay

alter table public.products drop constraint if exists products_title_len;
alter table public.products add constraint products_title_len check (length(title::text) <= 600);        -- 3 x 160 + pay
alter table public.products drop constraint if exists products_description_len;
alter table public.products add constraint products_description_len check (length(description::text) <= 12500); -- 3 x 4000 + pay
alter table public.products drop constraint if exists products_specs_len;
alter table public.products add constraint products_specs_len check (length(specs::text) <= 20000);

alter table public.company_private drop constraint if exists company_private_len;
alter table public.company_private add constraint company_private_len check (
  char_length(legal_name) <= 200 and char_length(tax_id) <= 40 and char_length(address) <= 400
  and char_length(verification_request_note) <= 2000 and char_length(verification_note) <= 2000);

-- ───────────── O2: kimlik alanı değişince doğrulama düşer ─────────────
-- Yalnız şirket sahibinin (admin olmayan, oturumlu) doğrulanmış şirkette yaptığı değişiklik etkiler;
-- admin güncellemeleri, doğrulama RPC'leri (durumu kendileri yazar) ve oturumsuz (servis/bakım) yazımlar etkilenmez.
create or replace function private.verification_drop_companies()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if old.verification = 'verified' and new.verification = 'verified'
     and new.name is distinct from old.name
     and (select auth.uid()) is not null and not public.is_admin() then
    new.verification := 'pending';
    new.verified_at := null;
    new.verification_requested_at := now();
  end if;
  return new;
end $$;
revoke all on function private.verification_drop_companies() from public, anon, authenticated;

drop trigger if exists companies_verification_drop on public.companies;
create trigger companies_verification_drop before update of name on public.companies
  for each row execute function private.verification_drop_companies();

create or replace function private.verification_drop_private()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (new.legal_name is distinct from old.legal_name or new.tax_id is distinct from old.tax_id)
     and (select auth.uid()) is not null and not public.is_admin() then
    update public.companies
       set verification = 'pending', verified_at = null, verification_requested_at = now()
     where id = new.company_id and verification = 'verified';
  end if;
  return new;
end $$;
revoke all on function private.verification_drop_private() from public, anon, authenticated;

drop trigger if exists company_private_verification_drop on public.company_private;
create trigger company_private_verification_drop after update of legal_name, tax_id on public.company_private
  for each row execute function private.verification_drop_private();

-- ───────────── D5: company kovasından SVG çıkar ─────────────
update storage.buckets set allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'] where id = 'company';
