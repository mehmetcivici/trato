"use client";

import { useState, useTransition } from "react";
import { withdrawQuoteAction } from "@/actions/quotes";
import type { Dict } from "@/i18n/dict/es";
import { errorText } from "@/i18n/errors";
import { Button } from "@/components/ui/button";
import { safeAction } from "@/lib/safe-action";

/** Teklif kartında tedarikçiye "Retirar" (withdraw_quote; yalnız `sent`). */
export function WithdrawQuote({ quoteId, t, onDone }: { quoteId: string; t: Pick<Dict, "quote" | "errors">; onDone: () => void }) {
  const [pending, start] = useTransition();
  const [error, setError] = useState<string | null>(null);
  return (
    <div className="flex flex-col items-end gap-1">
      <Button
        variant="danger"
        size="sm"
        busy={pending}
        disabled={pending}
        onClick={() =>
          start(async () => {
            const res = await safeAction(() => withdrawQuoteAction(quoteId));
            if (res.ok) {
              setError(null);
              onDone();
            } else setError(res.error);
          })
        }
      >
        {pending ? t.quote.working : t.quote.withdraw}
      </Button>
      {error && (
        <p role="alert" className="text-xs text-signal-ink">
          {errorText(t.errors, error)}
        </p>
      )}
    </div>
  );
}
