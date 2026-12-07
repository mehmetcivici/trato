/// Alan modelleri. Her model, Supabase'den gelecek satırın / RPC çıktısının
/// alan adlarıyla (snake_case) `fromJson` alır. Sabit veri de aynı JSON
/// biçiminde yazılır ve bu kurucularla okunur; böylece ikinci dalgada yalnız
/// veri kaynağı değişir.
library;

import 'package:flutter/foundation.dart';

import '../core/time.dart';

import 'enums.dart';

export 'enums.dart';

typedef Json = Map<String, dynamic>;

double _d(Object? v) => switch (v) {
  null => 0,
  final num n => n.toDouble(),
  final String s => double.parse(s),
  _ => throw FormatException('Sayı değil: $v'),
};

double? _dn(Object? v) => v == null ? null : _d(v);
int _i(Object? v) => _d(v).round();
int? _in(Object? v) => v == null ? null : _i(v);
// Sunucu damgası → yerel saat (anlık aynı; gün/saat alanları yerel). Bkz. core/time.dart.
DateTime _t(Object? v) => parseTimestamp(v as String);
DateTime? _tn(Object? v) => v == null ? null : _t(v);
String? _s(Object? v) => v as String?;
Map<String, String> _strMap(Object? v) => {
  for (final e in (v as Map<String, dynamic>? ?? const {}).entries)
    if (e.value is String) e.key: e.value as String,
};
List<Json> _list(Object? v) => (v as List<dynamic>? ?? const []).cast<Map<String, dynamic>>();

/// Çok dilli jsonb alanı `{"es","tr","en"}`.
///
/// Gösterim sırası (BRIEF §2.1): kullanıcı dili → es → en → tr → boş olmayan ilk.
@immutable
class LocalizedText {
  const LocalizedText(this.values);

  factory LocalizedText.fromJson(Object? v) => switch (v) {
    final Map<String, dynamic> m => LocalizedText(m.map((k, val) => MapEntry(k, (val as String?) ?? ''))),
    final String s => LocalizedText({'es': s}),
    _ => const LocalizedText({}),
  };

  final Map<String, String> values;

  static List<String> fallbackOrder(String lang) {
    final order = <String>[lang, 'es', 'en', 'tr'];
    final seen = <String>{};
    return [
      for (final l in order)
        if (seen.add(l)) l,
    ];
  }

  String resolve(String lang) {
    for (final l in fallbackOrder(lang)) {
      final v = values[l];
      if (v != null && v.trim().isNotEmpty) return v;
    }
    for (final v in values.values) {
      if (v.trim().isNotEmpty) return v;
    }
    return '';
  }

  Json toJson() => values;
}

@immutable
class Port {
  const Port({required this.code, required this.name, required this.country, required this.isOrigin, this.sort = 0});

  factory Port.fromJson(Json j) => Port(
    code: j['code'] as String,
    name: j['name'] as String,
    country: j['country'] as String,
    isOrigin: j['role'] == 'origin',
    sort: _i(j['sort']),
  );

  final String code;
  final String name;
  final String country;
  final bool isOrigin;
  final int sort;
}

@immutable
class Category {
  const Category({
    required this.id,
    required this.slug,
    required this.name,
    this.parentId,
    this.hsChapter,
    this.sort = 0,
    this.productCount,
    this.imagePath,
    this.children = const [],
  });

  /// `categories` satırı ya da `reference_data().categories` ağaç düğümü.
  factory Category.fromJson(Json j, {String? parentId}) => Category(
    id: j['id'] as String,
    slug: j['slug'] as String,
    name: LocalizedText.fromJson(j['name']),
    parentId: _s(j['parent_id']) ?? parentId,
    hsChapter: _s(j['hs_chapter']),
    sort: _i(j['sort']),
    productCount: _in(j['product_count']),
    imagePath: _s(j['image_path']),
    children: [for (final c in _list(j['children'])) Category.fromJson(c, parentId: j['id'] as String)],
  );

  final String id;
  final String slug;
  final LocalizedText name;
  final String? parentId;
  final String? hsChapter;
  final int sort;

  /// Etkin ürün sayısı (`reference_data`); bilinmiyorsa null.
  final int? productCount;
  final String? imagePath;
  final List<Category> children;
}

/// `fx_rates` son satırı (BCV).
@immutable
class FxRate {
  const FxRate({required this.rate, required this.source, required this.fetchedAt});

  factory FxRate.fromJson(Json j) =>
      FxRate(rate: _d(j['rate']), source: j['source'] as String, fetchedAt: _t(j['fetched_at']));

  final double rate;
  final String source;
  final DateTime fetchedAt;
}

/// Sıralama: `list_products(p_sort)`.
enum ProductSort {
  relevance('relevance'),
  landedAsc('landed_asc'),
  priceAsc('price_asc'),
  newest('newest');

  const ProductSort(this.wire);
  final String wire;
}

/// `list_products` parametreleri. Kayıt (record) değil sınıf: aile
/// sağlayıcısında anahtar olarak eşitlik gerekir.
@immutable
class ProductQuery {
  const ProductQuery({
    this.destPort = 'VELAG',
    this.query = '',
    this.categoryId,
    this.supplierId,
    this.sort = ProductSort.relevance,
    this.limit = 48,
    this.offset = 0,
  });

  final String destPort;
  final String query;
  final String? categoryId;
  final String? supplierId;
  final ProductSort sort;
  final int limit;
  final int offset;

  ProductQuery copyWith({String? destPort, String? query, String? Function()? categoryId, ProductSort? sort}) =>
      ProductQuery(
        destPort: destPort ?? this.destPort,
        query: query ?? this.query,
        categoryId: categoryId != null ? categoryId() : this.categoryId,
        supplierId: supplierId,
        sort: sort ?? this.sort,
        limit: limit,
        offset: offset,
      );

  @override
  bool operator ==(Object other) =>
      other is ProductQuery &&
      other.destPort == destPort &&
      other.query == query &&
      other.categoryId == categoryId &&
      other.supplierId == supplierId &&
      other.sort == sort &&
      other.limit == limit &&
      other.offset == offset;

  @override
  int get hashCode => Object.hash(destPort, query, categoryId, supplierId, sort, limit, offset);
}

