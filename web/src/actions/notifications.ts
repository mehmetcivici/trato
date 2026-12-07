"use server";

import { data } from "@/data";
import { attempt, type Result } from "./result";

/** Tek bildirimi okundu yapar (tıklanınca). */
export async function markNotificationReadAction(id: string): Promise<Result<void>> {
  return attempt(() => data().markNotificationRead(id));
}

/** Tüm okunmamışları okundu yapar. */
export async function markAllNotificationsReadAction(): Promise<Result<void>> {
  return attempt(() => data().markAllNotificationsRead());
}
