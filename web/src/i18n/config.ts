export const langs = ["es", "tr", "en"] as const;
export type Lang = (typeof langs)[number];
export const defaultLang: Lang = "es";

export function isLang(value: unknown): value is Lang {
  return typeof value === "string" && (langs as readonly string[]).includes(value);
}

/** Intl yerel ayarı ve saat dilimi. Alıcı VE (Caracas), tedarikçi TR (İstanbul). */
export const locales: Record<Lang, { intl: string; timeZone: string }> = {
  es: { intl: "es-VE", timeZone: "America/Caracas" },
  tr: { intl: "tr-TR", timeZone: "Europe/Istanbul" },
  en: { intl: "en-US", timeZone: "America/Caracas" },
};

/** Çok dilli jsonb alanlarında gösterim sırası: kullanıcı dili → es → en → tr (BRIEF §2.1). */
export const fallbackOrder: Record<Lang, Lang[]> = {
  es: ["es", "en", "tr"],
  tr: ["tr", "es", "en"],
  en: ["en", "es", "tr"],
};

export const LANG_COOKIE = "trato_lang";

/** Geçersiz değerde varsayılan dil (proxy zaten yönlendirir; bu yalnız güvenlik ağı). */
export function asLang(value: unknown): Lang {
  return isLang(value) ? value : defaultLang;
}
