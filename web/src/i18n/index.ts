import { lang as rootLang } from "next/root-params";
import { defaultLang, isLang, type Lang } from "./config";
import es, { type Dict } from "./dict/es";
import tr from "./dict/tr";
import en from "./dict/en";

const dicts: Record<Lang, Dict> = { es, tr, en };

export function getDict(lang: Lang): Dict {
  return dicts[lang];
}

/** Sunucu bileşenlerinde geçerli dil (kök parametre). /design gibi dil dışı yollarda es. */
export async function getLang(): Promise<Lang> {
  const v = await rootLang();
  return isLang(v) ? v : defaultLang;
}

export type { Dict, Lang };
