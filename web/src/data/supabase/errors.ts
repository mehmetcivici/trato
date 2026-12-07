import { DataError } from "../types";

/** Bilinen RPC/Postgres makine kodu biçimi: küçük harf + alt çizgi (`rate_limited`). */
const CODE = /^[a-z][a-z0-9_]{2,60}$/;

type ErrLike = { message?: string; details?: string | null; code?: string; status?: number; name?: string } | null | undefined;

/**
 * Supabase hatasını DataError'a çevirir — tek yer. RPC'ler makine kodunu `error.message`'ta döndürür
 * (docs/status/backend.md). Auth hataları `error.code` taşır (invalid_credentials, user_already_exists …).
 * Bilinmeyen biçim → `unavailable` (kullanıcıya genel mesaj).
 */
export function toDataError(err: ErrLike): DataError {
  if (!err) return new DataError("unavailable");
  if (err instanceof DataError) return err;
  const name = err.name ?? "";
  if (name.startsWith("Auth") && err.code && CODE.test(err.code)) return new DataError(err.code);
  const msg = (err.message ?? "").trim();
  if (CODE.test(msg)) return new DataError(msg, err.details ?? null);
  // Postgres kendi kodu (22P02 geçersiz uuid vb.) → girdi hatası
  if (err.code && /^22/.test(err.code)) return new DataError("invalid_input", msg);
  if (err.code === "PGRST116") return new DataError("not_found");
  return new DataError("unavailable", msg || null);
}

/** `{data, error}` sonucunu açar; hata varsa DataError fırlatır. */
export function unwrap<T>(res: { data: T | null; error: ErrLike }): T {
  if (res.error) throw toDataError(res.error);
  return res.data as T;
}

/**
 * Aynı RPC kodu ayrıntıya göre farklı durum anlatıyorsa arayüz için özel koda çevirir (20261206000004):
 * - report_payment `invalid_input` + `amount_usd` → `amount_exceeds_balance` (kalan bakiyenin %10 fazlası aşıldı)
 * - send_quote `invalid_input` + `freight_usd` → `freight_not_allowed` (FOB/EXW'de navlun)
 * Diğer her şey olduğu gibi döner.
 */
type RefineOp = "report_payment" | "send_quote";
export function refineError(op: RefineOp, e: DataError): DataError;
export function refineError(op: RefineOp, e: unknown): unknown;
export function refineError(op: RefineOp, e: unknown): unknown {
  if (!(e instanceof DataError)) return e;
  const d = e.details ?? null;
  if (op === "report_payment" && e.code === "invalid_input" && d === "amount_usd") return new DataError("amount_exceeds_balance", d);
  if (op === "send_quote" && e.code === "invalid_input" && d === "freight_usd") return new DataError("freight_not_allowed", d);
  return e;
}
