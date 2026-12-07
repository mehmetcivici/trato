/// YALNIZ SABİT VERİ İÇİN: `estimate_landed_cost` RPC'sinin yerini tutar.
///
/// BRIEF §1.1: hesap tek yerde (RPC) yapılır, istemciler formülü kopyalamaz.
/// Bu dosya ikinci dalgada Supabase deposu devreye girince kullanılmaz;
/// yalnız sabit veri deposu ve testler çağırır. Kalemler BRIEF ile aynıdır:
/// navlun payı (m³) + sigorta + gümrük vergisi (GTİP faslı) + gümrük hizmet
/// bedeli + IVA; USD ve BCV kuruyla Bs.
library;

import 'dart:math' as math;

import '../../domain/models.dart';

/// Sigorta: (FOB + navlun) × %0,5.
const double fixtureInsurancePct = 0.5;

double _r2(double v) => (v * 100).roundToDouble() / 100;
double _r4(double v) => (v * 10000).roundToDouble() / 10000;

Json estimateLandedCostFixture({
  required Json product,
  required double qty,
  required String destPort,
  required List<Json> freightRates,
  required List<Json> dutyRates,
  required Json fx,
  String? categoryHsChapter,
}) {
  double n(Object? v) => (v as num).toDouble();
  // Web sabit verisiyle aynı: MOQ altı miktar MOQ'ya yükseltilir.
  qty = math.max(qty, n(product['moq']));

  final tiers = [...(product['price_tiers'] as List<dynamic>).cast<Json>()]
    ..sort((a, b) => n(a['min_qty']).compareTo(n(b['min_qty'])));
  var unitPrice = n(tiers.first['unit_price_usd']);
  for (final t in tiers) {
    if (qty >= n(t['min_qty'])) unitPrice = n(t['unit_price_usd']);
  }
  final goods = qty * unitPrice;

  final upc = product['units_per_carton'] == null ? 1.0 : n(product['units_per_carton']);
  final cartonCbm = product['carton_cbm'] == null ? 0.0 : n(product['carton_cbm']);
  final cartons = (qty / upc).ceil();
  final cbm = cartons * cartonCbm;

  final origin = product['fob_port'] as String;
  final rate = freightRates.firstWhere(
    (r) => r['origin_port'] == origin && r['dest_port'] == destPort,
    orElse: () => throw ArgumentError('Navlun yok: $origin → $destPort'),
  );
  final usable = n(rate['usable_cbm']);
  final boxUsd = n(rate['usd']);

  // Arka uç `private.landed_calc` (20261206000004): tam konteynerler FCL + artan
  // hacim için min(artanın LCL bedeli, bir konteyner daha). LCL = 40HC oranının m³ payı.
  final cbm3 = (cbm * 1000).roundToDouble() / 1000;
  final containers = math.max(1, (cbm3 / usable).ceil());
  var full = (cbm3 / usable).floor();
  var rest = cbm3 - full * usable;
  var lclUsd = _r2(boxUsd / usable * rest);
  if (rest > 0 && lclUsd >= boxUsd) {
    full += 1;
    rest = 0;
    lclUsd = 0;
  }
  final fclUsd = _r2(full * boxUsd);
  final bool fcl = full > 0;
  // Arka uçta olduğu gibi her kalem 2 haneye yuvarlanır; toplam, yuvarlanmış
  // kalemlerin toplamıdır (döküm toplamı tutar).
  final goodsR = _r2(goods);
  final freight = _r2(fclUsd + lclUsd);
  final insurance = _r2((goodsR + freight) * fixtureInsurancePct / 100);
  final cif = goodsR + freight + insurance;

  final hs = product['hs_code'] as String?;
  final chapter = hs != null && hs.length >= 2 ? hs.substring(0, 2) : categoryHsChapter;
  final duty = dutyRates.firstWhere(
    (d) => d['hs_chapter'] == chapter,
    orElse: () => const {'ad_valorem_pct': 15, 'iva_pct': 16, 'customs_fee_pct': 1},
  );
  final dutyPct = n(duty['ad_valorem_pct']);
  final ivaPct = n(duty['iva_pct']);
  final feePct = n(duty['customs_fee_pct']);

  final dutyUsd = _r2(cif * dutyPct / 100);
  final fee = _r2(cif * feePct / 100);
  final iva = _r2((cif + dutyUsd + fee) * ivaPct / 100);
  final total = cif + dutyUsd + fee + iva;
  final fxRate = n(fx['rate']);

  // Arka uçtaki gibi: vergi oranı aralığın uçlarına çekilir, diğer kalemler aynı.
  final rangeLow = math.max(0.0, dutyPct - 5);
  final rangeHigh = dutyPct + 10;
  double totalAt(double pct) {
    final d = _r2(cif * pct / 100);
    return cif + d + fee + _r2((cif + d + fee) * ivaPct / 100);
  }

  return {
    'qty': qty,
    'unit_price_usd': unitPrice,
    'goods_usd': goodsR,
    'cartons': cartons,
    'cbm': (cbm * 1000).roundToDouble() / 1000,
    'basis': fcl ? 'fcl' : 'lcl',
    'containers': containers,
    'fcl_containers': full,
    'lcl_cbm': (rest * 1000).roundToDouble() / 1000,
    'freight_fcl_usd': fclUsd,
    'freight_lcl_usd': lclUsd,
    'freight_usd': freight,
    'freight_included': true,
    'insurance_usd': insurance,
    'cif_usd': _r2(cif),
    'duty_pct': dutyPct,
    'duty_usd': dutyUsd,
    'customs_fee_usd': fee,
    'iva_pct': ivaPct,
    'iva_usd': iva,
    'total_usd': _r2(total),
    'per_unit_usd': _r4(total / qty),
    'fx_rate': fxRate,
    'fx_at': fx['fetched_at'],
    'total_ves': _r2(total * fxRate),
    'per_unit_ves': _r2(total / qty * fxRate),
    'transit_days': rate['transit_days'],
    'origin_port': origin,
    'duty_basis': 'chapter',
    'duty_hs_prefix': null,
    'duty_range_low': rangeLow,
    'duty_range_high': rangeHigh,
    'duty_confidence': 'medium',
    'total_usd_low': _r2(totalAt(rangeLow)),
    'total_usd_high': _r2(totalAt(rangeHigh)),
    'per_unit_usd_low': _r4(totalAt(rangeLow) / qty),
    'per_unit_usd_high': _r4(totalAt(rangeHigh) / qty),
    'freight_confidence': 'low',
    'freight_as_of': '2026-11',
    'customs_fee_pct': feePct,
    'hs_chapter': chapter,
    'below_moq': false,
    'dest_port': destPort,
  };
}
