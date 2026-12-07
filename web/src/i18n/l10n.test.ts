/**
 * l10n.ts birim testi: l10n yedekleme sırası, fill yer tutucuları, plural.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { fill, l10n, plural } from "./l10n.ts";

test("l10n: istenen dil varsa o döner", () => {
  assert.equal(l10n({ es: "hola", tr: "merhaba", en: "hi" }, "tr"), "merhaba");
});

test("l10n: tr eksikse es, es de yoksa en (tr → es → en)", () => {
  assert.equal(l10n({ es: "hola", en: "hi" }, "tr"), "hola");
  assert.equal(l10n({ en: "hi" }, "tr"), "hi");
});

test("l10n: es eksikse en, sonra tr (es → en → tr)", () => {
  assert.equal(l10n({ en: "hi", tr: "merhaba" }, "es"), "hi");
  assert.equal(l10n({ tr: "merhaba" }, "es"), "merhaba");
});

test("l10n: yalnız boşluk olan değer boş sayılır", () => {
  assert.equal(l10n({ es: "   ", en: "hi" }, "es"), "hi");
});

test("l10n: null, undefined ve boş nesne boş dize verir", () => {
  assert.equal(l10n(null, "es"), "");
  assert.equal(l10n(undefined, "tr"), "");
  assert.equal(l10n({}, "en"), "");
});

test("l10n: dize olmayan değer atlanır", () => {
  assert.equal(l10n({ es: 5 as unknown as string, en: "hi" }, "es"), "hi");
});

test("l10n: emoji ve sağdan sola metin olduğu gibi döner", () => {
  assert.equal(l10n({ es: "😀 مرحبا" }, "es"), "😀 مرحبا");
});

test("fill: {anahtar} yer tutucularını doldurur, tekrarı da", () => {
  assert.equal(fill("{n} días ({n})", { n: 3 }), "3 días (3)");
});

test("fill: bilinmeyen yer tutucu aynen kalır", () => {
  assert.equal(fill("{a} {b}", { a: "x" }), "x {b}");
});

test("fill: 0 değeri boş sayılmaz", () => {
  assert.equal(fill("{n}", { n: 0 }), "0");
});

test("fill: değer içindeki yer tutucu ve $& yeniden işlenmez", () => {
  assert.equal(fill("{a}", { a: "{b}", b: 1 }), "{b}");
  assert.equal(fill("{a}", { a: "$&" }), "$&");
});

test("fill: nesne prototipi anahtarları ({constructor}) yer tutucu sayılmaz", () => {
  assert.equal(fill("{constructor}", {}), "{constructor}");
  assert.equal(fill("{toString}", {}), "{toString}");
});

test("fill: HTML değeri olduğu gibi yerleşir (kaçışlama çağıranın işi)", () => {
  assert.equal(fill("{a}", { a: "<b>x</b>" }), "<b>x</b>");
});

test("plural (es): 1 tekil, 0 ve çoğul 'other'", () => {
  const f = { one: "{n} caja", other: "{n} cajas" };
  assert.equal(plural("es", 1, f), "1 caja");
  assert.equal(plural("es", 0, f), "0 cajas");
  assert.equal(plural("es", 12, f), "12 cajas");
});

test("plural (tr): her sayı other biçiminde", () => {
  assert.equal(plural("tr", 1, { one: "{n} koli", other: "{n} koli" }), "1 koli");
});

test("plural: extra.n sayıyı biçimli metinle değiştirir", () => {
  assert.equal(plural("es", 1000, { one: "{n} caja", other: "{n} cajas" }, { n: "1.000" }), "1.000 cajas");
});