/// `list_products` satırı (ürün kartı).
@immutable
class ProductListItem {
  const ProductListItem({
    required this.id,
    required this.slug,
    required this.title,
    required this.categoryId,
    required this.companyId,
    required this.companyName,
    required this.companySlug,
    required this.companyVerified,
    required this.moq,
    required this.unit,
    required this.fobPort,
    required this.priceAtMoqUsd,
    required this.bestPriceUsd,
    required this.leadTimeDays,
    required this.landedUnitUsd,
    required this.destPort,
    this.imagePath,
    this.transitDays,
    this.freightIncluded = true,
    this.dutyConfidence,
    this.companyAvgResponseMinutes,
    this.categorySlug,
  });

  factory ProductListItem.fromJson(Json j) => ProductListItem(
    id: j['id'] as String,
    slug: j['slug'] as String,
    title: LocalizedText.fromJson(j['title']),
    categoryId: j['category_id'] as String,
    imagePath: _s(j['image_path']),
    companyId: j['company_id'] as String,
    companyName: j['company_name'] as String,
    companySlug: j['company_slug'] as String,
    companyVerified: j['company_verification'] == 'verified',
    moq: _d(j['moq']),
    unit: j['unit'] as String,
    fobPort: j['fob_port'] as String,
    priceAtMoqUsd: _d(j['price_moq_usd']),
    bestPriceUsd: _d(j['price_best_usd']),
    leadTimeDays: _i(j['lead_time_days']),
    landedUnitUsd: _dn(j['landed_unit_usd']),
    destPort: j['dest_port'] as String,
    transitDays: _in(j['transit_days']),
    freightIncluded: j['freight_included'] as bool? ?? true,
    dutyConfidence: _s(j['duty_confidence']),
    companyAvgResponseMinutes: _in(j['company_avg_response_minutes']),
    categorySlug: _s(j['category_slug']),
  );

  final String id;
  final String slug;
  final LocalizedText title;
  final String categoryId;
  final String? imagePath;
  final String companyId;
  final String companyName;
  final String companySlug;
  final bool companyVerified;
  final double moq;
  final String unit;
  final String fobPort;

  /// MOQ'daki FOB birim fiyatı.
  final double priceAtMoqUsd;

  /// En iyi kademe birim fiyatı.
  final double bestPriceUsd;
  final int leadTimeDays;

  /// MOQ için `dest_port`'a indirilmiş tahmini birim maliyet; hesaplanamıyorsa
  /// (paketleme/navlun verisi eksik) null ve etiket gösterilmez.
  final double? landedUnitUsd;
  final String destPort;
  final int? transitDays;

  /// false: navlun oranı/paketleme yok, indirilmiş maliyet navlunsuz.
  final bool freightIncluded;
  final String? dutyConfidence;
  final int? companyAvgResponseMinutes;
  final String? categorySlug;
}

/// `list_products` sayfası (`total_count` ile).
@immutable
class ProductPage {
  const ProductPage({required this.items, required this.total, required this.offset});
  final List<ProductListItem> items;
  final int total;
  final int offset;

  bool get hasMore => offset + items.length < total;

  static ProductPage fromRows(List<Json> rows, int offset) => ProductPage(
    items: [for (final r in rows) ProductListItem.fromJson(r)],
    total: rows.isEmpty ? offset : _i(rows.first['total_count'] ?? offset + rows.length),
    offset: offset,
  );
}

@immutable
class PriceTier {
  const PriceTier({
    required this.minQty,
    required this.unitPriceUsd,
    this.landedUnitUsd,
    this.landedUnitUsdLow,
    this.landedUnitUsdHigh,
  });

  factory PriceTier.fromJson(Json j) => PriceTier(
    minQty: _d(j['min_qty']),
    unitPriceUsd: _d(j['unit_price_usd']),
    landedUnitUsd: _dn(j['landed_unit_usd']),
    landedUnitUsdLow: _dn(j['landed_unit_usd_low']),
    landedUnitUsdHigh: _dn(j['landed_unit_usd_high']),
  );

  final double minQty;
  final double unitPriceUsd;

  /// Kademenin kendi `min_qty`'sinde indirilmiş birim maliyet (`product_detail`).
  final double? landedUnitUsd;
  final double? landedUnitUsdLow;
  final double? landedUnitUsdHigh;
}

/// Görsel lisansı (`product_images.credit`).
@immutable
class ImageCredit {
  const ImageCredit({this.title, this.author, this.license, this.licenseUrl, this.sourceUrl});

  static ImageCredit? fromJson(Object? v) => v is Map<String, dynamic>
      ? ImageCredit(
          title: _s(v['title']),
          author: _s(v['author']),
          license: _s(v['license']),
          licenseUrl: _s(v['license_url']),
          sourceUrl: _s(v['source_url']),
        )
      : null;

  final String? title;
  final String? author;
  final String? license;
  final String? licenseUrl;
  final String? sourceUrl;

  /// CC BY / BY-SA: yazar ve lisans gösterilmek zorunda.
  bool get needsAttribution => (license ?? '').toUpperCase().contains('BY');
}

/// Ürün görseli: `catalog` kovasında yol + küçük sürüm (`-thumb`).
@immutable
class ImageRef {
  const ImageRef({required this.path, required this.thumbPath, this.credit});

  factory ImageRef.fromJson(Json j) => ImageRef(
    path: j['path'] as String,
    thumbPath: _s(j['thumb_path']) ?? thumbOf(j['path'] as String),
    credit: ImageCredit.fromJson(j['credit']),
  );

  /// `a/b.jpg` → `a/b-thumb.jpg` (BRIEF §2.2 küçük sürüm kuralı).
  static String thumbOf(String path) {
    final dot = path.lastIndexOf('.');
    return dot < 0 ? '$path-thumb' : '${path.substring(0, dot)}-thumb${path.substring(dot)}';
  }

  final String path;
  final String thumbPath;
  final ImageCredit? credit;
}

@immutable
class Spec {
  const Spec(this.key, this.value);
  factory Spec.fromJson(Json j) => Spec(LocalizedText.fromJson(j['k']), j['v'] as String);
  final LocalizedText key;
  final String value;
}

/// `supplier_directory` görünümü satırı.
@immutable
class SupplierSummary {
  const SupplierSummary({
    required this.id,
    required this.name,
    required this.slug,
    required this.verification,
    this.region,
    this.city,
    this.foundedYear,
    this.employeesRange,
    this.exportSince,
    this.certifications = const [],
    this.mainPort,
    this.avgResponseMinutes,
    this.ratingAvg,
    this.ratingCount = 0,
    this.logoPath,
    this.whatsapp,
  });

