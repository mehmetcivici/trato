"use server";

import { redirect } from "next/navigation";
import { data, type LandedCost } from "@/data";
import { isLang } from "@/i18n/config";
import { safeLocalPath } from "@/lib/safe-path";
import { attempt, type Result } from "./result";

/** Hesaplayıcı → estimate_landed_cost */
export async function estimateAction(productId: string, qty: number, destPort: string): Promise<Result<LandedCost>> {
  return attempt(() => data().estimateLandedCost(productId, qty, destPort));
}

/**
 * Ürün sayfası "Contactar" ve "Solicitar muestra": start_conversation → sohbet, ürün iliştirilmiş (JS olmadan da çalışır).
 * Oturum yoksa girişe, dönüşte ürün sayfasına.
 */
export async function contactSupplierAction(formData: FormData) {
  const lang = isLang(formData.get("lang")) ? (formData.get("lang") as string) : "es";
  const supplier = String(formData.get("supplier"));
  const product = String(formData.get("product") ?? "");
  const back = safeLocalPath(formData.get("back"), `/${lang}`);
  const ctx = await data().getContext();
  if (!ctx.profile) redirect(`/${lang}/ingresar?next=${encodeURIComponent(back)}`);
  const res = await attempt(() => data().startConversation(supplier));
  if (!res.ok) redirect(`${back}${back.includes("?") ? "&" : "?"}error=${res.error}`);
  // "Solicitar muestra": aynı akış; sohbet, ürün iliştirilmiş ve numune isteği taslağı yazılı açılır (gönderen kullanıcıdır).
  const sample = formData.get("intent") === "sample" && product ? "&muestra=1" : "";
  redirect(`/${lang}/mensajes/${res.value}${product ? `?producto=${encodeURIComponent(product)}${sample}` : ""}`);
}
