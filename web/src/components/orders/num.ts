import type { Lang } from "@/i18n/config";
import { parseDecimalOrNaN } from "@/lib/decimal";

/**
 * Girdi kutusundaki sayıyı dile göre okur (ortak kural `@/lib/decimal`). es/tr: "1.000,5" · en: "1,000.5".
 * Belirsiz yazım ("0.580" es'de) NaN → alan hatası; boş → NaN.
 */
export function parseNum(raw: string, lang: Lang): number {
  return parseDecimalOrNaN(raw, lang);
}

/** Sayıyı girdi kutusu için yazar (gruplama yok, dilin ondalık ayıracı, en çok `max` hane). */
export function toInput(n: number, lang: Lang, max = 4): string {
  if (!Number.isFinite(n)) return "";
  const s = String(Math.round(n * 10 ** max) / 10 ** max);
  return lang === "en" ? s : s.replace(".", ",");
}

export const round2 = (n: number) => Math.round(n * 100) / 100;
export const round3 = (n: number) => Math.round(n * 1000) / 1000;
