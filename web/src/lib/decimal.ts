import type { Lang } from "@/i18n/config";

/**
 * Tek ortak sayı okuma (talep, teklif, ürün, ödeme formları). Flutter ile aynı kural:
 *   yerel ayarın ondalık işareti kabul edilir (es/tr ",", en ".");
 *   diğer işaret yalnız geçerli binlik gruplaması ise kabul edilir (ilk grup 1–3 hane ve 0 ile başlamaz,
 *   sonrakiler tam 3 hane: "1.000", "12.345.678"); aksi halde hata.
 * Boş/yalnız boşluk → null; okunamaz ya da belirsiz → NaN (çağıran alan hatası gösterir, sessizce düzeltmez).
 * Boşluk, NBSP ve baştaki "$" atılır. Bilimsel gösterim, "+", ".5", "5," kabul edilmez.
 */
export function parseDecimal(raw: string | null | undefined, lang: Lang): number | null {
  const s = String(raw ?? "").replace(/[\s  ]/g, "").replace(/^\$/, "");
  if (!s) return null;
  const dec = lang === "en" ? "." : ",";
  const grp = lang === "en" ? "," : ".";
  const m = /^(-?)([\d.,]+)$/.exec(s);
  if (!m) return Number.NaN;
  const [, sign, body] = m;
  const parts = body.split(dec);
  if (parts.length > 2) return Number.NaN;
  const [int, frac] = parts;
  if (frac !== undefined && !/^\d+$/.test(frac)) return Number.NaN;
  let digits: string;
  if (int.includes(grp)) {
    const g = grp === "." ? "\\." : ",";
    if (!new RegExp(`^[1-9]\\d{0,2}(${g}\\d{3})+$`).test(int)) return Number.NaN;
    digits = int.split(grp).join("");
  } else {
    if (!/^\d+$/.test(int)) return Number.NaN;
    digits = int;
  }
  return Number(`${sign}${digits}${frac !== undefined ? `.${frac}` : ""}`);
}

/** Sayı bekleyen yerler için: boş da NaN. */
export function parseDecimalOrNaN(raw: string | null | undefined, lang: Lang): number {
  return parseDecimal(raw, lang) ?? Number.NaN;
}
