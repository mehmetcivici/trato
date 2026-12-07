/**
 * İstemciden sunucu eylemi çağrısı: bağlantı koparsa eylem promise'i reddedilir ve `startTransition` içindeki
 * red en yakın hata sınırına gider (bütün sayfa hata ekranına düşer). Bu sarmalayıcı reddi satır içi
 * `{ ok:false, error:"unavailable", network:true }` sonucuna çevirir. Next kontrol akışı (redirect/notFound,
 * `digest`li hatalar) yukarı iletilir.
 */
export type NetworkFailure = { ok: false; error: "unavailable"; network: true };

export async function safeAction<T>(fn: () => Promise<T>): Promise<T | NetworkFailure> {
  try {
    return await fn();
  } catch (e) {
    if (e && typeof e === "object" && "digest" in e) throw e;
    return { ok: false, error: "unavailable", network: true };
  }
}
