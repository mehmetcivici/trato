import "server-only";
import { cookies, headers } from "next/headers";
import { data, getContext } from "@/data";
import { DATA_SAVER_COOKIE, DEFAULT_DEST_PORT, PORT_COOKIE } from "./prefs";
import { listPortsCached } from "./public-data";

/**
 * İstek anında okunan tercihler. Hepsi Request API'si kullandığı için
 * çağıran bileşen bir <Suspense> sınırının içinde olmalıdır (Cache Components).
 */

/** Seçili varış limanı (çerez), geçersizse VELAG. */
export async function getDestPort(): Promise<string> {
  // Sabit veri kipinde (TRATO_DATA=fixtures) veri katmanı; aksi halde istekler arası önbellekli liste.
  const ports = process.env.TRATO_DATA === "fixtures" ? data().listPorts() : listPortsCached();
  const [jar, list] = await Promise.all([cookies(), ports]);
  const v = jar.get(PORT_COOKIE)?.value;
  return v && list.some((p) => p.code === v && p.role === "destination") ? v : DEFAULT_DEST_PORT;
}

/**
 * Küçük görsel tercihi: tarayıcının `Save-Data: on` başlığı ya da hesap ayarı (çerez).
 * Çerez yoksa oturumdaki `profiles.data_saver` kullanılır.
 */
export async function getSaveData(): Promise<boolean> {
  const [h, jar] = await Promise.all([headers(), cookies()]);
  if (h.get("save-data")?.toLowerCase() === "on") return true;
  const c = jar.get(DATA_SAVER_COOKIE)?.value;
  if (c) return c === "1";
  const ctx = await getContext().catch(() => null);
  return Boolean(ctx?.profile?.data_saver);
}
