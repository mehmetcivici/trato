/**
 * supabase/map.ts birim testi: numeric (dize) → number eşlemesi.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { mapLanded, mapOrder, mapProduct, mapTier, num, numOrNull } from "./map.ts";

test("num: sayı aynen, sayı dizesi sayıya", () => {
  assert.equal(num(5), 5);
  assert.equal(num("12.50"), 12.5);
  assert.equal(num("-3"), -3);
});

test("num: null, undefined, boş dize → 0", () => {
  assert.equal(num(null), 0);
  assert.equal(num(undefined), 0);
  assert.equal(num(""), 0);
});

test("num: okunamayan dize NaN olur (sessizce 0 değil)", () => {
  assert.ok(Number.isNaN(num("abc")));
});

test("num: yalnız boşluk dizesi 0 (Number('  ') === 0)", () => {
  assert.equal(num("  "), 0);
});

test("numOrNull: null/undefined/boş dize → null, 0 korunur", () => {
  assert.equal(numOrNull(null), null);
  assert.equal(numOrNull(undefined), null);
  assert.equal(numOrNull(""), null);
  assert.equal(numOrNull(0), 0);
  assert.equal(numOrNull("0"), 0);
  assert.equal(numOrNull("7.5"), 7.5);
});

test("mapTier: numeric dizeler sayıya, freight_included yoksa undefined", () => {
  const t = mapTier({ min_qty: "100", unit_price_usd: "4.82", landed_unit_usd: null });
  assert.equal(t.min_qty, 100);
  assert.equal(t.unit_price_usd, 4.82);
  assert.equal(t.landed_unit_usd, null);
  assert.equal(t.freight_included, undefined);
});

test("mapTier: freight_included false korunur", () => {
  assert.equal(mapTier({ min_qty: 1, unit_price_usd: 1, freight_included: false }).freight_included, false);
});

test("mapProduct: specs dizi değilse boş dizi, koli alanları null kalır", () => {
  const p = mapProduct({ moq: "50", lead_time_days: "20", specs: null, units_per_carton: null });
  assert.equal(p.moq, 50);
  assert.deepEqual(p.specs, []);
  assert.equal(p.units_per_carton, null);
});

test("mapOrder: tutarlar sayıya çevrilir", () => {
  const o = mapOrder({ total_usd: "1000.5", paid_usd: "0" });
  assert.equal(o.total_usd, 1000.5);
  assert.equal(o.paid_usd, 0);
});

test("mapLanded: numeric dizeler sayıya, boş aralık alanları null, kur yoksa null", () => {
  const l = mapLanded({ qty: "10", total_usd: "123.45", freight_usd: null, fx_rate: null, duty_range_low: "5" });
  assert.equal(l.qty, 10);
  assert.equal(l.total_usd, 123.45);
  assert.equal(l.freight_usd, null);
  assert.equal(l.fx_rate, null);
  assert.equal(l.duty_range_low, 5);
  assert.equal(l.duty_range_high, null);
});

test("mapLanded: karma navlun dökümü (fcl_containers, lcl_cbm, freight_fcl_usd, freight_lcl_usd) sayıya; containers numeric", () => {
  const l = mapLanded({ basis: "fcl", containers: "2", fcl_containers: "1", lcl_cbm: "2.000", freight_fcl_usd: "6800.00", freight_lcl_usd: "200.00", freight_usd: "7000.00" });
  assert.equal(l.containers, 2);
  assert.equal(l.fcl_containers, 1);
  assert.equal(l.lcl_cbm, 2);
  assert.equal(l.freight_fcl_usd, 6800);
  assert.equal(l.freight_lcl_usd, 200);
  const old = mapLanded({ basis: "lcl", containers: 1 });
  assert.equal(old.fcl_containers, undefined, "eski RPC çıktısında alan yoksa undefined");
});
