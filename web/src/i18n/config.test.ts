/**
 * config.ts birim testi: dil denetimi, varsayılan, yedekleme sırası tutarlılığı.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { asLang, defaultLang, fallbackOrder, isLang, langs, locales } from "./config.ts";

test("isLang yalnız es/tr/en kabul eder", () => {
  assert.equal(isLang("es"), true);
  assert.equal(isLang("ES"), false);
  assert.equal(isLang("fr"), false);
  assert.equal(isLang(""), false);
  assert.equal(isLang(null), false);
  assert.equal(isLang(["es"]), false);
});

test("isLang prototip adlarını (constructor, __proto__) reddeder", () => {
  assert.equal(isLang("constructor"), false);
  assert.equal(isLang("__proto__"), false);
});

test("asLang geçersiz girdide varsayılan dile (es) döner", () => {
  assert.equal(defaultLang, "es");
  assert.equal(asLang("xx"), "es");
  assert.equal(asLang(undefined), "es");
  assert.equal(asLang("tr"), "tr");
});

test("yedekleme sırası her dilde kendisiyle başlar ve üç dili de içerir", () => {
  for (const l of langs) {
    assert.equal(fallbackOrder[l][0], l);
    assert.deepEqual([...fallbackOrder[l]].sort(), [...langs].sort());
  }
});

test("saat dilimleri: alıcı Caracas, tedarikçi İstanbul", () => {
  assert.equal(locales.es.timeZone, "America/Caracas");
  assert.equal(locales.en.timeZone, "America/Caracas");
  assert.equal(locales.tr.timeZone, "Europe/Istanbul");
});