  factory SupplierSummary.fromJson(Json j) => SupplierSummary(
    id: j['id'] as String,
    name: j['name'] as String,
    slug: j['slug'] as String,
    verification: Verification.parse(_s(j['verification'])),
    region: _s(j['region']),
    city: _s(j['city']),
    foundedYear: _in(j['founded_year']),
    employeesRange: _s(j['employees_range']),
    exportSince: _in(j['export_since']),
    certifications: (j['certifications'] as List<dynamic>? ?? const []).cast<String>(),
    mainPort: _s(j['main_port']),
    avgResponseMinutes: _in(j['avg_response_minutes']),
    ratingAvg: _dn(j['rating_avg']),
    ratingCount: _i(j['rating_count']),
    logoPath: _s(j['logo_path']),
    whatsapp: _s(j['whatsapp']),
  );

  final String id;
  final String name;
  final String slug;
  final Verification verification;
  final String? region;
  final String? city;
  final int? foundedYear;
  final String? employeesRange;
  final int? exportSince;
  final List<String> certifications;
  final String? mainPort;
  final int? avgResponseMinutes;
  final double? ratingAvg;
  final int ratingCount;
  final String? logoPath;
  final String? whatsapp;

  bool get verified => verification == Verification.verified;
}

/// Ürün detayı: `products` + `product_images` + `price_tiers` + tedarikçi.
@immutable
class ProductDetail {
  const ProductDetail({
    required this.id,
    required this.slug,
    required this.title,
    required this.description,
    required this.specs,
    required this.categoryId,
    required this.unit,
    required this.moq,
    required this.fobPort,
    required this.leadTimeDays,
    required this.tiers,
    required this.images,
    required this.supplier,
    this.hsCode,
    this.unitsPerCarton,
    this.cartonCbm,
    this.cartonKg,
    this.sampleAvailable = false,
    this.categoryName,
    this.landed,
    this.moreFromSupplier = const [],
  });

  /// `product_detail(p_slug, p_dest_port)` yanıtı:
  /// `{product, category, images, tiers, company, landed, more_from_supplier}`.
  factory ProductDetail.fromJson(Json j) {
    final p = j['product'] as Json;
    final cat = j['category'] as Json?;
    return ProductDetail(
      id: p['id'] as String,
      slug: p['slug'] as String,
      title: LocalizedText.fromJson(p['title']),
      description: LocalizedText.fromJson(p['description']),
      specs: [for (final s in _list(p['specs'])) Spec.fromJson(s)],
      categoryId: p['category_id'] as String,
      categoryName: cat == null ? null : LocalizedText.fromJson(cat['name']),
      hsCode: _s(p['hs_code']),
      unit: p['unit'] as String,
      moq: _d(p['moq']),
      fobPort: p['fob_port'] as String,
      leadTimeDays: _i(p['lead_time_days']),
      unitsPerCarton: _dn(p['units_per_carton']),
      cartonCbm: _dn(p['carton_cbm']),
      cartonKg: _dn(p['carton_kg']),
      sampleAvailable: p['sample_available'] as bool? ?? false,
      tiers: [for (final t in _list(j['tiers'])) PriceTier.fromJson(t)]..sort((a, b) => a.minQty.compareTo(b.minQty)),
      images: [for (final i in _list(j['images'])) ImageRef.fromJson(i)],
      supplier: SupplierSummary.fromJson(j['company'] as Json),
      landed: j['landed'] == null ? null : LandedCost.fromJson(j['landed'] as Json),
      moreFromSupplier: [for (final r in _list(j['more_from_supplier'])) ProductListItem.fromJson(r)],
    );
  }

  final String id;
  final String slug;
  final LocalizedText title;
  final LocalizedText description;
  final List<Spec> specs;
  final String categoryId;
  final LocalizedText? categoryName;
  final String? hsCode;
  final String unit;
  final double moq;
  final String fobPort;
  final int leadTimeDays;
  final double? unitsPerCarton;
  final double? cartonCbm;
  final double? cartonKg;
  final bool sampleAvailable;
  final List<PriceTier> tiers;
  final List<ImageRef> images;
  final SupplierSummary supplier;

  /// MOQ dökümü (`landed`), varış limanı isteğe göre.
  final LandedCost? landed;
  final List<ProductListItem> moreFromSupplier;

  PriceTier tierFor(double qty) {
    var current = tiers.first;
    for (final t in tiers) {
      if (qty >= t.minQty) current = t;
    }
    return current;
  }
}

/// `estimate_landed_cost` çıktısı — alan adları BRIEF §2.2 ile birebir.
@immutable
class LandedCost {
  const LandedCost({
    required this.qty,
    required this.unitPriceUsd,
    required this.goodsUsd,
    required this.cartons,
    required this.cbm,
    required this.basis,
    required this.containers,
    required this.freightUsd,
    this.fclContainers = 0,
    this.lclCbm,
    this.freightFclUsd,
    this.freightLclUsd,
    this.freightIncluded = true,
    required this.insuranceUsd,
    required this.cifUsd,
    required this.dutyPct,
    required this.dutyUsd,
    required this.customsFeeUsd,
    required this.ivaPct,
    required this.ivaUsd,
    required this.totalUsd,
    required this.perUnitUsd,
    required this.fxRate,
    required this.fxAt,
    required this.totalVes,
    required this.perUnitVes,
    required this.transitDays,
    required this.originPort,
    required this.destPort,
    this.dutyBasis,
    this.dutyHsPrefix,
    this.dutyRangeLow,
    this.dutyRangeHigh,
    this.dutyConfidence,
    this.totalUsdLow,
    this.totalUsdHigh,
    this.perUnitUsdLow,
    this.perUnitUsdHigh,
    this.freightConfidence,
    this.freightAsOf,
    this.customsFeePct,
    this.hsChapter,
    this.belowMoq = false,
  });

