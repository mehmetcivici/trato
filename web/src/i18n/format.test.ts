/**
 * format.ts birim testi: sayı/para/yüzde/tarih biçimleri, işaret, saat dilimi (Caracas UTC−4, İstanbul UTC+3).
 * Çalıştır: npm test
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { BUSINESS_TIME_ZONE, dayKey, daysBetween, fmt } from "./format.ts";

test("es: binlik nokta, ondalık virgül", () => {
  assert.equal(fmt("es").dec2(1234.5), "1.234,50");
  assert.equal(fmt("es").int(1234567), "1.234.567");
});

test("es: dört haneli sayıda da binlik ayırıcı var (useGrouping always)", () => {
  assert.equal(fmt("es").int(1234), "1.234");
  assert.equal(fmt("es").int(9999), "9.999");
});

test("en: binlik virgül, ondalık nokta", () => {
  assert.equal(fmt("en").dec2(1234.5), "1,234.50");
});

test("tr: yüzde işareti öne, es: boşlukla arkaya, en: bitişik", () => {
  assert.equal(fmt("tr").pct(16), "%16");
  assert.equal(fmt("es").pct(16), "16 %");
  assert.equal(fmt("en").pct(16), "16%");
});

test("usd: 1 doların altında 3 ondalığa kadar, üstünde 2 ondalık", () => {
  assert.equal(fmt("es").usd(0.045), "$0,045");
  assert.equal(fmt("es").usd(0.4), "$0,40");
  assert.equal(fmt("es").usd(4.82), "$4,82");
});

test("usd: sıfır 2 ondalıkla yazılır", () => {
  assert.equal(fmt("es").usd(0), "$0,00");
});

test("usd: negatif tutarda eksi işareti $'ın önünde", () => {
  assert.equal(fmt("es").usd(-5), "-$5,00");
  assert.equal(fmt("en").usd(-0.5), "-$0.50");
  assert.equal(fmt("es").ves(-1971.468), "-Bs. 1.971,47");
});

test("eksi sıfır ve sıfıra yuvarlanan negatif işaretsiz yazılır", () => {
  assert.equal(fmt("es").int(-0), "0");
  assert.equal(fmt("es").dec2(-0.001), "0,00");
  assert.equal(fmt("en").usd0(-0.2), "$0");
  assert.equal(fmt("es").cbm(-0.01), "0 m³");
});

test("ves: Bs. öneki ve 2 ondalık", () => {
  assert.equal(fmt("es").ves(1971.468), "Bs. 1.971,47");
});

test("çok büyük sayı gruplanır, taşmaz", () => {
  assert.equal(fmt("en").usd(1e15), "$1,000,000,000,000,000.00");
});

test("NaN ve Infinity çökmez", () => {
  assert.equal(fmt("en").int(NaN), "NaN");
  assert.equal(fmt("en").int(Infinity), "∞");
});

test("cbm: en çok 1 ondalık, cbm3: en çok 3", () => {
  assert.equal(fmt("es").cbm(2.45), "2,5 m³");
  assert.equal(fmt("es").cbm3(0.0456), "0,046 m³");
});

test("tarih (es): dic noktasız, Caracas günü — UTC 02:00 önceki güne düşer", () => {
  assert.equal(fmt("es").date("2026-12-05"), "5 dic 2026");
  assert.equal(fmt("es").date("2026-12-05T02:00:00Z"), "4 dic 2026");
});

test("tarih (tr): İstanbul saat dilimi — UTC 23:30 ertesi güne geçer", () => {
  assert.equal(fmt("tr").date("2026-12-05T23:30:00Z"), "6 Ara 2026");
  assert.equal(fmt("tr").date("2026-12-05T02:00:00Z"), "5 Ara 2026");
});

test("yalnız gün (YYYY-MM-DD) saat dilimi kaymasına uğramaz", () => {
  for (const lang of ["es", "tr", "en"] as const) assert.match(fmt(lang).dateShort("2026-03-01"), /1/);
  assert.equal(fmt("es").dateShort("2026-03-01"), "1 mar");
  assert.equal(fmt("tr").dateShort("2026-03-01"), "1 Mar");
});

test("Date nesnesi de kabul edilir", () => {
  assert.equal(fmt("en").date(new Date("2026-12-05T12:00:00Z")), "Dec 5, 2026");
});

test("saat: Caracas'ta UTC−4", () => {
  assert.match(fmt("en").time("2026-12-05T02:00:00Z"), /^10:00\s?PM$/);
  assert.equal(fmt("tr").time("2026-12-05T02:00:00Z"), "05:00".replace(/^0/, ""));
});

test("haftanın günü kısa adı", () => {
  assert.equal(fmt("en").weekday("2026-12-05"), "Sat");
  assert.equal(fmt("es").weekday("2026-12-05"), "sáb");
});

test("fmt aynı dil için aynı örneği önbellekten verir", () => {
  assert.equal(fmt("es"), fmt("es"));
});

test("geçersiz tarih dizesi RangeError fırlatır (çağıran denetlemeli)", () => {
  assert.throws(() => fmt("es").date("basura"), RangeError);
});

test("daysBetween: takvim günü farkı, ters yönde negatif", () => {
  assert.equal(daysBetween("2026-12-05", "2026-12-07"), 2);
  assert.equal(daysBetween("2026-12-07", "2026-12-05"), -2);
  assert.equal(daysBetween("2026-12-05", "2026-12-05"), 0);
});

test("daysBetween: ay ve yıl sınırı, artık yıl", () => {
  assert.equal(daysBetween("2026-12-31", "2027-01-01"), 1);
  assert.equal(daysBetween("2028-02-28", "2028-03-01"), 2);
});

test("dayKey: saat dilimine göre takvim günü; saf tarih (YYYY-MM-DD) olduğu gibi", () => {
  // Caracas 9 Ara 21:00 = 10 Ara 01:00Z
  assert.equal(dayKey("2026-12-10T01:00:00Z", "America/Caracas"), "2026-12-09");
  assert.equal(dayKey("2026-12-10T01:00:00Z", "Europe/Istanbul"), "2026-12-10");
  assert.equal(dayKey("2026-12-10", "America/Caracas"), "2026-12-10");
  assert.equal(dayKey(new Date("2026-12-31T23:30:00-04:00"), "America/Caracas"), "2026-12-31");
});

test("daysBetween: varsayılan iş saat dilimi America/Caracas (arka uçla aynı)", () => {
  assert.equal(BUSINESS_TIME_ZONE, "America/Caracas");
  // kapanış 10 Ara; Caracas 9 Ara 21:00 (UTC 10 Ara 01:00) → 1 gün kaldı (UTC'ye göre 0 diyordu)
  assert.equal(daysBetween("2026-12-10T01:00:00Z", "2026-12-10"), 1);
  // kapanış günü Caracas 20:30 (UTC ertesi gün 00:30) → 0 (UTC'ye göre −1)
  assert.equal(daysBetween("2026-12-11T00:30:00Z", "2026-12-10"), 0);
});

test("daysBetween: sohbet 'Hoy/Ayer' görüntüleyenin saat diliminde", () => {
  // Caracas 21:00'de, aynı gün 10:00'da yazılan mesaj → 0 (Hoy), UTC'ye göre 1 (Ayer) diyordu
  assert.equal(daysBetween("2026-12-09T14:00:00Z", "2026-12-10T01:00:00Z", "America/Caracas"), 0);
  assert.equal(daysBetween("2026-12-09T14:00:00Z", "2026-12-10T01:00:00Z", "Europe/Istanbul"), 1);
});
