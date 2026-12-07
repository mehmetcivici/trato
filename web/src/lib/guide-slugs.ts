/** Rehber konuları (istemciden de içe aktarılabilir; dosya okumaz). Sıra = dizin sırası. */
export const GUIDE_SLUGS = [
  "como-funciona",
  "costo-puesto",
  "incoterms",
  "pagos",
  "verificacion",
  "preguntas",
] as const;
export type GuideSlug = (typeof GUIDE_SLUGS)[number];

export const isGuideSlug = (v: string): v is GuideSlug => (GUIDE_SLUGS as readonly string[]).includes(v);
