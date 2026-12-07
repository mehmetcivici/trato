import { DataError } from "@/data/types";

/** Sunucu eylemi sonucu. `error` makine kodudur; arayüz `errorText(t.errors, error)` ile gösterir. */
export type Result<T> = { ok: true; value: T } | { ok: false; error: string; details?: string | null };

export async function attempt<T>(fn: () => Promise<T>): Promise<Result<T>> {
  try {
    return { ok: true, value: await fn() };
  } catch (e) {
    if (e instanceof DataError) return { ok: false, error: e.code, details: e.details ?? null };
    // redirect()/notFound() gibi Next kontrol akışı hataları yukarı iletilmeli
    if (e && typeof e === "object" && "digest" in e) throw e;
    console.error("[action]", e);
    return { ok: false, error: "unavailable" };
  }
}