  factory LandedCost.fromJson(Json j) => LandedCost(
    qty: _d(j['qty']),
    unitPriceUsd: _d(j['unit_price_usd']),
    goodsUsd: _d(j['goods_usd']),
    cartons: _i(j['cartons']),
    cbm: _d(j['cbm']),
    // Navlun hesaplanamazsa (paketleme/oran yok) basis null gelir.
    basis: _s(j['basis']) ?? 'lcl',
    // numeric (20261206000004): kapladığı 40HC sayısı.
    containers: _i(j['containers']),
    freightUsd: _dn(j['freight_usd']),
    fclContainers: _in(j['fcl_containers']) ?? 0,
    lclCbm: _dn(j['lcl_cbm']),
    freightFclUsd: _dn(j['freight_fcl_usd']),
    freightLclUsd: _dn(j['freight_lcl_usd']),
    freightIncluded: j['freight_included'] as bool? ?? j['freight_usd'] != null,
    insuranceUsd: _d(j['insurance_usd']),
    cifUsd: _d(j['cif_usd']),
    dutyPct: _d(j['duty_pct']),
    dutyUsd: _d(j['duty_usd']),
    customsFeeUsd: _d(j['customs_fee_usd']),
    ivaPct: _d(j['iva_pct']),
    ivaUsd: _d(j['iva_usd']),
    totalUsd: _d(j['total_usd']),
    perUnitUsd: _d(j['per_unit_usd']),
    fxRate: _d(j['fx_rate']),
    fxAt: _t(j['fx_at']),
    totalVes: _d(j['total_ves']),
    perUnitVes: _d(j['per_unit_ves']),
    transitDays: _i(j['transit_days']),
    originPort: j['origin_port'] as String,
    destPort: j['dest_port'] as String,
    dutyBasis: _s(j['duty_basis']),
    dutyHsPrefix: _s(j['duty_hs_prefix']),
    dutyRangeLow: _dn(j['duty_range_low']),
    dutyRangeHigh: _dn(j['duty_range_high']),
    dutyConfidence: _s(j['duty_confidence']),
    totalUsdLow: _dn(j['total_usd_low']),
    totalUsdHigh: _dn(j['total_usd_high']),
    perUnitUsdLow: _dn(j['per_unit_usd_low']),
    perUnitUsdHigh: _dn(j['per_unit_usd_high']),
    freightConfidence: _s(j['freight_confidence']),
    freightAsOf: _s(j['freight_as_of']),
    customsFeePct: _dn(j['customs_fee_pct']),
    hsChapter: _s(j['hs_chapter']),
    belowMoq: j['below_moq'] as bool? ?? false,
  );

  final double qty;
  final double unitPriceUsd;
  final double goodsUsd;
  final int cartons;
  final double cbm;

  /// 'lcl' (hiç tam konteyner yok, m³ payı) ya da 'fcl' (en az bir tam konteyner;
  /// artan hacim LCL olabilir — [lclCbm]).
  final String basis;

  /// Kapladığı 40HC sayısı (tavan).
  final int containers;

  /// Karma döküm: tam konteyner sayısı, artan m³ (LCL) ve iki navlun parçası.
  final int fclContainers;
  final double? lclCbm;
  final double? freightFclUsd;
  final double? freightLclUsd;

  /// Tam konteyner + artan LCL hacmi birlikte.
  bool get isMixed => isFcl && fclContainers > 0 && (lclCbm ?? 0) > 0;

  /// Paketleme verisi ya da navlun oranı yoksa null (toplam navlun hariçtir).
  final double? freightUsd;
  final bool freightIncluded;
  final double insuranceUsd;
  final double cifUsd;
  final double dutyPct;
  final double dutyUsd;
  final double customsFeeUsd;
  final double ivaPct;
  final double ivaUsd;
  final double totalUsd;
  final double perUnitUsd;
  final double fxRate;
  final DateTime fxAt;
  final double totalVes;
  final double perUnitVes;
  final int transitDays;
  final String originPort;
  final String destPort;

  bool get isFcl => basis == 'fcl';

  /// Vergi dayanağı: 'hs' (GTİP öneki) | 'chapter' (fasıl) | 'default' (%15).
  final String? dutyBasis;
  final String? dutyHsPrefix;
  final double? dutyRangeLow;
  final double? dutyRangeHigh;

  /// 'low' | 'medium' | 'high' | 'none'
  final String? dutyConfidence;
  final double? totalUsdLow;
  final double? totalUsdHigh;
  final double? perUnitUsdLow;
  final double? perUnitUsdHigh;

  /// Navlun oranının güveni ('low' = vekil oran) ve dönemi (`2026-11`).
  final String? freightConfidence;
  final String? freightAsOf;
  final double? customsFeePct;
  final String? hsChapter;
  final bool belowMoq;

  /// Birim maliyetin aralığı (vergi oranı aralığın uçlarına çekilerek) anlamlı mı.
  bool get hasRange =>
      perUnitUsdLow != null && perUnitUsdHigh != null && (perUnitUsdHigh! - perUnitUsdLow!).abs() >= 0.005;
}

/// `rfq_board` görünümü satırı (alıcı kimliği yok).
@immutable
class RfqItem {
  const RfqItem({
    required this.id,
    required this.title,
    required this.details,
    required this.lang,
    required this.translations,
    required this.qty,
    required this.unit,
    required this.destPort,
    required this.status,
    required this.quoteCount,
    required this.createdAt,
    required this.expiresAt,
    required this.buyerVerified,
    this.categoryId,
    this.targetPriceUsd,
    this.neededBy,
    this.buyerRegion,
    this.mine = false,
    this.quotedByMe = false,
  });

  factory RfqItem.fromJson(Json j) => RfqItem(
    quotedByMe: j['quoted_by_me'] as bool? ?? false,
    id: j['id'] as String,
    categoryId: _s(j['category_id']),
    title: j['title'] as String,
    details: j['details'] as String? ?? '',
    lang: j['lang'] as String? ?? 'es',
    translations: (j['translations'] as Map<String, dynamic>? ?? const {}).map(
      (k, v) => MapEntry(k, (v as Map<String, dynamic>).cast<String, String>()),
    ),
    qty: _d(j['qty']),
    unit: j['unit'] as String,
    targetPriceUsd: _dn(j['target_price_usd']),
    destPort: j['dest_port'] as String,
    neededBy: _tn(j['needed_by']),
    status: RfqStatus.parse(j['status'] as String? ?? 'open'),
    quoteCount: _i(j['quote_count']),
    createdAt: _t(j['created_at']),
    expiresAt: _t(j['expires_at']),
    buyerRegion: _s(j['buyer_region']),
    buyerVerified: j['buyer_verified'] as bool? ?? false,
    mine: (j['is_mine'] ?? j['mine']) as bool? ?? false,
  );

