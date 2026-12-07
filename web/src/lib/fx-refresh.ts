/**
 * BCV resmi kurunu güncelleme mantığı (saf: fetch ve veritabanı dışarıdan verilir; birim testte taklit).
 * Bu dosya `@/` takma adı kullanmaz ki `node --test` ile doğrudan çalışsın.
 * Kaynak: https://ve.dolarapi.com/v1/dolares/oficial → `promedio` (kullanıcıya/projeye ait bilgi gönderilmez).
 */
export const FX_SOURCE_URL = "https://ve.dolarapi.com/v1/dolares/oficial";
export const FX_SOURCE_LABEL = "BCV (dolarapi)";
/** Son kayda göre izin verilen en büyük sapma (oran) — taze kayıt için. */
export const FX_MAX_DEVIATION = 0.2;
/** Son kayıt eskidikçe eşik genişler: ilk günden sonra gün başına bu kadar (cron durdu / devalüasyon → kalıcı kilit olmasın). */
export const FX_DEVIATION_PER_DAY = 0.02;
/** Genişleyen eşiğin üst sınırı (oran). */
export const FX_DEVIATION_CAP = 2;

/** Son kaydın yaşına (gün) göre izin verilen sapma. */
export function allowedDeviation(ageDays: number): number {
  const extra = Number.isFinite(ageDays) ? Math.max(0, ageDays - 1) * FX_DEVIATION_PER_DAY : 0;
  return Math.min(FX_DEVIATION_CAP, FX_MAX_DEVIATION + extra);
}
/** Kayıt yokken mutlak makul aralık (Bs./USD). */
export const FX_ABSOLUTE_RANGE: [number, number] = [1, 1_000_000];
export const FX_TIMEOUT_MS = 8000;

export type FxStore = {
  /** En son USD→VES kuru (tercihen kayıt anıyla: eşik yaşa göre genişler); yoksa null. */
  latest(): Promise<number | { rate: number; at: string } | null>;
  insert(row: { rate: number; source: string }): Promise<void>;
};

export type FxResult =
  | { status: 200; body: { ok: true; rate: number; source: string; previous: number | null } }
  | { status: 422 | 502 | 500; body: { error: string; [k: string]: unknown } };

export async function refreshFx(deps: { fetch: typeof fetch; store: FxStore; now?: number }): Promise<FxResult> {
  let json: unknown;
  try {
    const res = await deps.fetch(FX_SOURCE_URL, {
      method: "GET",
      headers: { Accept: "application/json", "User-Agent": "fx-refresh/1.0" },
      cache: "no-store",
      redirect: "error",
      signal: AbortSignal.timeout(FX_TIMEOUT_MS),
    });
    if (!res.ok) return { status: 502, body: { error: "fx_source_error", upstream_status: res.status } };
    json = await res.json();
  } catch {
    return { status: 502, body: { error: "fx_source_unreachable" } };
  }

  const promedio = typeof json === "object" && json !== null ? (json as Record<string, unknown>).promedio : undefined;
  if (typeof promedio !== "number" || !Number.isFinite(promedio) || promedio <= 0) {
    return { status: 422, body: { error: "fx_invalid_response" } };
  }
  // numeric(18,6): 6 ondalığa yuvarla
  const rate = Math.round(promedio * 1e6) / 1e6;

  let previous: number | null;
  let previousAt: string | null = null;
  try {
    const last = await deps.store.latest();
    previous = last === null ? null : typeof last === "number" ? last : last.rate;
    if (last !== null && typeof last === "object") previousAt = last.at;
  } catch {
    return { status: 500, body: { error: "fx_store_error" } };
  }
  if (previous !== null) {
    const dev = Math.abs(rate / previous - 1);
    const ageDays = previousAt ? ((deps.now ?? Date.now()) - Date.parse(previousAt)) / 86_400_000 : 0;
    const allowed = Math.round(allowedDeviation(ageDays) * 1e4) / 1e4;
    if (dev > allowed) {
      // izleme: ret günlüğe düşer (cron çıktısı); eşik her gün genişlediği için kalıcı kilit olmaz
      console.warn("[fx-refresh] fx_out_of_range", { rate, previous, previousAt, deviation: dev, allowed });
      return { status: 422, body: { error: "fx_out_of_range", rate, previous, previous_at: previousAt, deviation: Math.round(dev * 1e4) / 1e4, allowed } };
    }
  } else if (rate < FX_ABSOLUTE_RANGE[0] || rate > FX_ABSOLUTE_RANGE[1]) {
    return { status: 422, body: { error: "fx_out_of_range", rate, previous } };
  }

  try {
    await deps.store.insert({ rate, source: FX_SOURCE_LABEL });
  } catch {
    return { status: 500, body: { error: "fx_store_error" } };
  }
  return { status: 200, body: { ok: true, rate, source: FX_SOURCE_LABEL, previous } };
}

/** Sabit süreli karşılaştırma ile `Authorization: Bearer <secret>` denetimi. */
export async function bearerMatches(header: string | null, secret: string): Promise<boolean> {
  const token = header?.match(/^Bearer\s+(.+)$/i)?.[1] ?? "";
  const enc = new TextEncoder();
  const [a, b] = await Promise.all([crypto.subtle.digest("SHA-256", enc.encode(token)), crypto.subtle.digest("SHA-256", enc.encode(secret))]);
  const x = new Uint8Array(a);
  const y = new Uint8Array(b);
  let diff = 0;
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ y[i];
  return diff === 0;
}
