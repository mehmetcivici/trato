/**
 * Formdan/sorgudan gelen dönüş adresi için açık yönlendirme koruması.
 * Yalnız aynı siteye ait yola izin verir: `/` ile başlar, `//` ya da `/\` ile başlamaz,
 * ters eğik çizgi ve denetim karakteri içermez. Aksi halde `fallback`.
 */
export function safeLocalPath(v: unknown, fallback: string): string {
  if (typeof v !== "string" || v.length === 0 || v.length > 2000) return fallback;
  if (!v.startsWith("/") || v.startsWith("//") || v.startsWith("/\\")) return fallback;
  if (/[\\\u0000-\u001f\u007f]/.test(v)) return fallback;
  return v;
}
