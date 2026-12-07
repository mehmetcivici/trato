import type { Lang } from "./config";
import type { Dict } from "./dict/es";
import { plural } from "./l10n";
import { fmt } from "./format";

type Units = Dict["units"];
export type UnitCode = keyof Units;

/** "pza" */
export function unitShort(units: Units, unit: UnitCode): string {
  return units[unit]?.short ?? unit;
}

/** "1.000 piezas" */
export function qtyWithUnit(lang: Lang, units: Units, unit: UnitCode, qty: number): string {
  const f = fmt(lang);
  const n = Number.isInteger(qty) ? f.int(qty) : f.dec2(qty);
  const u = units[unit] ?? { one: unit, other: unit };
  return plural(lang, qty, { one: `{n} ${u.one}`, other: `{n} ${u.other}` }, { n });
}

/** "1.000 pza" (dar alanlar) */
export function qtyShort(lang: Lang, units: Units, unit: UnitCode, qty: number): string {
  const f = fmt(lang);
  const n = Number.isInteger(qty) ? f.int(qty) : f.dec2(qty);
  const u = units[unit];
  // kısaltma değilse (juego, caja, set) çoğul biçim: "1.000 juegos"
  if (u && u.short === u.one) return plural(lang, qty, { one: `{n} ${u.one}`, other: `{n} ${u.other}` }, { n });
  return `${n} ${unitShort(units, unit)}`;
}

/** "Responde en ~2 h" — null ise null. */
export function responseTime(t: Dict["supplier"], minutes: number | null): string | null {
  if (minutes == null || !Number.isFinite(minutes)) return null;
  const rounded = Math.max(5, Math.round(minutes / 5) * 5);
  if (rounded < 60) return t.respondsMin.replace("{n}", String(rounded));
  return t.respondsH.replace("{n}", String(Math.round(minutes / 60)));
}

/** Intl.RelativeTimeFormat ile "hace 2 horas" / "2 saat önce". */
export function relativeTime(lang: Lang, iso: string, now: Date): string {
  const rtf = new Intl.RelativeTimeFormat(lang, { numeric: "auto" });
  const diff = (new Date(iso).getTime() - now.getTime()) / 1000;
  if (!Number.isFinite(diff)) return ""; // geçersiz tarih sayfayı düşürmesin
  const abs = Math.abs(diff);
  if (abs < 60) return rtf.format(0, "minute");
  if (abs < 3600) return rtf.format(Math.round(diff / 60), "minute");
  if (abs < 86_400) return rtf.format(Math.round(diff / 3600), "hour");
  if (abs < 86_400 * 30) return rtf.format(Math.round(diff / 86_400), "day");
  return rtf.format(Math.round(diff / (86_400 * 30)), "month");
}
