"use client";

import { useParams } from "next/navigation";
import { asLang } from "@/i18n/config";
import { states } from "@/i18n/dict/states";
import { Button } from "@/components/ui/button";
import { ErrorState } from "@/components/ui/states";

/**
 * Bölüm hata sınırı: sabit veri/RPC hatasında kabuk ayakta kalır, "Reintentar" ile yeniden dener.
 * `retry()` sunucu içeriğini yeniden çeker (Next 16: `reset()` yalnız istemci durumunu sıfırlar, geçici hatadan kurtarmaz).
 */
export default function SectionError({ retry }: { error: unknown; retry: () => void }) {
  const t = states[asLang(useParams()?.lang)];
  return (
    <div className="mx-auto max-w-[1440px] px-4 pt-6 lg:px-6">
      <ErrorState
        className="max-w-2xl"
        titleAs="h1"
        title={t.errorTitle}
        text={t.errorText}
        action={
          <Button variant="secondary" size="sm" onClick={() => retry()}>
            {t.retry}
          </Button>
        }
      />
    </div>
  );
}
