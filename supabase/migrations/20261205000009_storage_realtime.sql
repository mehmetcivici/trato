-- Trato · depolama kovaları, depolama politikaları, realtime yayını.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('catalog', 'catalog', true,  8388608,  array['image/jpeg', 'image/png', 'image/webp']),
  ('company', 'company', true,  8388608,  array['image/jpeg', 'image/png', 'image/webp', 'image/svg+xml']),
  ('chat',    'chat',    false, 26214400, array['image/jpeg', 'image/png', 'image/webp', 'application/pdf',
                                               'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
                                               'application/vnd.ms-excel',
                                               'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
                                               'text/plain']),
  ('docs',    'docs',    false, 26214400, array['image/jpeg', 'image/png', 'image/webp', 'application/pdf'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- catalog: <company_id>/… — yalnız tedarikçi şirketin sahibi yazar; okuma herkese açık.
create policy catalog_read on storage.objects for select to anon, authenticated
  using (bucket_id = 'catalog');
create policy catalog_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'catalog'
              and (storage.foldername(name))[1] = (select public.current_company_id())::text
              and (select public.current_company_kind()) = 'supplier');
create policy catalog_update on storage.objects for update to authenticated
  using (bucket_id = 'catalog' and (storage.foldername(name))[1] = (select public.current_company_id())::text)
  with check (bucket_id = 'catalog' and (storage.foldername(name))[1] = (select public.current_company_id())::text);
create policy catalog_delete on storage.objects for delete to authenticated
  using (bucket_id = 'catalog' and (storage.foldername(name))[1] = (select public.current_company_id())::text);

-- company: <company_id>/… — logo/kapak; şirket sahibi yazar; okuma herkese açık.
create policy company_read on storage.objects for select to anon, authenticated
  using (bucket_id = 'company');
create policy company_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'company' and (storage.foldername(name))[1] = (select public.current_company_id())::text);
create policy company_update on storage.objects for update to authenticated
  using (bucket_id = 'company' and (storage.foldername(name))[1] = (select public.current_company_id())::text)
  with check (bucket_id = 'company' and (storage.foldername(name))[1] = (select public.current_company_id())::text);
create policy company_delete on storage.objects for delete to authenticated
  using (bucket_id = 'company' and (storage.foldername(name))[1] = (select public.current_company_id())::text);

-- chat: <conversation_id>/… — yalnız konuşmanın iki tarafı okur/yükler. Silme/üzerine yazma yok.
create policy chat_read on storage.objects for select to authenticated
  using (bucket_id = 'chat' and private.is_conversation_participant_text((storage.foldername(name))[1]));
create policy chat_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'chat' and private.is_conversation_participant_text((storage.foldername(name))[1]));

-- docs: <order_id>/… — proforma, dekont, konşimento; yalnız siparişin iki tarafı.
create policy docs_read on storage.objects for select to authenticated
  using (bucket_id = 'docs' and private.is_order_participant_text((storage.foldername(name))[1]));
create policy docs_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'docs' and private.is_order_participant_text((storage.foldername(name))[1]));

-- Realtime (postgres_changes RLS'e tabidir).
alter publication supabase_realtime add table
  public.messages, public.conversations, public.notifications,
  public.orders, public.order_events, public.shared_containers;
