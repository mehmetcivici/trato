/**
 * product-rules.ts birim testi: ondalık okuma (es/tr/en tuzakları), GTİP, kademe doğrulama, ürün doğrulama, 40HC sığma.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import {
  checkTiers,
  containerFit,
  formatInput,
  MAX_IMAGES,
  MAX_SPECS,
  MAX_TIERS,
  normalizeHs,
  parseDecimal,
  validateProduct,
  type ProductDraft,
} from "./product-rules.ts";

test("parseDecimal (es): ondalık virgül '0,4' → 0.4", () => {
  assert.equal(parseDecimal("0,4", "es"), 0.4);
  assert.equal(parseDecimal("0,4", "tr"), 0.4);
});

test("parseDecimal (es/tr): tek nokta + 3 hane binliktir, '1.000' → 1000", () => {
  assert.equal(parseDecimal("1.000", "es"), 1000);
  assert.equal(parseDecimal("1.000", "tr"), 1000);
});

test("parseDecimal (es): '0.045' ve '4.82' belirsiz → hata (NaN; ortak kural, src/lib/decimal.ts)", () => {
  assert.ok(Number.isNaN(parseDecimal("0.045", "es")));
  assert.ok(Number.isNaN(parseDecimal("4.82", "es")));
});

test("parseDecimal (es): '1.234,56' ve '1.234.567'", () => {
  assert.equal(parseDecimal("1.234,56", "es"), 1234.56);
  assert.equal(parseDecimal("1.234.567", "es"), 1234567);
});

test("parseDecimal (en): '1,234.56' ve '1,000' → 1000", () => {
  assert.equal(parseDecimal("1,234.56", "en"), 1234.56);
  assert.equal(parseDecimal("1,000", "en"), 1000);
});

test("parseDecimal: $ öneki, boşluk ve NBSP atılır", () => {
  assert.equal(parseDecimal("$4.82", "en"), 4.82);
  assert.equal(parseDecimal("1 000", "es"), 1000);
  assert.equal(parseDecimal("1 000", "es"), 1000);
});

test("parseDecimal: boş, yalnız boşluk, null, undefined → null", () => {
  for (const v of ["", "   ", null, undefined]) assert.equal(parseDecimal(v, "es"), null);
});

test("parseDecimal: okunamayan girdi NaN (null değil)", () => {
  for (const v of ["abc", "1e3", "٣", ".5", "5.", "+5", "NaN", "Infinity", "12abc", "1,2,3"]) {
    assert.ok(Number.isNaN(parseDecimal(v, "es")), v);
  }
});

test("parseDecimal: negatif sayı okunur (doğrulama reddeder)", () => {
  assert.equal(parseDecimal("-5", "es"), -5);
});

test("parseDecimal: kötü niyetli girdi (HTML, javascript:, çok uzun dize) NaN", () => {
  assert.ok(Number.isNaN(parseDecimal("<script>1</script>", "es")));
  assert.ok(Number.isNaN(parseDecimal("javascript:alert(1)", "en")));
  assert.ok(Number.isNaN(parseDecimal("9".repeat(100_000) + "x", "es")));
});

test("parseDecimal: aşırı büyük rakam dizisi sonlu olmayabilir ama çökmez", () => {
  assert.equal(typeof parseDecimal("9".repeat(400), "en"), "number");
});

test("parseDecimal (en): ondalık virgül yazan 'en' kullanıcısı '0,4' → hata (eskiden sessizce 4)", () => {
  assert.ok(Number.isNaN(parseDecimal("0,4", "en")));
});

test("formatInput: es/tr virgül, en nokta, 4 ondalığa yuvarlar", () => {
  assert.equal(formatInput(1234.5, "es"), "1234,5");
  assert.equal(formatInput(1234.5, "en"), "1234.5");
  assert.equal(formatInput(1.23456789, "es"), "1,2346");
});

test("formatInput: null, undefined, NaN → boş", () => {
  assert.equal(formatInput(null, "es"), "");
  assert.equal(formatInput(undefined, "es"), "");
  assert.equal(formatInput(Number.NaN, "es"), "");
});

test("formatInput ∘ parseDecimal gidiş-dönüş (es ve en)", () => {
  for (const n of [0.4, 0.045, 1000, 4.82, 12345.6789]) {
    assert.equal(parseDecimal(formatInput(n, "es"), "es"), n, `es ${n}`);
    assert.equal(parseDecimal(formatInput(n, "en"), "en"), n, `en ${n}`);
  }
});

test("normalizeHs: nokta, boşluk, tire atılır", () => {
  assert.equal(normalizeHs("8516.79-00 00"), "8516790000");
  assert.equal(normalizeHs("85.16 79"), "851679");
});

test("normalizeHs: null/undefined → boş dize", () => {
  assert.equal(normalizeHs(null), "");
  assert.equal(normalizeHs(undefined), "");
});

const base = (): ProductDraft => ({
  title: { tr: "Termos", es: "", en: "" },
  description: { tr: "", es: "", en: "" },
  category: "cat1",
  hs_code: "8516.79",
  unit: "pcs",
  moq: "100",
  fob_port: "TRMER",
  lead_time: "30",
  sample: false,
  upc: "10",
  carton_cbm: "0,05",
  carton_kg: "8",
  tiers: [
    { qty: "100", price: "5" },
    { qty: "500", price: "4,5" },
  ],
  specs: [],
  images: [],
});

test("validateProduct: geçerli taslak ok", () => {
  const v = validateProduct(base(), "es", true);
  assert.equal(v.ok, true);
  assert.deepEqual(v.fields, {});
});

test("validateProduct: boş ve yalnız boşluk başlık 'required'", () => {
  const d = base();
  d.title.tr = "   ";
  assert.equal(validateProduct(d, "es", false).fields.title_tr, "required");
});

test("validateProduct: 160 karakter sınırı (161 → too_long)", () => {
  const d = base();
  d.title.tr = "a".repeat(160);
  assert.equal(validateProduct(d, "es", false).fields.title_tr, undefined);
  d.title.tr = "a".repeat(161);
  assert.equal(validateProduct(d, "es", false).fields.title_tr, "too_long");
});

test("validateProduct: GTİP biçimi — 3 hane ve harf reddedilir, 4–12 hane kabul", () => {
  for (const [hs, bad] of [["851", true], ["8516", false], ["851679000012", false], ["8516790000123", true], ["85a6", true], ["", false]] as const) {
    const d = base();
    d.hs_code = hs;
    assert.equal(validateProduct(d, "es", false).fields.hs_code === "hs_format", bad, hs);
  }
});

test("validateProduct: birim listesi dışı 'invalid'", () => {
  const d = base();
  d.unit = "dozen";
  assert.equal(validateProduct(d, "es", false).fields.unit, "invalid");
});

test("validateProduct: MOQ boş required; 0, negatif, NaN, 1e10 positive", () => {
  const d = base();
  d.moq = "";
  assert.equal(validateProduct(d, "es", false).fields.moq, "required");
  for (const m of ["0", "-1", "abc", "10000000000"]) {
    d.moq = m;
    assert.equal(validateProduct(d, "es", false).fields.moq, "positive", m);
  }
});

test("validateProduct: hazırlık süresi 0..365 tamsayı", () => {
  const d = base();
  for (const [v, code] of [["0", undefined], ["365", undefined], ["366", "integer"], ["-1", "integer"], ["1,5", "integer"], ["", "required"]] as const) {
    d.lead_time = v;
    assert.equal(validateProduct(d, "es", false).fields.lead_time, code, v);
  }
});

test("validateProduct: koli bilgileri isteğe bağlı ama sıfır/negatif reddedilir", () => {
  const d = base();
  d.upc = "";
  d.carton_cbm = "";
  d.carton_kg = "";
  assert.equal(validateProduct(d, "es", false).ok, true);
  d.upc = "0";
  d.carton_cbm = "-1";
  d.carton_kg = "abc";
  const f = validateProduct(d, "es", false).fields;
  assert.equal(f.upc, "positive");
  assert.equal(f.carton_cbm, "positive");
  assert.equal(f.carton_kg, "positive");
});

test("validateProduct: yayında kademe zorunlu, taslakta değil", () => {
  const d = base();
  d.tiers = [{ qty: "", price: "" }];
  assert.equal(validateProduct(d, "es", true).fields.tiers, "need_tier");
  assert.equal(validateProduct(d, "es", false).fields.tiers, undefined);
});

test(`validateProduct: ${MAX_TIERS}'dan fazla kademe, ${MAX_SPECS}'dan fazla özellik, ${MAX_IMAGES}'dan fazla görsel too_many`, () => {
  const d = base();
  d.tiers = Array.from({ length: MAX_TIERS + 1 }, (_, i) => ({ qty: String(100 + i), price: String(50 - i) }));
  d.specs = Array.from({ length: MAX_SPECS + 1 }, () => ({ k: { tr: "k", es: "", en: "" }, v: "v" }));
  d.images = Array.from({ length: MAX_IMAGES + 1 }, (_, i) => `i${i}`);
  const f = validateProduct(d, "es", false).fields;
  assert.equal(f.tiers, "too_many");
  assert.equal(f.specs, "too_many");
  assert.equal(f.images, "too_many");
});

test("validateProduct: özellik satırı — anahtarsız değer, uzun değer geçersiz; tamamen boş atlanır", () => {
  const d = base();
  d.specs = [
    { k: { tr: "", es: "", en: "" }, v: "" },
    { k: { tr: "", es: "color", en: "" }, v: "rojo" },
    { k: { tr: "Renk", es: "", en: "" }, v: "x".repeat(201) },
    { k: { tr: "Renk", es: "", en: "" }, v: "kırmızı" },
  ];
  assert.deepEqual(Object.keys(validateProduct(d, "es", false).specs).sort(), ["1", "2"]);
});

test("validateProduct: emoji ve sağdan sola başlık geçerli", () => {
  const d = base();
  d.title.tr = "😀 مرحبا";
  assert.equal(validateProduct(d, "es", false).fields.title_tr, undefined);
});

test("checkTiers: doğru sıralı kademe sorunsuz; boş satır atlanır", () => {
  const t = [{ qty: "100", price: "5" }, { qty: "", price: "" }, { qty: "500", price: "4" }];
  assert.deepEqual(checkTiers(t, 100, "es"), {});
});

test("checkTiers: ilk kademe MOQ'a eşit olmalı", () => {
  assert.deepEqual(checkTiers([{ qty: "50", price: "5" }], 100, "es"), { 0: ["first_moq"] });
});

test("checkTiers: miktar artan olmalı, eşit miktar order_qty", () => {
  const out = checkTiers([{ qty: "100", price: "5" }, { qty: "100", price: "4" }], 100, "es");
  assert.deepEqual(out, { 1: ["order_qty"] });
});

test("checkTiers: fiyat azalan olmalı, eşit ya da yüksek fiyat order_price", () => {
  const out = checkTiers([{ qty: "100", price: "5" }, { qty: "500", price: "5" }], 100, "es");
  assert.deepEqual(out, { 1: ["order_price"] });
});

test("checkTiers: sıfır, negatif ve okunamayan miktar/fiyat", () => {
  const out = checkTiers([{ qty: "0", price: "-1" }, { qty: "x", price: "" }], null, "es");
  assert.deepEqual(out[0], ["qty", "price"]);
  assert.deepEqual(out[1], ["qty", "price"]);
});

test("checkTiers: es ondalık virgüllü fiyat ('4,5') geçerli", () => {
  assert.deepEqual(checkTiers([{ qty: "100", price: "5,0" }, { qty: "500", price: "4,5" }], 100, "es"), {});
});

test("containerFit: hacimden koli sayısı, birim ve kg toplamı", () => {
  assert.deepEqual(containerFit(10, 0.5, 20), { cartons: 136, byVolume: 136, weightLimited: false, units: 1360, kg: 2720 });
});

test("containerFit: ağırlık sınırlayıcıysa weightLimited", () => {
  const r = containerFit(1, 0.01, 100)!;
  assert.equal(r.weightLimited, true);
  assert.equal(r.cartons, 265);
});

test("containerFit: hacim yok / sıfır / negatif / NaN → null", () => {
  for (const c of [null, 0, -1, Number.NaN]) assert.equal(containerFit(1, c, 1), null);
});

test("containerFit: koli konteynerden büyükse 0 koli", () => {
  assert.equal(containerFit(1, 100, 1)!.cartons, 0);
});

test("containerFit: upc ve kg yoksa units/kg null", () => {
  const r = containerFit(null, 1, null)!;
  assert.equal(r.units, null);
  assert.equal(r.kg, null);
});
