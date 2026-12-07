/**
 * fx-refresh.ts birim testi — gerçek ağ ve veritabanı yok; taklit fetch + bellek içi depo.
 * Çalıştır: node --test src/lib/fx-refresh.test.ts
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { allowedDeviation, bearerMatches, FX_SOURCE_LABEL, FX_SOURCE_URL, refreshFx, type FxStore } from "./fx-refresh.ts";

function store(latest: number | null) {
  const rows: { rate: number; source: string }[] = [];
  const s: FxStore = { latest: async () => latest, insert: async (r) => void rows.push(r) };
  return { s, rows };
}
const reply = (body: unknown, init: ResponseInit = {}) => (async () => new Response(JSON.stringify(body), { status: 200, ...init })) as unknown as typeof fetch;

test("başarılı: promedio okunur, 6 ondalığa yuvarlanır, kaynak etiketiyle yazılır, yalnız genel istek gider", async () => {
  const seen: { url: string; init?: RequestInit }[] = [];
  const f = (async (url: string, init?: RequestInit) => {
    seen.push({ url, init });
    return new Response(JSON.stringify({ moneda: "USD", fuente: "oficial", promedio: 935.48191234, fechaActualizacion: "2026-12-04T00:00:00-04:00" }));
  }) as unknown as typeof fetch;
  const { s, rows } = store(935.4819);
  const r = await refreshFx({ fetch: f, store: s });
  assert.equal(r.status, 200);
  assert.deepEqual(rows, [{ rate: 935.481912, source: FX_SOURCE_LABEL }]);
  assert.equal(seen[0].url, FX_SOURCE_URL);
  assert.equal(seen[0].init?.method, "GET");
  assert.equal(seen[0].init?.body, undefined);
  const h = seen[0].init?.headers as Record<string, string>;
  assert.deepEqual(Object.keys(h).sort(), ["Accept", "User-Agent"]);
  assert.ok(seen[0].init?.signal, "zaman aşımı sinyali");
});

test("kayıt yokken makul mutlak aralıkta yazar", async () => {
  const { s, rows } = store(null);
  const r = await refreshFx({ fetch: reply({ promedio: 400 }), store: s });
  assert.equal(r.status, 200);
  assert.equal(rows.length, 1);
});

for (const [ad, body] of [
  ["promedio yok", { moneda: "USD" }],
  ["promedio dize", { promedio: "935,48" }],
  ["promedio sıfır", { promedio: 0 }],
  ["promedio negatif", { promedio: -3 }],
  ["promedio null", { promedio: null }],
  ["gövde dizi", [1, 2]],
  ["gövde null", null],
] as const) {
  test(`bozuk yanıt → 422, yazmaz (${ad})`, async () => {
    const { s, rows } = store(935);
    const r = await refreshFx({ fetch: reply(body), store: s });
    assert.equal(r.status, 422);
    assert.equal((r.body as { error: string }).error, "fx_invalid_response");
    assert.equal(rows.length, 0);
  });
}

test("JSON olmayan gövde → 502, yazmaz", async () => {
  const f = (async () => new Response("<html>", { status: 200 })) as unknown as typeof fetch;
  const { s, rows } = store(935);
  const r = await refreshFx({ fetch: f, store: s });
  assert.equal(r.status, 502);
  assert.equal(rows.length, 0);
});

test("kaynak 5xx ya da ağ hatası → 502, yazmaz", async () => {
  const { s, rows } = store(935);
  const r1 = await refreshFx({ fetch: (async () => new Response("x", { status: 503 })) as unknown as typeof fetch, store: s });
  assert.equal(r1.status, 502);
  const r2 = await refreshFx({ fetch: (async () => { throw new TypeError("fetch failed"); }) as unknown as typeof fetch, store: s });
  assert.equal(r2.status, 502);
  assert.equal(rows.length, 0);
});

test("son kayda göre ±%20'den fazla sapma → 422, yazmaz; sınırın içi yazılır", async () => {
  const a = store(1000);
  const up = await refreshFx({ fetch: reply({ promedio: 1201 }), store: a.s });
  assert.equal(up.status, 422);
  assert.equal((up.body as { error: string }).error, "fx_out_of_range");
  const down = await refreshFx({ fetch: reply({ promedio: 799 }), store: a.s });
  assert.equal(down.status, 422);
  assert.equal(a.rows.length, 0);
  const edge = await refreshFx({ fetch: reply({ promedio: 1190 }), store: a.s });
  assert.equal(edge.status, 200);
  assert.equal(a.rows.length, 1);
});

test("kayıt yokken mutlak aralık dışı → 422", async () => {
  const { s, rows } = store(null);
  const r = await refreshFx({ fetch: reply({ promedio: 0.5 }), store: s });
  assert.equal(r.status, 422);
  assert.equal(rows.length, 0);
});

test("depo yazma hatası → 500", async () => {
  const s: FxStore = { latest: async () => 935, insert: async () => { throw new Error("db"); } };
  const r = await refreshFx({ fetch: reply({ promedio: 936 }), store: s });
  assert.equal(r.status, 500);
});

test("yetki: doğru Bearer geçer; yok, yanlış, farklı şema reddedilir", async () => {
  assert.equal(await bearerMatches("Bearer s3cret", "s3cret"), true);
  assert.equal(await bearerMatches("bearer s3cret", "s3cret"), true);
  assert.equal(await bearerMatches(null, "s3cret"), false);
  assert.equal(await bearerMatches("Bearer yanlis", "s3cret"), false);
  assert.equal(await bearerMatches("s3cret", "s3cret"), false);
  assert.equal(await bearerMatches("Basic s3cret", "s3cret"), false);
  assert.equal(await bearerMatches("Bearer ", "s3cret"), false);
});

// O4: sapma her zaman son kayda göre ve geçersiz kılma yolu yoktu → cron birkaç hafta durunca ya da devalüasyonda
// kur kalıcı olarak kilitleniyordu. Eşik son kaydın yaşına göre genişler (gün başına +%2, en çok %200).
const NOW = Date.parse("2026-12-06T12:00:00Z");
const daysAgo = (d: number) => new Date(NOW - d * 86_400_000).toISOString();
function agedStore(rate: number, at: string) {
  const rows: { rate: number; source: string }[] = [];
  const s: FxStore = { latest: async () => ({ rate, at }), insert: async (r) => void rows.push(r) };
  return { s, rows };
}

test("allowedDeviation: 1 güne kadar %20, sonra gün başına +%2, %200'de durur", () => {
  assert.equal(allowedDeviation(0), 0.2);
  assert.equal(allowedDeviation(1), 0.2);
  assert.equal(Math.round(allowedDeviation(11) * 1000) / 1000, 0.4);
  assert.equal(allowedDeviation(10_000), 2);
  assert.equal(allowedDeviation(Number.NaN), 0.2);
});

test("taze kayıt (bugün): %20'yi aşan sapma yine 422", async () => {
  const a = agedStore(1000, daysAgo(0.2));
  const r = await refreshFx({ fetch: reply({ promedio: 1300 }), store: a.s, now: NOW });
  assert.equal(r.status, 422);
  assert.equal(a.rows.length, 0);
});

test("21 gün önceki kayda göre %55 artış kabul edilir (eşik %60) — kalıcı kilit yok", async () => {
  const a = agedStore(1000, daysAgo(21));
  const r = await refreshFx({ fetch: reply({ promedio: 1550 }), store: a.s, now: NOW });
  assert.equal(r.status, 200);
  assert.equal(a.rows.length, 1);
});

test("eski kayıtta bile eşik dışı sapma 422 ve yanıtta izin verilen eşik yazar", async () => {
  const a = agedStore(1000, daysAgo(6));
  const r = await refreshFx({ fetch: reply({ promedio: 1400 }), store: a.s, now: NOW });
  assert.equal(r.status, 422);
  assert.equal((r.body as unknown as { allowed: number }).allowed, 0.3);
});
