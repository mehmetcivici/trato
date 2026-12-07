"use client";

import { useEffect } from "react";

/** Yeni oluşturulan talebin çevirisini bir kez ister (yanıt beklenmez; anahtar yoksa 503 sessizce geçilir). */
export function TranslateTrigger({ rfqId }: { rfqId: string }) {
  useEffect(() => {
    void fetch("/api/translate", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ rfq_id: rfqId }),
      keepalive: true,
    }).catch(() => undefined);
  }, [rfqId]);
  return null;
}