  final String id;
  final String? categoryId;
  final String title;
  final String details;
  final String lang;

  /// `{"tr": {"title": …, "details": …}}`
  final Map<String, Map<String, String>> translations;
  final double qty;
  final String unit;
  final double? targetPriceUsd;
  final String destPort;
  final DateTime? neededBy;
  final RfqStatus status;
  final int quoteCount;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String? buyerRegion;
  final bool buyerVerified;

  /// Oturumdaki alıcının kendi talebi mi (yalnız sahibine dolu gelir).
  final bool mine;

  /// Oturumdaki tedarikçi bu talebe (geri çekilmemiş) teklif verdi mi.
  final bool quotedByMe;

  String titleIn(String lang) => lang == this.lang ? title : (translations[lang]?['title'] ?? title);
  String detailsIn(String lang) => lang == this.lang ? details : (translations[lang]?['details'] ?? details);
}

/// Konuşma listesi satırı; karşı tarafın vitrin bilgisiyle birlikte.
@immutable
class ConversationSummary {
  const ConversationSummary({
    required this.id,
    required this.counterpart,
    required this.unread,
    this.lastMessageAt,
    this.lastMessagePreview,
    this.lastMessageKind,
    this.lastMessageTranslations = const {},
  });

  /// Sabit veri biçimi: `{id, counterpart, unread, last_message_*}`.
  factory ConversationSummary.fromJson(Json j) => ConversationSummary(
    id: j['id'] as String,
    counterpart: SupplierSummary.fromJson(j['counterpart'] as Json),
    unread: _i(j['unread']),
    lastMessageAt: _tn(j['last_message_at']),
    lastMessagePreview: _s(j['last_message_preview']),
    lastMessageKind: j['last_message_kind'] == null ? null : MessageKind.parse(j['last_message_kind'] as String),
    lastMessageTranslations: _strMap(j['last_message_translations']),
  );

  /// `conversations` satırı + `buyer`/`supplier` gömülü şirketleri; karşı taraf
  /// ve okunmamış sayısı oturumdaki rolün tarafından seçilir.
  factory ConversationSummary.fromRow(Json j, {required bool asBuyer}) => ConversationSummary(
    id: j['id'] as String,
    counterpart: SupplierSummary.fromJson((asBuyer ? j['supplier'] : j['buyer']) as Json),
    unread: _i(asBuyer ? j['buyer_unread'] : j['supplier_unread']),
    lastMessageAt: _tn(j['last_message_at']),
    lastMessagePreview: _s(j['last_message_preview']),
    lastMessageKind: j['last_message_kind'] == null ? null : MessageKind.parse(j['last_message_kind'] as String),
    lastMessageTranslations: _strMap(j['last_message_translations']),
  );

  final String id;
  final SupplierSummary counterpart;
  final int unread;
  final DateTime? lastMessageAt;
  final String? lastMessagePreview;
  final MessageKind? lastMessageKind;

  /// Son mesajın çevirileri; önizleme okuyucunun dilinde gösterilir.
  final Map<String, String> lastMessageTranslations;

  String? previewIn(String lang) => lastMessageTranslations[lang] ?? lastMessagePreview;
}

@immutable
class Message {
  const Message({
    required this.id,
    required this.conversationId,
    required this.kind,
    required this.body,
    required this.clientId,
    required this.createdAt,
    this.senderId,
    this.lang,
    this.translations = const {},
    this.attachmentPath,
    this.attachmentMeta,
    this.productId,
    this.rfqId,
    this.quoteId,
    this.systemEvent,
    this.delivery = Delivery.sent,
    this.mine = false,
  });

  factory Message.fromJson(Json j, {required String? myProfileId}) => Message(
    id: j['id'] as String,
    conversationId: j['conversation_id'] as String,
    senderId: _s(j['sender_id']),
    kind: MessageKind.parse(j['kind'] as String),
    body: j['body'] as String? ?? '',
    lang: _s(j['lang']),
    translations: (j['translations'] as Map<String, dynamic>? ?? const {}).cast<String, String>(),
    attachmentPath: _s(j['attachment_path']),
    attachmentMeta: j['attachment_meta'] as Json?,
    productId: _s(j['product_id']),
    rfqId: _s(j['rfq_id']),
    quoteId: _s(j['quote_id']),
    systemEvent: _s(j['system_event']),
    clientId: j['client_id'] as String,
    createdAt: _t(j['created_at']),
    mine: myProfileId != null && j['sender_id'] == myProfileId,
  );

  final String id;
  final String conversationId;
  final String? senderId;
  final MessageKind kind;
  final String body;
  final String? lang;
  final Map<String, String> translations;
  final String? attachmentPath;
  final Json? attachmentMeta;
  final String? productId;
  final String? rfqId;
  final String? quoteId;
  final String? systemEvent;
  final String clientId;
  final DateTime createdAt;
  final Delivery delivery;
  final bool mine;

  /// Okuyucunun dilinde metin; çeviri yoksa null (arayüz orijinali gösterir).
  String? translationFor(String lang) => this.lang == lang ? null : translations[lang];

  Message copyWith({Delivery? delivery, String? id, Map<String, String>? translations}) => Message(
    id: id ?? this.id,
    conversationId: conversationId,
    senderId: senderId,
    kind: kind,
    body: body,
    lang: lang,
    translations: translations ?? this.translations,
    attachmentPath: attachmentPath,
    attachmentMeta: attachmentMeta,
    productId: productId,
    rfqId: rfqId,
    quoteId: quoteId,
    systemEvent: systemEvent,
    clientId: clientId,
    createdAt: createdAt,
    delivery: delivery ?? this.delivery,
    mine: mine,
  );
}

@immutable
class QuoteItem {
  const QuoteItem({
    required this.id,
    required this.description,
    required this.qty,
    required this.unit,
    required this.unitPriceUsd,
    required this.cbm,
    this.productId,
    this.sort = 0,
  });

  factory QuoteItem.fromJson(Json j) => QuoteItem(
    id: j['id'] as String,
    productId: _s(j['product_id']),
    description: j['description'] as String,
    qty: _d(j['qty']),
    unit: j['unit'] as String,
    unitPriceUsd: _d(j['unit_price_usd']),
    cbm: _d(j['cbm']),
    sort: _i(j['sort']),
  );

