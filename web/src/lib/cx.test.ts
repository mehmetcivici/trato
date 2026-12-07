/**
 * cx.ts birim testi.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { cx } from "./cx.ts";

test("cx: yanlış değerleri atar, kalanları boşlukla birleştirir", () => {
  assert.equal(cx("a", false, null, undefined, "", "b"), "a b");
});

test("cx: hiçbiri yoksa boş dize", () => {
  assert.equal(cx(false, null), "");
  assert.equal(cx(), "");
});
