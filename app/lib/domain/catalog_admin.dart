/// Tedarikçi kataloğu ("Ürünlerim"), şirket profili (salt okunur) ve halka
/// açık vitrin modelleri. Alan adları tablolardan/görünümlerden okunur:
/// `products` + `product_images` + `price_tiers`, `companies` + `company_private`,
/// `supplier_directory`, `supplier_reviews`.
library;

import 'package:flutter/foundation.dart';

import '../core/time.dart';
import 'models.dart';

double _d(Object? v) => switch (v) {
  null => 0,
  final num n => n.toDouble(),
  final String s => double.parse(s),
  _ => throw FormatException('Sayı değil: $v'),
};
double? _dn(Object? v) => v == null ? null : _d(v);
int? _in(Object? v) => v == null ? null : _d(v).round();
String? _s(Object? v) => v as String?;
DateTime? _tn(Object? v) => parseTimestampOrNull(v);
List<Json> _list(Object? v) => (v as List<dynamic>? ?? const []).cast<Map<String, dynamic>>();

/// `products.status`.
enum ProductStatus {
  draft('draft'),
  active('active'),
  paused('paused');

  const ProductStatus(this.wire);
  final String wire;

  static ProductStatus parse(String? s) => values.firstWhere((v) => v.wire == s, orElse: () => draft);
}

/// "Ürünlerim" satırı (kademeler dahil; düzenleme de bu satırdan yapılır).
@immutable
class MyProduct {
  const MyProduct({
    required this.id,
    required this.slug,
    required this.title,
    required this.status,
    required this.unit,
    required this.moq,
    required this.fobPort,
    required this.leadTimeDays,
    required this.tiers,
    required this.updatedAt,
    this.hsCode,
    this.imagePath,
    this.imageCount = 0,
    this.unitsPerCarton,
    this.cartonCbm,
  });