  final String id;
  final String? productId;
  final String description;
  final double qty;
  final String unit;
  final double unitPriceUsd;
  final double cbm;
  final int sort;

  double get lineTotalUsd => qty * unitPriceUsd;
}

@immutable
class Quote {
  const Quote({
    required this.id,
    required this.number,
    required this.conversationId,
    required this.status,
    required this.incoterm,
    required this.originPort,
    required this.leadTimeDays,
    required this.validUntil,
    required this.paymentTerms,
    required this.notes,
    required this.freightUsd,
    required this.totalUsd,
    required this.totalCbm,
    required this.createdAt,
    required this.items,
    this.destPort,
    this.rfqId,
    this.respondedAt,
    this.orderId,
  });

  factory Quote.fromJson(Json j) => Quote(
    id: j['id'] as String,
    number: j['number'] as String? ?? Quote.shortNumber(j['id'] as String),
    conversationId: j['conversation_id'] as String,
    rfqId: _s(j['rfq_id']),
    status: QuoteStatus.parse(j['status'] as String),
    incoterm: Incoterm.parse(j['incoterm'] as String),
    originPort: j['origin_port'] as String,
    destPort: _s(j['dest_port']),
    leadTimeDays: _i(j['lead_time_days']),
    validUntil: _t(j['valid_until']),
    paymentTerms: j['payment_terms'] as String? ?? '',
    notes: j['notes'] as String? ?? '',
    freightUsd: _d(j['freight_usd']),
    totalUsd: _d(j['total_usd']),
    totalCbm: _d(j['total_cbm']),
    createdAt: _t(j['created_at']),
    respondedAt: _tn(j['responded_at']),
    orderId: _s(j['order_id']),
    items: [for (final i in _list(j['quote_items'])) QuoteItem.fromJson(i)]..sort((a, b) => a.sort.compareTo(b.sort)),
  );

  final String id;

  /// Gösterim için kısa numara (şemada yok; istemci `id`'den türetir).
  final String number;
  final String conversationId;
  final String? rfqId;
  final QuoteStatus status;
  final Incoterm incoterm;
  final String originPort;
  final String? destPort;
  final int leadTimeDays;
  final DateTime validUntil;
  final String paymentTerms;
  final String notes;
  final double freightUsd;
  final double totalUsd;
  final double totalCbm;
  final DateTime createdAt;
  final DateTime? respondedAt;
  final String? orderId;
  final List<QuoteItem> items;

  double get goodsUsd => items.fold(0, (s, i) => s + i.lineTotalUsd);

  /// Şemada teklif numarası yok: id'nin ilk 6 hanesinden kısa numara.
  static String shortNumber(String id) => 'COT-${id.replaceAll('-', '').substring(0, 6).toUpperCase()}';

  Quote copyWith({QuoteStatus? status, DateTime? respondedAt, String? orderId}) => Quote(
    id: id,
    number: number,
    conversationId: conversationId,
    rfqId: rfqId,
    status: status ?? this.status,
    incoterm: incoterm,
    originPort: originPort,
    destPort: destPort,
    leadTimeDays: leadTimeDays,
    validUntil: validUntil,
    paymentTerms: paymentTerms,
    notes: notes,
    freightUsd: freightUsd,
    totalUsd: totalUsd,
    totalCbm: totalCbm,
    createdAt: createdAt,
    respondedAt: respondedAt ?? this.respondedAt,
    orderId: orderId ?? this.orderId,
    items: items,
  );
}

@immutable
class OrderEvent {
  const OrderEvent({
    required this.id,
    required this.status,
    required this.note,
    required this.createdAt,
    this.attachmentPath,
  });

  factory OrderEvent.fromJson(Json j) => OrderEvent(
    id: j['id'] as String,
    status: OrderStatus.parse(j['status'] as String),
    note: j['note'] as String? ?? '',
    attachmentPath: _s(j['attachment_path']),
    createdAt: _t(j['created_at']),
  );

  final String id;
  final OrderStatus status;
  final String note;
  final String? attachmentPath;
  final DateTime createdAt;
}

@immutable
class Payment {
  const Payment({
    required this.id,
    required this.method,
    required this.amountUsd,
    required this.reference,
    required this.reportedAt,
    this.confirmedAt,
    this.proofPath,
  });

  factory Payment.fromJson(Json j) => Payment(
    id: j['id'] as String,
    method: PaymentMethod.parse(j['method'] as String),
    amountUsd: _d(j['amount_usd']),
    reference: j['reference'] as String? ?? '',
    reportedAt: _t(j['reported_at']),
    confirmedAt: _tn(j['confirmed_at']),
    proofPath: _s(j['proof_path']),
  );

  final String id;
  final PaymentMethod method;
  final double amountUsd;
  final String reference;
  final DateTime reportedAt;
  final DateTime? confirmedAt;

  /// Dekont: `docs/<order_id>/…` (özel kova; imzalı adresle açılır).
  final String? proofPath;
}

@immutable
class Order {
  const Order({
    required this.id,
    required this.number,
    required this.quoteId,
    required this.conversationId,
    required this.supplier,
    required this.status,
    required this.totalUsd,
    required this.paidUsd,
    required this.createdAt,
    required this.updatedAt,
    required this.quote,
    this.events = const [],
    this.payments = const [],
    this.vessel,
    this.blNumber,
    this.buyer,
    this.review,
  });

