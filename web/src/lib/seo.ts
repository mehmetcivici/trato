import type { Metadata } from "next";
import { brand } from "@/config/brand";
import { defaultLang, langs, type Lang } from "@/i18n/config";

/**
 * SEO yardımcıları: site kök adresi, kanonik + hreflang, Open Graph/Twitter.
 * Halka açık sayfalar `pageMeta()` ile üretir; başlık sınırı 60, açıklama 155 karakter.
 */

/** Site kök adresi (sonda eğik çizgi yok). Yerelde http://localhost:3100. */
export const SITE_URL = (process.env.NEXT_PUBLIC_SITE_URL || "http://localhost:3100").replace(/\/+$/, "");

export const TITLE_MAX = 60;
export const DESCRIPTION_MAX = 155;

const OG_LOCALE: Record<Lang, string> = { es: "es_VE", tr: "tr_TR", en: "en_US" };

/** Mutlak adres: "/es/ayuda" → "https://…/es/ayuda". Zaten mutlaksa aynen döner. */
export function absUrl(path: string): string {
  if (/^https?:\/\//.test(path)) return path;
  return `${SITE_URL}${path.startsWith("/") ? path : `/${path}`}`;
}

/** Sayfanın dil önekli adresi. `path` dil öneksizdir ("" = ana sayfa, "/ayuda/pagos"). */
export function localUrl(lang: Lang, path: string): string {
  return absUrl(`/${lang}${path === "/" ? "" : path}`);
}

/** hreflang: es, tr, en + x-default (= es). */
export function languageAlternates(path: string): Record<string, string> {
  const out: Record<string, string> = {};
  for (const l of langs) out[l] = localUrl(l, path);
  out["x-default"] = localUrl(defaultLang, path);
  return out;
}

/** Sözcük sınırında keser, "…" ekler. */
export function fit(text: string, max: number): string {
  const s = text.replace(/\s+/g, " ").trim();
  if (s.length <= max) return s;
  let cut = s.slice(0, max - 1);
  // UTF-16 vekil çiftinin yarısı kalmasın (emoji)
  const last = cut.charCodeAt(cut.length - 1);
  if (last >= 0xd800 && last <= 0xdbff) cut = cut.slice(0, -1);
  const sp = cut.lastIndexOf(" ");
  return `${(sp > max * 0.6 ? cut.slice(0, sp) : cut).replace(/[\s,.;:–-]+$/, "")}…`;
}

/** `<title>` = sayfa başlığı + " · marka" (layout şablonu). Sayfa başlığı en çok bu kadar uzun olabilir. */
export const TITLE_BUDGET = TITLE_MAX - (3 + brand.name.length);

export type PageMetaInput = {
  lang: Lang;
  /** Dil öneksiz yol: "" (ana sayfa), "/solicitudes", "/producto/slug" … */
  path: string;
  title: string;
  description: string;
  /** Mutlak ya da kökten görsel adresi (ürün görseli). */
  image?: string | null;
  type?: "website" | "article";
  /** `title` zaten "marka · …" biçiminde tam başlık: layout şablonu uygulanmaz. */
  absolute?: boolean;
};

export function pageMeta({ lang, path, title, description, image, type = "website", absolute = false }: PageMetaInput): Metadata {
  const t = fit(title, absolute ? TITLE_MAX : TITLE_BUDGET);
  const full = absolute ? t : `${t} · ${brand.name}`;
  const d = fit(description, DESCRIPTION_MAX);
  const url = localUrl(lang, path);
  const images = image ? [{ url: absUrl(image) }] : undefined;
  return {
    title: absolute ? { absolute: t } : t,
    description: d,
    alternates: { canonical: url, languages: languageAlternates(path) },
    openGraph: {
      type,
      siteName: brand.name,
      title: full,
      description: d,
      url,
      locale: OG_LOCALE[lang],
      alternateLocale: langs.filter((l) => l !== lang).map((l) => OG_LOCALE[l]),
      images,
    },
    twitter: { card: image ? "summary_large_image" : "summary", title: full, description: d, images: image ? [absUrl(image)] : undefined },
  };
}
