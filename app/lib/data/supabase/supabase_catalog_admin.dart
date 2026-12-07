part of 'supabase_backend.dart';

/// [CatalogAdminRepository]'nin Supabase uygulaması. [SupabaseBackend]'in
/// altyapısını (zaman aşımı + hata kodu `_call`, önbellekli canlı liste `_live`,
/// iç veri yolu `_touch`) kullanır; ayrı nesnedir, `Backend` arayüzünü değiştirmez.
class SupabaseCatalogAdmin implements CatalogAdminRepository {
  SupabaseCatalogAdmin(this._b);

  final SupabaseBackend _b;

  SupabaseClient get _db => _b.client;

  String _companyId() {
    if (_b._uid == null) throw const RepoException('not_authenticated');
    final id = _b._ctx.account?.companyId;
    if (id == null || id.isEmpty) throw const RepoException('not_onboarded');
    return id;
  }

  String _supplierId() {
    final id = _companyId();
    if (_b._ctx.role != AccountRole.supplier) throw const RepoException('not_supplier');
    return id;
  }

  @override
  Stream<List<MyProduct>> watchMyProducts() => _b._live(
    on: (t) => t == 'my_products',
    cacheKey: 'u.${_b._uid ?? '-'}.my_products',
    fetch: () => _db
        .from('products')
        .select(
          'id,slug,title,status,hs_code,unit,moq,fob_port,lead_time_days,units_per_carton,carton_cbm,'
          'created_at,updated_at,product_images(path,sort),price_tiers(min_qty,unit_price_usd)',
        )
        .eq('company_id', _supplierId())
        .order('updated_at', ascending: false),
    decode: (j) => [for (final r in SupabaseBackend._rows(j)) MyProduct.fromJson(r)],
  );

  @override
  Future<void> updateProductTerms(String id, ProductTerms terms) async {
    final cid = _supplierId();
    if (terms.tiers.isEmpty) throw const RepoException('no_price');
    // Atomik yazım (inceleme O7): ürün + kademeler `save_product` RPC'siyle TEK işlemde.
    // RPC tam ürünü ister; koşul dışı alanlar mevcut satırdan olduğu gibi geri gönderilir.
    final rows = await _b._call(
      () => _db
          .from('products')
          .select(
            'category_id,title,description,specs,hs_code,unit,fob_port,units_per_carton,carton_cbm,carton_kg,'
            'sample_available,status,product_images(path,sort)',
          )
          .eq('id', id)
          .eq('company_id', cid),
    );
    final list = SupabaseBackend._rows(rows);
    if (list.isEmpty) throw const RepoException('product_not_found');
    final r = list.first;
    final images = [for (final i in (r['product_images'] as List? ?? const [])) (i as Map).cast<String, dynamic>()]
      ..sort((a, b) => ((a['sort'] as num?) ?? 0).compareTo((b['sort'] as num?) ?? 0));
    await _b._call(
      () => _db.rpc<dynamic>(
        'save_product',
        params: {
          'p_id': id,
          'p_product': {
            for (final k in const [
              'category_id',
              'title',
              'description',
              'specs',
              'hs_code',
              'unit',
              'fob_port',
              'units_per_carton',
              'carton_cbm',
              'carton_kg',
              'sample_available',
              'status',
            ])
              k: r[k],
            'moq': terms.moq,
            'lead_time_days': terms.leadTimeDays,
          },
          'p_tiers': [
            for (final t in terms.tiers) {'min_qty': t.minQty, 'unit_price_usd': t.priceUsd},
          ],
          'p_images': [for (final i in images) i['path']],
        },
      ),
    );
    _b._touch('my_products');
  }

  @override
  Future<void> setProductStatus(String id, ProductStatus status) async {
    final cid = _supplierId();
    if (status == ProductStatus.active) {
      final tiers = await _b._call(() => _db.from('price_tiers').select('min_qty').eq('product_id', id));
      if (SupabaseBackend._rows(tiers).isEmpty) throw const RepoException('no_price');
    }
    final rows = await _b._call(
      () => _db.from('products').update({'status': status.wire}).eq('id', id).eq('company_id', cid).select('id'),
    );
    if (SupabaseBackend._rows(rows).isEmpty) throw const RepoException('product_not_found');
    _b._touch('my_products');
  }

  @override
  Future<CompanyProfile> myCompany() async {
    final cid = _companyId();
    final c = await _b._call(
      () => _db
          .from('companies')
          .select(
            'id,kind,name,slug,region,city,about,founded_year,employees_range,export_since,certifications,'
            'main_port,website,verification,verification_requested_at',
          )
          .eq('id', cid)
          .single(),
    );
    final p = await _b._call(() => _db.from('company_private').select().eq('company_id', cid).maybeSingle());
    return CompanyProfile.fromJson(c, p);
  }

  @override
  Future<void> requestVerification({String? note}) async {
    await _b._call(
      () => _db.rpc<dynamic>(
        'request_verification',
        params: {'p_note': (note == null || note.trim().isEmpty) ? null : note.trim()},
      ),
    );
    await _b.refreshContext().catchError((_) => _b._ctx);
  }

  @override
  Future<SupplierProfile?> supplierBySlug(String slug) async {
    final key = 'suppliers.$slug';
    Object? j;
    try {
      j = await _b._call(() => _db.from('supplier_directory').select().eq('slug', slug).maybeSingle());
      if (j != null) unawaited(_b.cache.write(key, j, _b._clock()));
    } on RepoException catch (e) {
      final c = _b.cache.read(key);
      if ((e.code != 'offline' && e.code != 'timeout') || c == null) rethrow;
      j = c.value;
    }
    return j == null ? null : SupplierProfile.fromJson((j as Map).cast<String, dynamic>());
  }

  @override
  Future<List<SupplierReview>> supplierReviews(String companyId, {int limit = 20}) async {
    final j = await _b._call(
      () => _db
          .from('supplier_reviews')
          .select()
          .eq('supplier_company_id', companyId)
          .order('created_at', ascending: false)
          .limit(limit),
    );
    return [for (final r in SupabaseBackend._rows(j)) SupplierReview.fromJson(r)];
  }
}
