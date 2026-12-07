"use server";

import { data } from "@/data";
import { attempt, type Result } from "./result";

const STATUSES = ["none", "pending", "verified", "rejected"] as const;
type Status = (typeof STATUSES)[number];

/** admin_set_verification (not isteğe bağlı). Rol denetimi veritabanında (`not_admin`). */
export async function setVerificationAction(companyId: string, status: string, note: string): Promise<Result<Status>> {
  if (!(STATUSES as readonly string[]).includes(status)) return { ok: false, error: "invalid_input" };
  const s = status as Status;
  const n = note.trim().slice(0, 500);
  return attempt(async () => {
    await data().adminSetVerification(companyId, s, n || null);
    return s;
  });
}
