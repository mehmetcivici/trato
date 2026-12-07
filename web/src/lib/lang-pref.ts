/**
 * proxy.ts'in saf parçaları (birim testli): Accept-Language'dan dil seçimi ve güvenli dönüş adresi.
 * Bu dosya Next/Supabase içe aktarmaz (proxy ve testler doğrudan kullanır).
 */
export const PROXY_LANGS = ["es", "tr", "en"] as const;

/** Geçerli dil çerezi; yoksa Accept-Language'da q > 0 olan en yüksek öncelikli desteklenen dil; yoksa es. */
export function preferredLang(cookie: string | undefined | null, header: string | null | undefined): string {
  const langs = PROXY_LANGS as readonly string[];
  if (cookie && langs.includes(cookie)) return cookie;
  const ranked = (header ?? "")
    .split(",")
    .map((part, i) => {
      const [tag = "", ...params] = part.split(";").map((x) => x.trim());
      const qp = params.find((p) => /^q\s*=/i.test(p));
      const qv = qp ? Number(qp.replace(/^q\s*=\s*/i, "")) : 1;
      // geçersiz q (abc, boş) → parametre yok sayılır ama sıralamayı bozmasın diye en düşük önceliğe
      const q = Number.isFinite(qv) ? Math.min(1, Math.max(0, qv)) : 0.001;
      return { lang: tag.slice(0, 2).toLowerCase(), q, i };
    })
    .filter((r) => r.q > 0 && langs.includes(r.lang))
    .sort((a, b) => b.q - a.q || a.i - b.i);
  return ranked[0]?.lang ?? "es";
}

/** Yalnız kendi sitemizde, aynı dil altındaki yollara dönüş (açık yönlendirme yok). */
export function safeNext(v: string | null | undefined, lang: string): string {
  const s = typeof v === "string" ? v : "";
  if (s.includes("\\")) return `/${lang}`;
  return s === `/${lang}` || s.startsWith(`/${lang}/`) || s.startsWith(`/${lang}?`) ? (s.startsWith("//") ? `/${lang}` : s) : `/${lang}`;
}