  factory Order.fromJson(Json j) => Order(
    review: OrderReview.fromEmbed(j['reviews'] ?? j['review']),
    id: j['id'] as String,
    number: j['number'] as String,
    quoteId: j['quote_id'] as String,
    conversationId: j['conversation_id'] as String,
    supplier: SupplierSummary.fromJson(j['supplier'] as Json),
    buyer: j['buyer'] == null ? null : SupplierSummary.fromJson(j['buyer'] as Json),
    status: OrderStatus.parse(j['status'] as String),
    totalUsd: _d(j['total_usd']),
    paidUsd: _d(j['paid_usd']),
    vessel: _s(j['vessel']),
    blNumber: _s(j['bl_number']),
    createdAt: _t(j['created_at']),
    updatedAt: _t(j['updated_at']),
    quote: Quote.fromJson(j['quote'] as Json),
    events: [for (final e in _list(j['order_events'])) OrderEvent.fromJson(e)]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt)),
    payments: [for (final p in _list(j['payments'])) Payment.fromJson(p)],
  );

  final String id;
  final String number;
  final String quoteId;
  final String conversationId;
  final SupplierSummary supplier;

  /// Alıcı şirket (tedarikçi bakışında karşı taraf).
  final SupplierSummary? buyer;
  final OrderStatus status;
  final double totalUsd;
  final double paidUsd;
  final String? vessel;
  final String? blNumber;
  final DateTime createdAt;
  final DateTime updatedAt;
  final Quote quote;
  final List<OrderEvent> events;
  final List<Payment> payments;

  /// Alıcının değerlendirmesi (yalnız teslimden sonra, bir kez).
  final OrderReview? review;

  /// Onay bekleyen ödeme bildirimleri.
  List<Payment> get pendingPayments => [
    for (final p in payments)
      if (p.confirmedAt == null) p,
  ];

  /// Kalan tutar (onaylı ödemelere göre).
  double get balanceUsd => (totalUsd - paidUsd) < 0.005 ? 0 : totalUsd - paidUsd;

  DateTime? reachedAt(OrderStatus s) {
    for (final e in events.reversed) {
      if (e.status == s) return e.createdAt;
    }
    return null;
  }
}

/// Oturumdaki kullanıcı: `profiles` + kendi `companies` satırı.
@immutable
class Account {
  const Account({
    required this.profileId,
    required this.role,
    required this.fullName,
    required this.locale,
    required this.companyId,
    required this.companyName,
    required this.companyVerification,
    this.email,
    this.phone,
    this.whatsapp,
    this.region,
    this.city,
    this.mainPort,
  });

  final String profileId;
  final AccountRole role;
  final String fullName;
  final String locale;
  final String? email;
  final String? phone;
  final String? whatsapp;
  final String companyId;
  final String companyName;
  final Verification companyVerification;
  final String? region;
  final String? city;
  final String? mainPort;

  bool get isSupplier => role == AccountRole.supplier;
}

/// `my_context()` yanıtı: her açılışta bir kez, oturum değişince yeniden.
@immutable
class MyContext {
  const MyContext({
    this.email,
    this.account,
    this.unreadMessages = 0,
    this.unreadNotifications = 0,
    this.dataSaver = false,
  });

  static const anonymous = MyContext();

  factory MyContext.fromJson(Json j) {
    final p = j['profile'] as Json?;
    final c = j['company'] as Json?;
    Account? account;
    if (p != null) {
      account = Account(
        profileId: p['id'] as String,
        role: AccountRole.parse(p['role'] as String),
        fullName: p['full_name'] as String? ?? '',
        locale: p['locale'] as String? ?? 'es',
        email: _s(j['email']),
        phone: _s(p['phone']),
        whatsapp: _s(p['whatsapp']),
        companyId: c?['id'] as String? ?? '',
        companyName: c?['name'] as String? ?? '',
        companyVerification: Verification.parse(_s(c?['verification'])),
        region: _s(c?['region']),
        city: _s(c?['city']),
        mainPort: _s(c?['main_port']),
      );
    }
    return MyContext(
      email: _s(j['email']),
      account: account,
      unreadMessages: _i(j['unread_messages']),
      unreadNotifications: _i(j['unread_notifications']),
      dataSaver: p?['data_saver'] as bool? ?? false,
    );
  }

  /// Oturum e-postası; null ise oturum yok.
  final String? email;

  /// `profiles` + `companies`; oturum var ama null ise kayıt tamamlanmamış.
  final Account? account;
  final int unreadMessages;
  final int unreadNotifications;
  final bool dataSaver;

  bool get signedIn => email != null;
  bool get needsOnboarding => signedIn && account == null;
  AccountRole? get role => account?.role;
}

/// `reference_data()` yanıtı: limanlar, kategori ağacı, kur, sabitler.
@immutable
class ReferenceData {
  const ReferenceData({required this.ports, required this.categories, this.fx, this.constants = const {}});

  factory ReferenceData.fromJson(Json j) => ReferenceData(
    ports: [for (final p in _list(j['ports'])) Port.fromJson(p)]..sort((a, b) => a.sort.compareTo(b.sort)),
    categories: [for (final c in _list(j['categories'])) Category.fromJson(c)]
      ..sort((a, b) => a.sort.compareTo(b.sort)),
    fx: j['fx'] == null ? null : FxRate.fromJson(j['fx'] as Json),
    constants: (j['constants'] as Json?) ?? const {},
  );

  final List<Port> ports;

  /// Kök kategoriler (alt kategoriler `children`).
  final List<Category> categories;
  final FxRate? fx;
  final Json constants;

  List<Port> get destinations => [
    for (final p in ports)
      if (!p.isOrigin) p,
  ];
}

/// Önbellekten ya da ağdan gelen değer ve zamanı ("son güncelleme").
@immutable
class Fresh<T> {
  const Fresh(this.value, {required this.fetchedAt, this.fromCache = false});
  final T value;
  final DateTime fetchedAt;
  final bool fromCache;
}

// ───────────────────────── Teklif / sipariş eylemleri (app-orders) ─────────────────────────

/// `reviews` satırı (sipariş başına bir; yalnız iki taraf okur).
@immutable
class OrderReview {
  const OrderReview({required this.rating, required this.comment, required this.createdAt});

  /// PostgREST gömmesi bire-bir ilişkide nesne, bazen tek elemanlı liste döner.
  static OrderReview? fromEmbed(Object? v) {
    final m = switch (v) {
      final Map<String, dynamic> m => m,
      final List<dynamic> l when l.isNotEmpty => l.first as Map<String, dynamic>,
      _ => null,
    };
    if (m == null) return null;
    return OrderReview(rating: _i(m['rating']), comment: m['comment'] as String? ?? '', createdAt: _t(m['created_at']));
  }

  final int rating;
  final String comment;
  final DateTime createdAt;
}

/// Teklif formunda seçilebilen kendi ürünü: `products` + `price_tiers`.
@immutable
class QuotableProduct {
  const QuotableProduct({
    required this.id,
    required this.slug,
    required this.title,
    required this.unit,
    required this.moq,
    required this.fobPort,
    required this.leadTimeDays,
    required this.status,
    required this.tiers,
    this.unitsPerCarton,
    this.cartonCbm,
  });

