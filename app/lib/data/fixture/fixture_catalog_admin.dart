part of 'fixture_backend.dart';

/// [CatalogAdminRepository]'nin sabit veri uygulaması (testler, galeri, demo).
/// Ürünler [FixtureBackend]'in ürün listesinde durur: aktif ürün pazarda
/// görünür, taslak/duraklatılmış görünmez. Arka uç başına tek örnek: [of].
class FixtureCatalogAdmin implements CatalogAdminRepository {
  FixtureCatalogAdmin._(this._b) {
    _seedSupplierDrafts();
  }

  static final _instances = Expando<FixtureCatalogAdmin>();
  static FixtureCatalogAdmin of(FixtureBackend b) => _instances[b] ??= FixtureCatalogAdmin._(b);

  final FixtureBackend _b;
  final Map<String, Json> _companies = {};

  String _iso(DateTime d) => d.toUtc().toIso8601String();

  void _ensureOnline() {
    if (!_b._online) throw const RepoException('offline');
  }

  String _companyId() {
    final a = _b._ctx.account;
    if (!_b._ctx.signedIn) throw const RepoException('not_authenticated');
    if (a == null || a.companyId.isEmpty) throw const RepoException('not_onboarded');
    return a.companyId;
  }

  String _supplierId() {
    final id = _companyId();
    if (_b._ctx.role != AccountRole.supplier) throw const RepoException('not_supplier');
    return id;
  }

  /// Demo tedarikçisine (Karadeniz Metal) pazarda görünmeyen ürünler: çevirisi
  /// eksik taslak, duraklatılmış ve fiyatsız/paketlemesiz taslak.
  void _seedSupplierDrafts() {
    if (_b._products.any((p) => p['id'] == 'p-olla-6l')) return;
    Json p(String id, String status, Map<String, String> title, int ageDays, List<Json> tiers, {bool packing = true}) =>
        {
          'id': id,
          'slug': '$id-x1y2z3',
          'category_id': 'cat-hogar',
          'company_id': 'co-karadeniz',
          'hs_code': '732393',
          'unit': 'pcs',
          'moq': tiers.isEmpty ? 300 : (tiers.first['min_qty'] as num),
          'fob_port': 'TRMER',
          'lead_time_days': 30,
          'units_per_carton': packing ? 6 : null,
          'carton_cbm': packing ? 0.12 : null,
          'carton_kg': packing ? 14.0 : null,
          'status': status,
          'created_at': _b._data.at(-ageDays),
          'updated_at': _b._data.at(-ageDays, 16),
          'title': title,
          'description': {'tr': 'Paslanmaz çelik gövde, kapsüllü taban.'},
          'specs': <Json>[],
          'price_tiers': tiers,
          'product_images': <Json>[],
        };
    _b._products.addAll([
      p(
        'p-olla-6l',
        'draft',
        {'tr': 'Düdüklü tencere 6 L, paslanmaz çelik', 'es': 'Olla a presión 6 L, acero inoxidable'},
        0,
        [
          {'min_qty': 300, 'unit_price_usd': 18.40},
          {'min_qty': 1000, 'unit_price_usd': 16.90},
        ],
      ),
      p(
        'p-cubiertos-24',
        'paused',
        {'tr': 'Çatal bıçak takımı 24 parça', 'es': 'Juego de cubiertos 24 piezas', 'en': 'Cutlery set, 24 pieces'},
        6,
        [
          {'min_qty': 500, 'unit_price_usd': 7.80},
          {'min_qty': 2000, 'unit_price_usd': 7.10},
          {'min_qty': 5000, 'unit_price_usd': 6.60},
        ],
      ),
      p('p-sarten-28', 'draft', {'tr': 'Granit döküm tava 28 cm'}, 1, const [], packing: false),
    ]);
  }

  Json _own(String id) {
    final cid = _supplierId();
    return _b._products.firstWhere(
      (p) => p['company_id'] == cid && p['id'] == id,
      orElse: () => throw const RepoException('product_not_found'),
    );
  }

