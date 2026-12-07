"use client";

import { useState, useTransition } from "react";
import { useRouter } from "next/navigation";
import { Check, FileText } from "lucide-react";
import { startRfqConversationAction } from "@/actions/quotes";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { errorText } from "@/i18n/errors";
import { Button } from "@/components/ui/button";
import { safeAction } from "@/lib/safe-action";

/**
 * Tedarikçi panosunda talep satırı eylemi: start_conversation_from_rfq (+ talep mesajı) →
 * teklif formu. Zaten teklif verdiyse "Cotizada" + konuşmayı açar.
 */
export function RfqQuoteButton({
  rfqId,
  quoted,
  lang,
  t,
  size = "sm",
}: {
  rfqId: string;
  quoted: boolean;
  lang: Lang;
  t: Pick<Dict, "rfqReply" | "errors">;
  size?: "sm" | "md";
}) {
  const router = useRouter();
  const [pending, start] = useTransition();
  const [error, setError] = useState<string | null>(null);
  const go = (toForm: boolean) =>
    start(async () => {
      const res = await safeAction(() => startRfqConversationAction(rfqId, lang));
      if (!res.ok) return setError(res.error);
      router.push(toForm ? `/${lang}/mensajes/${res.value}/cotizar?solicitud=${rfqId}` : `/${lang}/mensajes/${res.value}`);
    });
  return (
    <span className="inline-flex flex-col items-stretch gap-1 md:items-end">
      {quoted ? (
        <span className="inline-flex items-center justify-between gap-2 md:justify-end">
          <span className="t-data inline-flex items-center gap-1 text-xs font-semibold text-ok-ink">
            <Check aria-hidden className="size-3.5" />
            {t.rfqReply.quoted}
          </span>
          <Button variant="quiet" size={size} busy={pending} disabled={pending} onClick={() => go(false)}>
            {pending ? t.rfqReply.opening : t.rfqReply.openChat}
          </Button>
        </span>
      ) : (
        <Button size={size} busy={pending} disabled={pending} onClick={() => go(true)} data-rfq-quote={rfqId}>
          <FileText aria-hidden className="size-4" />
          {pending ? t.rfqReply.opening : t.rfqReply.quote}
        </Button>
      )}
      {error && (
        <span role="alert" className="text-xs text-signal-ink">
          {errorText(t.errors, error)}
        </span>
      )}
    </span>
  );
}
