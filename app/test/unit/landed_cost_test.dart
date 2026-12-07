import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/fixture/fixture_data.dart';
import 'package:trato/data/fixture/landed_cost.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/domain/models.dart';

import '../helpers.dart';

void main() {
  final data = FixtureData(testNow);
  Json product(String id) => data.products.firstWhere((p) => p['id'] == id);

  Json estimate(String id, double qty, String port) => estimateLandedCostFixture(
    product: product(id),
    qty: qty,
    destPort: port,
    freightRates: FixtureData.freightRates,
    dutyRates: FixtureData.dutyRates,
    fx: data.fx,
  );

  test('çıktı BRIEF §2.2 alanlarının tamamını taşır', () {
    final j = estimate('p-termo-1l', 1200, 'VELAG');
    const keys = [
      'qty',
      'unit_price_usd',
      'goods_usd',
      'cartons',
      'cbm',
      'basis',
      'containers',
      'freight_usd',
      'freight_included',
      'insurance_usd',
      'cif_usd',
      'duty_pct',
      'duty_usd',
      'customs_fee_usd',
      'iva_pct',
      'iva_usd',
      'total_usd',
      'per_unit_usd',
      'fx_rate',
      'fx_at',
      'total_ves',
      'per_unit_ves',
      'transit_days',
      'origin_port',
      'dest_port',
    ];
    expect(j.keys.toSet().containsAll(keys), isTrue, reason: 'eksik: ${keys.toSet().difference(j.keys.toSet())}');
    expect(() => LandedCost.fromJson(j), returnsNormally);
  });

  test('termo 1 L × 1.200 → La Guaira: kalemler formülle tutarlı (LCL)', () {
    final k = LandedCost.fromJson(estimate('p-termo-1l', 1200, 'VELAG'));

    // Kademe: 1.000+ → 3,85 $
    expect(k.unitPriceUsd, 3.85);
    expect(k.goodsUsd, closeTo(4620, 0.001));
    // 24'lü koli → 50 koli × 0,085 m³
    expect(k.cartons, 50);
    expect(k.cbm, closeTo(4.25, 1e-9));
    expect(k.basis, 'lcl');
    expect(k.containers, 1); // arka uç: greatest(ceil(cbm / 68), 1)

    // Navlun = m³ × (40HC navlunu / 68 m³); TRMER→VELAG 4.850 $, 24 gün
    const freight = 4.25 * 4850 / 68;
    const insurance = (4620 + freight) * 0.005;
    const cif = 4620 + freight + insurance;
    const duty = cif * 0.20; // fasıl 96
    const fee = cif * 0.01;
    const iva = (cif + duty + fee) * 0.16;
    const total = cif + duty + fee + iva;

    expect(k.freightUsd, closeTo(freight, 0.006));
    expect(k.insuranceUsd, closeTo(insurance, 0.006));
    expect(k.cifUsd, closeTo(cif, 0.011));
    expect(k.dutyPct, 20);
    expect(k.dutyUsd, closeTo(duty, 0.011));
    expect(k.customsFeeUsd, closeTo(fee, 0.011));
    expect(k.ivaPct, 16);
    expect(k.ivaUsd, closeTo(iva, 0.011));
    expect(k.totalUsd, closeTo(total, 0.03));
    expect(k.totalUsd, closeTo(6944.66, 0.01));
    expect(k.perUnitUsd, closeTo(total / 1200, 0.0001));
    expect(k.totalVes, closeTo(k.totalUsd * 389.42, 0.01));
    expect(k.transitDays, 24);
    expect(k.originPort, 'TRMER');
    expect(k.destPort, 'VELAG');

    // Kalemlerin toplamı toplamı verir (yuvarlama payı içinde).
    final sum = k.goodsUsd + k.freightUsd! + k.insuranceUsd + k.dutyUsd + k.customsFeeUsd + k.ivaUsd;
    // Arka uçta olduğu gibi toplam = yuvarlanmış kalemlerin toplamı (tam eşit).
    expect(sum, closeTo(k.totalUsd, 1e-9));
  });

  test('karma: tam konteynerler FCL + artan hacim LCL payı (arka uç 20261206000004)', () {
    final k = LandedCost.fromJson(estimate('p-porcelanato', 6000, 'VELAG'));
    // 6.000 / 1,44 = 4.166,7 → 4.167 koli × 0,0245 = 102,092 m³ → 1 × 40HC + 34,092 m³ LCL
    expect(k.cartons, 4167);
    expect(k.basis, 'fcl');
    expect(k.containers, 2, reason: 'kapladığı 40HC sayısı (tavan)');
    expect(k.fclContainers, 1);
    expect(k.lclCbm, closeTo(34.092, 1e-9));
    expect(k.freightFclUsd, 5150); // TRIST → VELAG
    expect(k.freightLclUsd, closeTo(5150 / 68 * 34.092, 0.006));
    expect(k.freightUsd, closeTo(k.freightFclUsd! + k.freightLclUsd!, 1e-9));
    expect(k.unitPriceUsd, 5.80);
  });

  test('sunucu yanıtı: containers numeric, basis yok (navlun hesaplanamadı) → çökmez', () {
    final j = estimate('p-termo-1l', 1200, 'VELAG')
      ..['containers'] = 2.0
      ..['basis'] = null
      ..['fcl_containers'] = 1.0
      ..['lcl_cbm'] = 2.0
      ..['freight_fcl_usd'] = 6800
      ..['freight_lcl_usd'] = 200;
    final k = LandedCost.fromJson(j);
    expect(k.containers, 2);
    expect(k.fclContainers, 1);
    expect(k.freightLclUsd, 200);
  });

  test('68 m³ altı ortak konteyner payıdır (LCL), eşik arka uçla aynı', () {
    // 2.700 m² → 1.875 koli × 0,0245 = 45,94 m³ (< 68): LCL
    final k = LandedCost.fromJson(estimate('p-porcelanato', 2700, 'VELAG'));
    expect(k.basis, 'lcl');
    expect(k.freightUsd, closeTo(k.cbm * 5150 / 68, 0.05));
  });

  test('MOQ altı miktar MOQ\'ya yükseltilir (web sabit verisiyle aynı)', () {
    final k = LandedCost.fromJson(estimate('p-termo-1l', 100, 'VELAG'));
    expect(k.qty, 500);
    expect(k.unitPriceUsd, 4.10);
  });

  test('varış limanı navlunu ve yol süresini değiştirir', () {
    final lag = LandedCost.fromJson(estimate('p-termo-1l', 1200, 'VELAG'));
    final mar = LandedCost.fromJson(estimate('p-termo-1l', 1200, 'VEMAR'));
    expect(mar.freightUsd!, greaterThan(lag.freightUsd!));
    expect(mar.transitDays, 31);
  });

  test('depo arayüzü: list_products satırındaki indirilmiş maliyet = MOQ hesabı', () async {
    final backend = FixtureBackend(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore());
    final rows = (await backend.listProducts(const ProductQuery(query: 'termo 1 L'))).items;
    final row = rows.firstWhere((r) => r.id == 'p-termo-1l');
    final k = await backend.estimateLandedCost(productId: 'p-termo-1l', qty: row.moq, destPort: 'VELAG');
    expect(row.landedUnitUsd, k.perUnitUsd);
    expect(row.priceAtMoqUsd, 4.10);
    expect(row.bestPriceUsd, 3.60);
    await backend.dispose();
  });
}
