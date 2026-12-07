/**
 * labels.ts birim testi: birimli miktar, yanıt süresi, göreli zaman.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { qtyShort, qtyWithUnit, relativeTime, responseTime, unitShort } from "./labels.ts";

// Dict["units"] şekli: { short, one, other }
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const units: any = {
  pcs: { short: "pza", one: "pieza", other: "piezas" },
  set: { short: "juego", one: "juego", other: "juegos" },
};
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const sup: any = { respondsMin: "Responde en ~{n} min", respondsH: "Responde en ~{n} h" };

test("unitShort: bilinmeyen birimde kodun kendisi", () => {
  assert.equal(unitShort(units, "pcs"), "pza");
  assert.equal(unitShort(units, "zzz" as never), "zzz");
});

test("qtyWithUnit: 1 tekil, çoğul ve binlik ayırıcı", () => {
  assert.equal(qtyWithUnit("es", units, "pcs", 1), "1 pieza");
  assert.equal(qtyWithUnit("es", units, "pcs", 1000), "1.000 piezas");
});

test("qtyWithUnit: kesirli miktar 2 ondalıkla (0,5 → çoğul)", () => {
  assert.equal(qtyWithUnit("es", units, "pcs", 0.5), "0,50 piezas");
});

test("qtyWithUnit: bilinmeyen birim koduyla çökmez", () => {
  assert.equal(qtyWithUnit("es", units, "zzz" as never, 2), "2 zzz");
});

test("qtyShort: kısaltma varsa kısaltma, kısaltma değilse çoğul sözcük", () => {
  assert.equal(qtyShort("es", units, "pcs", 1000), "1.000 pza");
  assert.equal(qtyShort("es", units, "set", 1000), "1.000 juegos");
});

test("responseTime: null → null", () => {
  assert.equal(responseTime(sup, null), null);
});

test("responseTime: dakika 5'e yuvarlanır, en az 5", () => {
  assert.equal(responseTime(sup, 2), "Responde en ~5 min");
  assert.equal(responseTime(sup, 0), "Responde en ~5 min");
  assert.equal(responseTime(sup, 17), "Responde en ~15 min");
});

test("responseTime: 58 dakika '60 min' değil '1 h' olur", () => {
  assert.equal(responseTime(sup, 58), "Responde en ~1 h");
});

test("responseTime: saat yuvarlanır", () => {
  assert.equal(responseTime(sup, 120), "Responde en ~2 h");
  assert.equal(responseTime(sup, 90), "Responde en ~2 h");
});

test("responseTime: NaN ve Infinity 'NaN h' üretmez, null verir", () => {
  assert.equal(responseTime(sup, Number.NaN), null);
  assert.equal(responseTime(sup, Number.POSITIVE_INFINITY), null);
});

const now = new Date("2026-12-06T12:00:00Z");

test("relativeTime: dakikadan kısa 'bu dakika'", () => {
  assert.equal(relativeTime("es", "2026-12-06T11:59:30Z", now), "este minuto");
  assert.equal(relativeTime("tr", "2026-12-06T12:00:00Z", now), "bu dakika");
});

test("relativeTime: geçmiş saat ve gelecek gün", () => {
  assert.equal(relativeTime("es", "2026-12-06T10:00:00Z", now), "hace 2 horas");
  assert.equal(relativeTime("tr", "2026-12-06T10:00:00Z", now), "2 saat önce");
  assert.equal(relativeTime("es", "2026-12-07T12:00:00Z", now), "mañana");
});

test("relativeTime: 30 günden eski ay cinsinden", () => {
  assert.equal(relativeTime("es", "2026-10-06T12:00:00Z", now), "hace 2 meses");
});

test("relativeTime: geçersiz tarih fırlatmaz, boş dize verir", () => {
  assert.equal(relativeTime("es", "bozuk", now), "");
  assert.equal(relativeTime("en", "", now), "");
});
