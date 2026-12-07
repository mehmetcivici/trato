/** money.ts birim testi: satır tutarı DB ile aynı yuvarlanır (round(qty × fiyat, 2), yarım yukarı). */
import { test } from "node:test";
import assert from "node:assert/strict";
import { lineAmount, subtotalOf } from "./money.ts";

test("lineAmount: kayan nokta hatası yarımı aşağı çekmez (50 × 0,1003 = 5,015 → 5,02; DB ile aynı)", () => {
  assert.equal(lineAmount(50, 0.1003), 5.02);
  assert.equal(lineAmount(3, 0.335), 1.01);
  assert.equal(lineAmount(1000, 3.85), 3850);
  assert.equal(lineAmount(7, 1.005), 7.04);
});

test("subtotalOf: ara toplam = RPC toplamı − navlun (Σ satır + navlun = toplam)", () => {
  assert.equal(subtotalOf({ total_usd: 5.02 + 120, freight_usd: 120 }), 5.02);
  assert.equal(subtotalOf({ total_usd: 1.01, freight_usd: 0 }), 1.01);
});
