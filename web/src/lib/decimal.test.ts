/**
 * decimal.ts birim testi — ortak sayı okuma kuralı (web + Flutter aynı):
 * "yerel ayarın ondalık işareti kabul edilir; diğer işaret yalnız geçerli binlik gruplaması (tam 3'lü gruplar)
 *  ise kabul edilir; aksi halde hata". Belirsiz girdi sessizce yanlış sayıya dönüşmez (NaN → alan hatası).
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { parseDecimal, parseDecimalOrNaN } from "./decimal.ts";

const NaN_ = Number.NaN;
// beklenen: sayı | null (boş) | NaN (hata)
const table: Record<"es" | "tr" | "en", Record<string, number | null>> = {
  es: {
    "0,4": 0.4,
    "0.4": NaN_, // nokta es'de binlik; "0.4" geçerli gruplama değil
    "1.000": 1000,
    "1,000": 1, // es'de virgül ondalık
    "1.000,5": 1000.5,
    "1,000.5": NaN_,
    "4,0": 4,
    "0.580": NaN_, // "0" ile başlayan grup geçerli binlik değil (eski teklif formu 580 yapıyordu)
    "": null,
    " ": null,
    abc: NaN_,
    "-1": -1,
    "1e3": NaN_,
  },
  tr: {} as Record<string, number | null>,
  en: {
    "0,4": NaN_, // virgül en'de binlik; "0,4" geçerli gruplama değil (eskiden 4)
    "0.4": 0.4,
    "1.000": 1,
    "1,000": 1000,
    "1.000,5": NaN_,
    "1,000.5": 1000.5,
    "4,0": NaN_,
    "0.580": 0.58,
    "": null,
    " ": null,
    abc: NaN_,
    "-1": -1,
    "1e3": NaN_,
  },
};
table.tr = table.es;

for (const lang of ["es", "tr", "en"] as const) {
  for (const [raw, want] of Object.entries(table[lang])) {
    test(`parseDecimal ${lang} ${JSON.stringify(raw)} → ${String(want)}`, () => {
      const got = parseDecimal(raw, lang);
      if (want === null) assert.equal(got, null);
      else if (Number.isNaN(want)) assert.ok(Number.isNaN(got), `NaN beklendi, gelen ${got}`);
      else assert.equal(got, want);
    });
  }
}

test("parseDecimal: çoklu binlik grupları ve boşluk/NBSP/$", () => {
  assert.equal(parseDecimal("1.234.567,89", "es"), 1234567.89);
  assert.equal(parseDecimal("1,234,567.89", "en"), 1234567.89);
  assert.equal(parseDecimal("1 000", "es"), 1000);
  assert.equal(parseDecimal("1 000,5", "es"), 1000.5);
  assert.equal(parseDecimal("$4.82", "en"), 4.82);
});

test("parseDecimal: bozuk gruplama hata", () => {
  for (const v of ["1.00", "1.0000", "12.34.5", "1..000", ".000", "1.000.", "1,2,3"]) {
    assert.ok(Number.isNaN(parseDecimal(v, "es")), `es ${v}`);
  }
  for (const v of ["1,00", "1,0000", "1,,000", "1.2.3"]) {
    assert.ok(Number.isNaN(parseDecimal(v, "en")), `en ${v}`);
  }
});

test("parseDecimal: ondalık kısımda grup işareti olmaz", () => {
  assert.ok(Number.isNaN(parseDecimal("1,000.000", "es")));
  assert.ok(Number.isNaN(parseDecimal("1.000,000", "en")));
});

test("parseDecimal: işaretsiz/yarım sayılar ve kötü girdi hata", () => {
  for (const v of [".5", "5,", "+5", "NaN", "Infinity", "12abc", "<b>1</b>", "--1", "1-"]) {
    assert.ok(Number.isNaN(parseDecimal(v, "es")), v);
  }
});

test("parseDecimalOrNaN: boş → NaN (sayı bekleyen alanlar için)", () => {
  assert.ok(Number.isNaN(parseDecimalOrNaN("", "es")));
  assert.equal(parseDecimalOrNaN("2,5", "es"), 2.5);
});
