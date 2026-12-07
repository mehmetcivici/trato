"use client";

import { browserClient } from "@/lib/supabase/browser";

/** `docs` kovasının kabul ettiği türler ve sınır (supabase …09_storage_realtime). */
export const DOC_TYPES = ["application/pdf", "image/jpeg", "image/png", "image/webp"] as const;
export const DOC_MAX = 25 * 1024 * 1024;
export const DOC_ACCEPT = ".pdf,.jpg,.jpeg,.png,.webp,application/pdf,image/jpeg,image/png,image/webp";

export function checkDoc(file: File): "fileType" | "fileSize" | null {
  if (!(DOC_TYPES as readonly string[]).includes(file.type)) return "fileType";
  if (file.size > DOC_MAX) return "fileSize";
  return null;
}

/**
 * Belgeyi özel `docs` kovasına `<order_id>/<zaman>-<ad>` yoluna yükler (oturumdaki kullanıcı;
 * docs_insert politikası yalnız siparişin iki tarafına izin verir). Yolu döndürür; RPC'ye verilir.
 */
export async function uploadOrderDoc(orderId: string, file: File): Promise<string> {
  const safe =
    file.name
      .normalize("NFKD")
      .replace(/[̀-ͯ]/g, "")
      .replace(/[^a-zA-Z0-9._-]+/g, "-")
      .replace(/-+/g, "-")
      .slice(-80) || "documento";
  const path = `${orderId}/${Date.now().toString(36)}-${safe}`;
  const { error } = await browserClient().storage.from("docs").upload(path, file, { contentType: file.type, upsert: false });
  if (error) throw new Error("upload_failed");
  return path;
}
