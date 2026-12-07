import type { Dict } from "./dict/es";

/**
 * Makine kodunu (RPC `error.message`, Auth `error.code`, `unavailable`, `network` …) kullanıcı
 * metnine çevirir — tek yer. Bilinmeyen kod → genel mesaj. Sözlük: dict/<lang>/errors.ts.
 */
export function errorText(t: Dict["errors"], code: string | null | undefined): string {
  if (!code) return t.generic;
  return (t as Record<string, string>)[code] ?? t.generic;
}
