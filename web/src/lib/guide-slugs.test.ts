/**
 * guide-slugs.ts birim testi.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { GUIDE_SLUGS, isGuideSlug } from "./guide-slugs.ts";

test("isGuideSlug bilinen konuları kabul eder", () => {
  for (const s of GUIDE_SLUGS) assert.equal(isGuideSlug(s), true);
});

test("isGuideSlug yol gezintisi ve prototip adlarını reddeder", () => {
  for (const s of ["", "../etc/passwd", "como-funciona/", "COMO-FUNCIONA", "constructor", "__proto__", "como-funciona\0"]) {
    assert.equal(isGuideSlug(s), false, s);
  }
});

test("konu adları benzersiz", () => {
  assert.equal(new Set(GUIDE_SLUGS).size, GUIDE_SLUGS.length);
});
