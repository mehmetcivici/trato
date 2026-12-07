/** Tarayıcı tercihleri için çerez adları (istemci ve sunucu ortak). */
export const PORT_COOKIE = "trato_port";
export const DATA_SAVER_COOKIE = "trato_ds";
export const DEFAULT_DEST_PORT = "VELAG";
/** Bir yıl. */
export const PREF_MAX_AGE = 60 * 60 * 24 * 365;

export function setPrefCookie(name: string, value: string) {
  document.cookie = `${name}=${encodeURIComponent(value)}; Path=/; Max-Age=${PREF_MAX_AGE}; SameSite=Lax`;
}