  @override
  Stream<List<MyProduct>> watchMyProducts() => _b._live('my_products', () {
    final cid = _supplierId();
    return [
      for (final p in _b._products.where((p) => p['company_id'] == cid))
        MyProduct.fromJson({...p, 'status': p['status'] ?? 'active', 'updated_at': p['updated_at'] ?? p['created_at']}),
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  });

  @override
  Future<void> updateProductTerms(String id, ProductTerms terms) async {
    await _b._wait();
    _ensureOnline();
    if (terms.tiers.isEmpty) throw const RepoException('no_price');
    _own(id).addAll({
      'moq': terms.moq,
      'lead_time_days': terms.leadTimeDays,
      'price_tiers': [
        for (final t in terms.tiers) {'min_qty': t.minQty, 'unit_price_usd': t.priceUsd},
      ],
      'updated_at': _iso(_b._clock()),
    });
    _b._touch('my_products');
  }

  @override
  Future<void> setProductStatus(String id, ProductStatus status) async {
    await _b._wait();
    _ensureOnline();
    final p = _own(id);
    if (status == ProductStatus.active && (p['price_tiers'] as List<dynamic>? ?? const []).isEmpty) {
      throw const RepoException('no_price');
    }
    p['status'] = status.wire;
    p['updated_at'] = _iso(_b._clock());
    _b._touch('my_products');
  }

  Json _companyRow(String cid) => _companies[cid] ??= () {
    final s = FixtureData.suppliers[cid];
    if (s != null) {
      return <String, dynamic>{
        ...s,
        'kind': 'supplier',
        'about': {
          'tr': 'Kayseri’de paslanmaz çelik termos ve mutfak eşyası üreticisi. Yılda 1,2 milyon adet, kendi lazer baskı hattı.',
          'es':
              'Fabricante de termos y menaje de acero inoxidable en Kayseri. 1,2 millones de unidades al año, '
              'línea propia de grabado láser.',
        },
        'website': 'karadenizmetal.com.tr',
        'tax_id': '4870123456',
        'legal_name': 'Karadeniz Metal San. ve Tic. A.Ş.',
        'address': 'Organize Sanayi Bölgesi 12. Cad. No: 4, Melikgazi / Kayseri',
      };
    }
    const a = FixtureData.buyerAccount;
    return <String, dynamic>{
      'id': cid,
      'kind': 'buyer',
      'name': a['company_name'],
      'slug': 'comercial-altamira',
      'verification': 'none',
      'region': a['region'],
      'city': a['city'],
      'main_port': a['main_port'],
      'tax_id': 'J-40123456-7',
      'legal_name': 'Comercial Altamira, C.A.',
      'address': 'Av. Francisco de Miranda, Torre Altamira, piso 6, Chacao, Caracas',
    };
  }();

  @override
  Future<CompanyProfile> myCompany() async {
    await _b._wait();
    final row = _companyRow(_companyId());
    return CompanyProfile.fromJson(row, row);
  }

  @override
  Future<void> requestVerification({String? note}) async {
    await _b._wait();
    _ensureOnline();
    final c = _companyRow(_companyId());
    final v = c['verification'] as String? ?? 'none';
    if (v == 'pending' || v == 'verified') throw RepoException('already_requested', v);
    if ((c['legal_name'] as String? ?? '').trim().isEmpty || (c['tax_id'] as String? ?? '').trim().isEmpty) {
      throw const RepoException('missing_company_details');
    }
    c['verification'] = 'pending';
    c['verification_requested_at'] = _iso(_b._clock());
  }

  @override
  Future<SupplierProfile?> supplierBySlug(String slug) async {
    await _b._wait();
    final s = FixtureData.suppliers.values.where((s) => s['slug'] == slug).firstOrNull;
    if (s == null) return null;
    final active = _b._products.where((p) => p['company_id'] == s['id'] && (p['status'] ?? 'active') == 'active');
    final leads = [for (final p in active) (p['lead_time_days'] as num).toInt()];
    return SupplierProfile.fromJson({
      ...s,
      if (s['id'] == 'co-karadeniz') ...{
        'about': _companyRow('co-karadeniz')['about'],
        'website': 'karadenizmetal.com.tr',
      },
      'product_count': active.length,
      'min_lead_time_days': leads.isEmpty ? null : leads.reduce((a, b) => a < b ? a : b),
    });
  }

  @override
  Future<List<SupplierReview>> supplierReviews(String companyId, {int limit = 20}) async {
    await _b._wait();
    if (companyId != 'co-karadeniz') return const [];
    final now = _b._clock();
    Json r(String id, int rating, String comment, int days, String region) => {
      'id': id,
      'rating': rating,
      'comment': comment,
      'created_at': _iso(now.subtract(Duration(days: days))),
      'buyer_region': region,
    };
    return [
      for (final j in [
        r('rv-1', 5, 'Llegó completo y bien embalado. Cumplieron la fecha de embarque.', 12, 'Carabobo'),
        r('rv-2', 5, 'Grabado del logo nítido; la muestra coincidió con la producción.', 41, 'Distrito Capital'),
        r('rv-3', 4, 'Buena calidad. El embarque salió una semana después de lo acordado.', 88, 'Zulia'),
      ].take(limit))
        SupplierReview.fromJson(j),
    ];
  }
}
