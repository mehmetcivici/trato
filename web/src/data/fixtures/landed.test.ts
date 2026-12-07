/**
 * fixtures/landed.ts birim testi: kademe fiyatı seçimi ve indirilmiş maliyet (estimate) formülü.
 * Formül BRIEF'te: navlun = tam konteynerler FCL + artan hacim min(LCL payı, bir konteyner), sigorta %0,5, vergi, %1 hizmet, IVA %16.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { estimate, tierPrice } from "./landed.ts";
import type { PriceTier, Product } from "../types.ts";

const tiers = (...rows: [number, number][]): PriceTier[] => rows.map(([q, p]) => ({ min_qty: q, unit_price_usd: p }) as PriceTier);
const prod = (over: Partial<Product> = {}): Product =>
  ({ moq: 100, units_per_carton: 10, carton_cbm: 0.05, fob_port: "TRMER", hs_code: "8516.79.00", ...over }) as Product;

test("tierPrice: kademe sınırında üst kademe, altında bir önceki", () => {
  const t = tiers([100, 5], [500, 4], [1000, 3]);
  assert.equal(tierPrice(t, 499), 5);
  assert.equal(tierPrice(t, 500), 4);
  assert.equal(tierPrice(t, 999_999), 3);
});

test("tierPrice: ilk kademenin altındaki miktar ilk kademe fiyatını alır", () => {
  assert.equal(tierPrice(tiers([100, 5], [500, 4]), 1), 5);
});

test("tierPrice: sırasız kademeler sıralanır, girdi değişmez", () => {
  const t = tiers([500, 4], [100, 5]);
  assert.equal(tierPrice(t, 600), 4);
  assert.equal(t[0].min_qty, 500);
});

test("tierPrice: NaN miktar ilk kademeyi verir (karşılaştırma hep yanlış)", () => {
  assert.equal(tierPrice(tiers([100, 5], [500, 4]), Number.NaN), 5);
});

test("estimate: miktar MOQ altındaysa MOQ'a yükseltilir", () => {
  const r = estimate(prod(), tiers([100, 5]), 10, "VELAG", "2026-12-06");
  assert.equal(r.qty, 100);
  assert.equal(r.goods_usd, 500);
});

test("estimate: LCL — navlun m³ payı, sigorta %0,5, CIF toplamı", () => {
  const r = estimate(prod(), tiers([100, 5]), 100, "VELAG", "2026-12-06");
  assert.equal(r.basis, "lcl");
  assert.equal(r.cartons, 10);
  assert.equal(r.cbm, 0.5);
  assert.equal(r.freight_usd, Math.round(((0.5 * 4850) / 68) * 100) / 100);
  assert.equal(r.insurance_usd, Math.round(((r.goods_usd + r.freight_usd) * 0.5)) / 100);
  assert.equal(r.cif_usd, Math.round((r.goods_usd + r.freight_usd + r.insurance_usd) * 100) / 100);
});

test("estimate: vergi fasıl 85 (%15), hizmet %1, IVA %16 ve toplam tutarlı", () => {
  const r = estimate(prod(), tiers([100, 5]), 100, "VELAG", "2026-12-06");
  assert.equal(r.duty_pct, 15);
  assert.equal(r.iva_pct, 16);
  const sum = r.cif_usd + r.duty_usd + r.customs_fee_usd + r.iva_usd;
  assert.ok(Math.abs(r.total_usd - sum) < 0.011);
});

test("estimate: bilinmeyen fasılda varsayılan %15 vergi", () => {
  assert.equal(estimate(prod({ hs_code: "9999" }), tiers([100, 5]), 100, "VELAG", "x").duty_pct, 15);
  assert.equal(estimate(prod({ hs_code: null }), tiers([100, 5]), 100, "VELAG", "x").duty_pct, 15);
});

test("estimate: 40HC'yi doldurmayan hacim (60 m³ < 68) LCL — eski %85 eşiği yok (arka uçla aynı)", () => {
  // 1200 koli × 0,05 = 60 m³; eski fixture %85 (57,8 m³) eşiğiyle FCL sayıyordu, arka uç %100
  const r = estimate(prod({ moq: 1 }), tiers([1, 1]), 12_000, "VELAG", "x");
  assert.equal(r.basis, "lcl");
  assert.equal(r.containers, 1, "arka uç: containers = kapladığı 40HC yeri (tavan, en az 1)");
  assert.equal(r.fcl_containers, 0);
  assert.equal(r.lcl_cbm, 60);
  assert.equal(r.freight_usd, Math.round(((60 * 4850) / 68) * 100) / 100);
});

test("estimate: tam 68 m³ bir tam konteyner (fcl)", () => {
  const r = estimate(prod({ moq: 1, carton_cbm: 0.068 }), tiers([1, 1]), 10_000, "VELAG", "x");
  assert.equal(r.cbm, 68);
  assert.equal(r.basis, "fcl");
  assert.equal(r.containers, 1);
  assert.equal(r.fcl_containers, 1);
  assert.equal(r.lcl_cbm, 0);
  assert.equal(r.freight_usd, 4850);
});

test("estimate: 68 m³'ü aşan hacim — tam konteyner FCL + artan hacim min(LCL, bir konteyner daha)", () => {
  // 1500 koli × 0,05 = 75 m³ → 1 × 4850 + 7 m³ LCL (7 × 4850 / 68); eskiden 2 × 4850 = 9700
  const r = estimate(prod({ moq: 1 }), tiers([1, 1]), 15_000, "VELAG", "x");
  assert.equal(r.basis, "fcl");
  assert.equal(r.containers, 2);
  assert.equal(r.fcl_containers, 1);
  assert.equal(r.lcl_cbm, 7);
  assert.equal(r.freight_fcl_usd, 4850);
  assert.equal(r.freight_lcl_usd, 499.26);
  assert.equal(r.freight_usd, 5349.26);
  assert.ok((r.freight_usd ?? 0) < 9700);
});

test("estimate: arka uç testindeki gibi 70 m³ — 1 FCL + 2 m³ LCL (supabase/tests/03_landed_cost 'fcl:' kuralı)", () => {
  // 1400 koli × 0,05 = 70 m³; 4850 + round(4850/68 × 2, 2) = 4850 + 142,65
  const r = estimate(prod({ moq: 1 }), tiers([1, 1]), 14_000, "VELAG", "x");
  assert.equal(r.basis, "fcl");
  assert.equal(r.containers, 2);
  assert.equal(r.fcl_containers, 1);
  assert.equal(r.lcl_cbm, 2);
  assert.equal(r.freight_usd, 4992.65);
});

test("estimate: koli bilgisi yoksa hacim 0, navlun 0, çökmez", () => {
  const r = estimate(prod({ units_per_carton: null, carton_cbm: null }), tiers([100, 5]), 100, "VELAG", "x");
  assert.equal(r.cbm, 0);
  assert.equal(r.freight_usd, 0);
});

test("estimate: kur çarpımı VES tutarını ve birim başı maliyeti verir", () => {
  const r = estimate(prod(), tiers([100, 5]), 100, "VELAG", "2026-12-06");
  assert.equal(r.fx_at, "2026-12-06");
  assert.equal(r.total_ves, Math.round(r.total_usd * (r.fx_rate as number) * 100) / 100);
  assert.ok(Math.abs(r.per_unit_usd - r.total_usd / r.qty) < 0.0001);
});

test("estimate: bilinmeyen varış limanında ilk tarifeye düşer (çökmez)", () => {
  const r = estimate(prod(), tiers([100, 5]), 100, "ZZZZZ" as never, "x");
  assert.ok((r.freight_usd ?? 0) > 0);
});

test("tierPrice: boş kademe listesi anlamlı hata verir (TypeError değil)", () => {
  assert.throws(() => tierPrice([], 10), { name: "RangeError", message: /no_price_tiers/ });
});
