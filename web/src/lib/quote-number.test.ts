/** quote-number.ts birim testi: teklif numarası iki istemcide aynı (Flutter domain/models.dart shortNumber). */
import { test } from "node:test";
import assert from "node:assert/strict";
import { quoteNumber } from "./quote-number.ts";

test("quoteNumber: COT- + kimliğin ilk 6 hanesi, büyük harf (Flutter ile aynı)", () => {
  assert.equal(quoteNumber("3f2a9c1e-8b7d-4e21-9a0b-1c2d3e4f5a6b"), "COT-3F2A9C");
});

test("quoteNumber: tire atılır (kısa/tireli kimlikte de Flutter'la aynı)", () => {
  assert.equal(quoteNumber("ab-cd-ef12"), "COT-ABCDEF");
});
