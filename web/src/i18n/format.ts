import { locales, type Lang } from "./config";

/**
 * Dile göre sayı/para/tarih biçimleyicileri (Intl).
 * es: 1.234,56 · 5 dic 2026   tr: 1.234,56 · 5 Ara 2026   en: 1,234.56 · Dec 5, 2026
 * Saat dilimi sabittir (config.locales) — sunucu/istemci çıktısı aynı kalır.
 */
export type Formatter = ReturnType<typeof formatter>;

const cache = new Map<Lang, Formatter>();

export function fmt(lang: Lang): Formatter {
  let f = cache.get(lang);
  if (!f) {
    f = formatter(lang);
    cache.set(lang, f);
  }
  return f;
}

function formatter(lang: Lang) {
  const { intl, timeZone } = locales[lang];
  const nf = (min: number, max: number) =>
    new Intl.NumberFormat(intl, {
      minimumFractionDigits: min,
      maximumFractionDigits: max,
      useGrouping: "always",
      // "-0" ve sıfıra yuvarlanan negatifler ("-0,00") işaretsiz yazılır
      signDisplay: "negative",
    });
  const n0 = nf(0, 0);
  const n1 = nf(0, 1);
  const n2 = nf(2, 2);
  const n3 = nf(2, 3);
  const pct = nf(0, 2);
  const dateLong = new Intl.DateTimeFormat(intl, { day: "numeric", month: "short", year: "numeric", timeZone });
  const dateShort = new Intl.DateTimeFormat(intl, { day: "numeric", month: "short", timeZone });
  const time = new Intl.DateTimeFormat(intl, { hour: "numeric", minute: "2-digit", timeZone });
  const weekday = new Intl.DateTimeFormat(intl, { weekday: "short", timeZone });

  /** es-VE "dic." → "dic" (BRIEF: 5 dic 2026). */
  const stripDot = (s: string) => (lang === "es" ? s.replace(/\./g, "") : s);
  /** Para öneki işaretten sonra gelir: -$5,00 (değil $-5,00). */
  const money = (prefix: string, f: Intl.NumberFormat, n: number) => {
    const s = f.format(n);
    return s.startsWith("-") ? `-${prefix}${s.slice(1)}` : `${prefix}${s}`;
  };
  const toDate = (d: Date | string) => (typeof d === "string" ? new Date(d.length === 10 ? `${d}T12:00:00Z` : d) : d);

  return {
    lang,
    /** Tamsayı ya da serbest ondalık: 1.234 */
    int: (n: number) => n0.format(n),
    /** En fazla 1 ondalık: 41,5 */
    dec1: (n: number) => n1.format(n),
    /** 2 ondalık: 1.234,56 */
    dec2: (n: number) => n2.format(n),
    /** USD: $4,82 — 1 doların altındaysa 3 ondalığa kadar. */
    usd: (n: number) => money("$", Math.abs(n) < 1 && n !== 0 ? n3 : n2, n),
    /** USD yuvarlak: $4.850 */
    usd0: (n: number) => money("$", n0, n),
    /** Bolívar: Bs. 1.971,47 */
    ves: (n: number) => money("Bs. ", n2, n),
    /** Yüzde değeri yüzde cinsinden verilir: 16 → 16 % (es), %16 (tr), 16% (en) */
    pct: (p: number) =>
      lang === "tr" ? `%${pct.format(p)}` : lang === "es" ? `${pct.format(p)} %` : `${pct.format(p)}%`,
    cbm: (n: number) => `${n1.format(n)} m³`,
    cbm2: (n: number) => `${nf(0, 2).format(n)} m³`,
    cbm3: (n: number) => `${nf(0, 3).format(n)} m³`,
    date: (d: Date | string) => stripDot(dateLong.format(toDate(d))),
    dateShort: (d: Date | string) => stripDot(dateShort.format(toDate(d))),
    time: (d: Date | string) => time.format(toDate(d)),
    weekday: (d: Date | string) => stripDot(weekday.format(toDate(d))),
  };
}

/**
 * İşin saat dilimi: teklif geçerliliği, talep son tarihi gibi son tarihler bu takvime göre sayılır
 * (arka uç `America/Caracas`). Sohbet gün başlıkları ise görüntüleyenin dilindeki saat dilimiyle (locales).
 */
export const BUSINESS_TIME_ZONE = "America/Caracas";

const dayFmt = new Map<string, Intl.DateTimeFormat>();
/** Anın verilen saat dilimindeki takvim günü "YYYY-MM-DD". Saf tarih ("2026-12-10") olduğu gibi döner. */
export function dayKey(x: Date | string, timeZone: string = BUSINESS_TIME_ZONE): string {
  if (typeof x === "string" && x.length === 10) return x;
  let f = dayFmt.get(timeZone);
  if (!f) {
    f = new Intl.DateTimeFormat("en-CA", { timeZone, year: "numeric", month: "2-digit", day: "2-digit" });
    dayFmt.set(timeZone, f);
  }
  return f.format(typeof x === "string" ? new Date(x) : x);
}

/** İki an/tarih arasındaki takvim günü farkı (b − a), `timeZone` takvimine göre (varsayılan iş saat dilimi). */
export function daysBetween(a: Date | string, b: Date | string, timeZone: string = BUSINESS_TIME_ZONE): number {
  const d = (x: Date | string) => Date.parse(`${dayKey(x, timeZone)}T00:00:00Z`);
  return Math.round((d(b) - d(a)) / 86_400_000);
}
