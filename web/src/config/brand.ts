/**
 * Marka adı yalnız burada yazılır (docs/BRIEF.md). Ad değişirse bu dosya ve
 * public/brand/logo.svg güncellenir; başka hiçbir yerde ad geçmez.
 */
export const brand = {
  name: "Trato",
  /** Logo yazısı küçük harftir. */
  wordmark: "trato",
  logoPath: "/brand/logo.svg",
  /** PWA ve tarayıcı teması (sea). */
  themeColor: "#0F5C4D",
  backgroundColor: "#F2F4F1",
} as const;
