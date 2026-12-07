import { fallbackOrder, type Lang } from "./config";

export type L10n = Partial<Record<Lang, string>>;

/**
 * Yerelleştirilmiş jsonb alanını ({"es","tr","en"}) okur.
 * Sıra: istenen dil → es → en → tr. Hiçbiri yoksa boş dize.
 */
export function l10n(obj: L10n | null | undefined, lang: Lang): string {
  if (!obj) return "";
  for (const l of fallbackOrder[lang]) {
    const v = obj[l];
    if (typeof v === "string" && v.trim() !== "") return v;
  }
  return "";
}

/** "{n} días" gibi şablonlardaki {anahtar} yer tutucularını doldurur. */
export function fill(template: string, values: Record<string, string | number>): string {
  return template.replace(/\{(\w+)\}/g, (m, key: string) =>
    Object.hasOwn(values, key) ? String(values[key]) : m,
  );
}

export type Plural = { one: string; other: string };

/** Intl.PluralRules ile tekil/çoğul seçer ve {n} doldurur. */
export function plural(lang: Lang, n: number, forms: Plural, extra: Record<string, string | number> = {}): string {
  const rule = new Intl.PluralRules(lang).select(n);
  const tpl = rule === "one" ? forms.one : forms.other;
  return fill(tpl, { ...extra, n: extra.n ?? n });
}