  factory QuotableProduct.fromJson(Json j) => QuotableProduct(
    id: j['id'] as String,
    slug: j['slug'] as String? ?? '',
    title: LocalizedText.fromJson(j['title']),
    unit: j['unit'] as String? ?? 'pcs',
    moq: _d(j['moq']),
    fobPort: j['fob_port'] as String? ?? 'TRMER',
    leadTimeDays: _i(j['lead_time_days']),
    status: j['status'] as String? ?? 'active',
    unitsPerCarton: _dn(j['units_per_carton']),
    cartonCbm: _dn(j['carton_cbm']),
    tiers: [for (final t in _list(j['price_tiers'])) PriceTier.fromJson(t)]
      ..sort((a, b) => a.minQty.compareTo(b.minQty)),
  );

  final String id;
  final String slug;
  final LocalizedText title;
  final String unit;
  final double moq;
  final String fobPort;
  final int leadTimeDays;

  /// `draft` | `active` (duraklatılanlar listelenmez).
  final String status;
  final double? unitsPerCarton;
  final double? cartonCbm;
  final List<PriceTier> tiers;

  /// Miktara göre kademe fiyatı: `min_qty ≤ miktar` olan en yüksek kademe;
  /// MOQ altında ilk kademe. Kademe yoksa null.
  double? priceFor(double qty) {
    if (tiers.isEmpty) return null;
    var price = tiers.first.unitPriceUsd;
    for (final t in tiers) {
      if (qty >= t.minQty) price = t.unitPriceUsd;
    }
    return price;
  }

  /// Arka uçla aynı kural (`send_quote`): ceil(miktar / koli içi) × koli m³, 3 hane.
  double? cbmFor(double qty) {
    final per = unitsPerCarton;
    final c = cartonCbm;
    if (per == null || per <= 0 || c == null || c <= 0 || qty <= 0) return null;
    return ((qty / per).ceil() * c * 1000).round() / 1000;
  }
}

/// `send_quote` kalemi.
@immutable
class QuoteDraftItem {
  const QuoteDraftItem({
    required this.description,
    required this.qty,
    required this.unit,
    required this.unitPriceUsd,
    this.productId,
    this.cbm,
  });

  final String? productId;
  final String description;
  final double qty;
  final String unit;
  final double unitPriceUsd;

  /// null: arka uç ürün paketlemesinden hesaplar (serbest kalemde 0).
  final double? cbm;

  Json toJson() => {
    'product_id': productId,
    'description': description,
    'qty': qty,
    'unit': unit,
    'unit_price_usd': unitPriceUsd,
    'cbm': cbm,
  };
}

/// `send_quote(p_conversation, p_quote, p_items)` girdisi.
@immutable
class QuoteDraft {
  const QuoteDraft({
    required this.incoterm,
    required this.originPort,
    required this.leadTimeDays,
    required this.validUntil,
    required this.paymentTerms,
    required this.items,
    this.destPort,
    this.notes = '',
    this.freightUsd = 0,
    this.rfqId,
  });

  final Incoterm incoterm;
  final String originPort;
  final String? destPort;
  final int leadTimeDays;
  final DateTime validUntil;
  final String paymentTerms;
  final String notes;

  /// Yalnız CFR/CIF'te > 0.
  final double freightUsd;
  final String? rfqId;
  final List<QuoteDraftItem> items;

  bool get includesFreight => incoterm == Incoterm.cfr || incoterm == Incoterm.cif;

  String get validUntilIso =>
      '${validUntil.year.toString().padLeft(4, '0')}-${validUntil.month.toString().padLeft(2, '0')}-'
      '${validUntil.day.toString().padLeft(2, '0')}';

  /// `p_quote`
  Json quoteJson() => {
    'incoterm': incoterm.wire,
    'origin_port': originPort,
    'dest_port': destPort,
    'lead_time_days': leadTimeDays,
    'valid_until': validUntilIso,
    'payment_terms': paymentTerms,
    'notes': notes,
    'freight_usd': includesFreight ? freightUsd : 0,
    'rfq_id': rfqId,
  };

  /// `p_items`
  List<Json> itemsJson() => [for (final i in items) i.toJson()];

  /// Arka uçla aynı toplam: Σ round(miktar × fiyat, 2) + navlun.
  double get totalUsd {
    var s = 0.0;
    for (final i in items) {
      s += (i.qty * i.unitPriceUsd * 100).round() / 100;
    }
    return ((s + (includesFreight ? freightUsd : 0)) * 100).round() / 100;
  }
}

/// Alıcının talebine gelen teklifin özeti ("Mis solicitudes").
@immutable
class RfqQuoteRef {
  const RfqQuoteRef({
    required this.id,
    required this.status,
    required this.totalUsd,
    required this.totalCbm,
    required this.incoterm,
    required this.createdAt,
    required this.conversationId,
    required this.supplierName,
    this.supplierVerified = false,
  });

  factory RfqQuoteRef.fromJson(Json j) {
    final s = j['supplier'] as Json?;
    return RfqQuoteRef(
      id: j['id'] as String,
      status: QuoteStatus.parse(j['status'] as String),
      totalUsd: _d(j['total_usd']),
      totalCbm: _d(j['total_cbm']),
      incoterm: Incoterm.parse(j['incoterm'] as String? ?? 'FOB'),
      createdAt: _t(j['created_at']),
      conversationId: j['conversation_id'] as String,
      supplierName: s?['name'] as String? ?? j['supplier_name'] as String? ?? '—',
      supplierVerified: (s?['verification'] ?? j['supplier_verification']) == 'verified',
    );
  }

  final String id;
  final QuoteStatus status;
  final double totalUsd;
  final double totalCbm;
  final Incoterm incoterm;
  final DateTime createdAt;
  final String conversationId;
  final String supplierName;
  final bool supplierVerified;

  String get number => Quote.shortNumber(id);
}

/// Alıcının kendi talebi (`rfqs`, her durum) + gelen teklifler.
@immutable
class MyRfq {
  const MyRfq({required this.rfq, required this.quotes});
  final RfqItem rfq;
  final List<RfqQuoteRef> quotes;

  /// Geri çekilmemiş teklif sayısı.
  int get activeQuotes => quotes.where((q) => q.status != QuoteStatus.withdrawn).length;
}

/// Yüklenecek dosya (sipariş belgesi / dekont).
@immutable
class UploadFile {
  const UploadFile({required this.bytes, required this.name, required this.mime});
  final Uint8List bytes;
  final String name;
  final String mime;
  int get size => bytes.length;
}
