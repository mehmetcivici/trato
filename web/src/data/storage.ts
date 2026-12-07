/**
 * Depolama yolu → genel URL. Supabase'de halka açık kovalar:
 *   `${NEXT_PUBLIC_SUPABASE_URL}/storage/v1/object/public/<kova>/<yol>`
 * Sabit veride yollar `fixtures/…` ile başlar ve public/ altından sunulur.
 * Küçük sürüm kuralı (BRIEF §2.2): `ad.jpg` → `ad-thumb.jpg`.
 */
export type Bucket = "catalog" | "company";

export function thumbPath(path: string): string {
  return path.replace(/(\.[a-z0-9]+)$/i, "-thumb$1");
}

export function publicUrl(bucket: Bucket, path: string, opts: { thumb?: boolean } = {}): string {
  const p = opts.thumb ? thumbPath(path) : path;
  if (p.startsWith("fixtures/")) return `/${p}`;
  const base = process.env.NEXT_PUBLIC_SUPABASE_URL ?? "";
  return `${base}/storage/v1/object/public/${bucket}/${p.split("/").map(encodeURIComponent).join("/")}`;
}
