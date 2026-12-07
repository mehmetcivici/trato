-- Trato · çekirdek şemada eksik kalan yabancı anahtar / sorgu indeksleri.
create index if not exists product_images_product   on public.product_images (product_id, sort);
create index if not exists quote_items_quote         on public.quote_items (quote_id, sort);
create index if not exists quotes_rfq                on public.quotes (rfq_id) where rfq_id is not null;
create index if not exists messages_quote            on public.messages (quote_id) where quote_id is not null;
create index if not exists rfqs_buyer                on public.rfqs (buyer_company_id, created_at desc);
create index if not exists reviews_supplier          on public.reviews (supplier_company_id, created_at desc);
create index if not exists container_slots_buyer     on public.container_slots (buyer_company_id);
create index if not exists container_slots_order     on public.container_slots (order_id) where order_id is not null;
create index if not exists freight_rates_lookup      on public.freight_rates (origin_port, dest_port, container_type, valid_from desc);