  factory MyProduct.fromJson(Json j) {
    final imgs = _list(j['product_images'])..sort((a, b) => _d(a['sort']).compareTo(_d(b['sort'])));
    return MyProduct(
      id: j['id'] as String,
      slug: j['slug'] as String,
      title: LocalizedText.fromJson(j['title']),
      status: ProductStatus.parse(_s(j['status'])),
      hsCode: _s(j['hs_code']),
      unit: _s(j['unit']) ?? 'pcs',
      moq: _d(j['moq']),
      fobPort: j['fob_port'] as String,
      leadTimeDays: _in(j['lead_time_days']) ?? 0,
      tiers: [for (final t in _list(j['price_tiers'])) PriceTier.fromJson(t)]
        ..sort((a, b) => a.minQty.compareTo(b.minQty)),
      imagePath: imgs.isEmpty ? null : imgs.first['path'] as String,
      imageCount: imgs.length,
      unitsPerCarton: _dn(j['units_per_carton']),
      cartonCbm: _dn(j['carton_cbm']),
      updatedAt: _tn(j['updated_at']) ?? _tn(j['created_at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  final String id;
  final String slug;
  final LocalizedText title;
  final ProductStatus status;
  final String? hsCode;
  final String unit;
  final double moq;
  final String fobPort;
  final int leadTimeDays;
  final List<PriceTier> tiers;
  final String? imagePath;
  final int imageCount;
  final double? unitsPerCarton;
  final double? cartonCbm;
  final DateTime updatedAt;

  double? get priceAtMoqUsd => tiers.firstOrNull?.unitPriceUsd;
  double? get bestPriceUsd => tiers.lastOrNull?.unitPriceUsd;

  /// Navlun hesabı için paketleme (koli adedi + koli m³) tam mı.
  bool get hasPacking => (unitsPerCarton ?? 0) > 0 && (cartonCbm ?? 0) > 0;

  /// Başlığı boş isteğe bağlı diller (es, en) — sahte çeviri yok, uyarı.
  List<String> get missingLangs => [
    for (final l in const ['es', 'en'])
      if ((title.values[l] ?? '').trim().isEmpty) l,
  ];
}

/// Ticari koşul güncellemesi: MOQ, termin, kademeler (min_qty artan).
@immutable
class ProductTerms {
  const ProductTerms({required this.moq, required this.leadTimeDays, required this.tiers});
  final double moq;
  final int leadTimeDays;
  final List<({double minQty, double priceUsd})> tiers;
}

/// Oturumdaki şirketin profili: `companies` + `company_private`.
@immutable
class CompanyProfile {
  const CompanyProfile({
    required this.id,
    required this.kind,
    required this.name,
    required this.slug,
    required this.verification,
    this.region,
    this.city,
    this.about = const LocalizedText({}),
    this.foundedYear,
    this.employeesRange,
    this.exportSince,
    this.certifications = const [],
    this.mainPort,
    this.website,
    this.verificationRequestedAt,
    this.taxId,
    this.legalName,
    this.address,
    this.adminNote,
  });

  factory CompanyProfile.fromJson(Json c, Json? p) => CompanyProfile(
    id: c['id'] as String,
    kind: AccountRole.parse(c['kind'] as String),
    name: c['name'] as String,
    slug: c['slug'] as String,
    verification: Verification.parse(_s(c['verification'])),
    region: _s(c['region']),
    city: _s(c['city']),
    about: LocalizedText.fromJson(c['about']),
    foundedYear: _in(c['founded_year']),
    employeesRange: _s(c['employees_range']),
    exportSince: _in(c['export_since']),
    certifications: (c['certifications'] as List<dynamic>? ?? const []).cast<String>(),
    mainPort: _s(c['main_port']),
    website: _s(c['website']),
    verificationRequestedAt: _tn(c['verification_requested_at']),
    taxId: _s(p?['tax_id']),
    legalName: _s(p?['legal_name']),
    address: _s(p?['address']),
    adminNote: _s(p?['verification_note']),
  );

  final String id;
  final AccountRole kind;
  final String name;
  final String slug;
  final Verification verification;
  final String? region;
  final String? city;
  final LocalizedText about;
  final int? foundedYear;
  final String? employeesRange;
  final int? exportSince;
  final List<String> certifications;
  final String? mainPort;
  final String? website;
  final DateTime? verificationRequestedAt;

  /// `company_private` (yalnız sahibi ve admin görür).
  final String? taxId;
  final String? legalName;
  final String? address;

  /// Admin notu (ret gerekçesi).
  final String? adminNote;

  bool get isSupplier => kind == AccountRole.supplier;
}

/// `supplier_directory` satırı (halka açık vitrin).
@immutable
class SupplierProfile {
  const SupplierProfile({
    required this.summary,
    this.about = const LocalizedText({}),
    this.website,
    this.productCount = 0,
    this.minLeadTimeDays,
  });

  factory SupplierProfile.fromJson(Json j) => SupplierProfile(
    summary: SupplierSummary.fromJson(j),
    about: LocalizedText.fromJson(j['about']),
    website: _s(j['website']),
    productCount: _in(j['product_count']) ?? 0,
    minLeadTimeDays: _in(j['min_lead_time_days']),
  );

  final SupplierSummary summary;
  final LocalizedText about;
  final String? website;
  final int productCount;
  final int? minLeadTimeDays;

  String get id => summary.id;
  String get slug => summary.slug;
  String get name => summary.name;
}

/// `supplier_reviews` satırı (alıcı kimliği yok; yalnız eyalet).
@immutable
class SupplierReview {
  const SupplierReview({
    required this.id,
    required this.rating,
    required this.comment,
    required this.createdAt,
    this.buyerRegion,
  });

  factory SupplierReview.fromJson(Json j) => SupplierReview(
    id: j['id'] as String,
    rating: _in(j['rating']) ?? 0,
    comment: (j['comment'] as String?) ?? '',
    createdAt: parseTimestamp(j['created_at'] as String),
    buyerRegion: _s(j['buyer_region']),
  );

  final String id;
  final int rating;
  final String comment;
  final DateTime createdAt;
  final String? buyerRegion;
}
