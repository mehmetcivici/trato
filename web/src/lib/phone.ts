/** "+58 (412) 555-0123" / "0058…" → "+584125550123"; geçersizse null (E.164: + ve 8–15 hane, ülke kodu 0 ile başlamaz). */
export function normalizePhone(raw: string): string | null {
  let s = raw.replace(/[\s\-.()]/g, "");
  if (s.startsWith("00")) s = `+${s.slice(2)}`;
  return /^\+[1-9]\d{7,14}$/.test(s) ? s : null;
}
