/** lang-pref.ts birim testi: proxy.ts'ten ayrılan saf işlevler (Accept-Language seçimi, güvenli dönüş adresi). */
import { test } from "node:test";
import assert from "node:assert/strict";
import { preferredLang, safeNext } from "./lang-pref.ts";

test("preferredLang: geçerli çerez başlığı ezer", () => {
  assert.equal(preferredLang("tr", "en-US,en;q=0.9"), "tr");
  assert.equal(preferredLang("xx", "en-US"), "en");
});

test("preferredLang: q sırasına göre desteklenen ilk dil; yoksa es", () => {
  assert.equal(preferredLang(undefined, "de-DE,tr;q=0.8,en;q=0.9"), "en");
  assert.equal(preferredLang(undefined, "de,fr"), "es");
  assert.equal(preferredLang(undefined, null), "es");
  assert.equal(preferredLang(undefined, ""), "es");
});

test("preferredLang: q=0 'kabul edilmez' demektir, seçilmez", () => {
  assert.equal(preferredLang(undefined, "en;q=0,tr;q=0.1"), "tr");
  assert.equal(preferredLang(undefined, "en;q=0"), "es");
});

test("preferredLang: geçersiz q (abc) yok sayılır (1 değil, sıralamayı bozmaz)", () => {
  assert.equal(preferredLang(undefined, "en;q=abc,tr;q=0.5"), "tr");
});

test("preferredLang: boşluklu parametre ('en; q=0.5') doğru okunur", () => {
  assert.equal(preferredLang(undefined, "en; q=0.5, tr ; q=0.9"), "tr");
  assert.equal(preferredLang(undefined, " TR-tr , en;q=0.2"), "tr");
});

test("safeNext: yalnız aynı dil altındaki site içi yollar", () => {
  assert.equal(safeNext("/es/pedidos?x=1", "es"), "/es/pedidos?x=1");
  assert.equal(safeNext("/es", "es"), "/es");
  assert.equal(safeNext("/es?q=1", "es"), "/es?q=1");
  for (const v of [null, "", "//evil.com", "https://evil.com", "/tr/pedidos", "/esx", "/es.evil.com", "/es\\\\evil", "/es/\\\\evil.com"]) {
    assert.equal(safeNext(v, "es"), "/es", String(v));
  }
});
