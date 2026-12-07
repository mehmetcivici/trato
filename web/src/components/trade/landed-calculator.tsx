"use client";

import { useEffect, useId, useRef, useState, useTransition } from "react";
import { estimateAction } from "@/actions/market";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { fill } from "@/i18n/l10n";
import { qtyShort, unitShort, type UnitCode } from "@/i18n/labels";
import type { LandedCost } from "@/data/types";
import { Field, InputWithSuffix, Select } from "@/components/ui/form";
import { ErrorState } from "@/components/ui/states";
import { LandedCostBreakdown } from "./landed-cost";
import { safeAction } from "@/lib/safe-action";
import { parseNum, toInput } from "@/components/orders/num";

/**
 * İndirilmiş maliyet hesaplayıcı: adet + liman → `estimate_landed_cost` (sunucu eylemi).
 * İlk sonuç sunucuda hesaplanmış gelir (JS olmadan da görünür); değişiklikler 350 ms gecikmeyle sorulur.
 */
export function LandedCalculator({
  productId,
  moq,
  unit,
  hsChapter,
  ports,
  initial,
  lang,
  t,
}: {
  productId: string;
  moq: number;
  unit: UnitCode;
  hsChapter: string;
  ports: { code: string; name: string }[];
  initial: LandedCost;
  lang: Lang;
  t: Pick<Dict, "landed" | "units" | "common">;
}) {
  const id = useId();
  const [qtyText, setQtyText] = useState(() => toInput(initial.qty, lang));
  const [port, setPort] = useState(initial.dest_port);
  const [lc, setLc] = useState(initial);
  const [error, setError] = useState(false);
  const [pending, start] = useTransition();
  const seq = useRef(0);

  const qty = parseNum(qtyText, lang); // ortak kural; belirsiz yazım → geçersiz (sessizce ×10 değil)
  const valid = Number.isFinite(qty) && qty > 0;
  const belowMoq = valid && qty < moq;

  useEffect(() => {
    if (!valid) return;
    const effective = Math.max(qty, moq);
    if (effective === lc.qty && port === lc.dest_port) return;
    const n = ++seq.current;
    const timer = setTimeout(() => {
      start(async () => {
        const res = await safeAction(() => estimateAction(productId, effective, port));
        if (n !== seq.current) return;
        if (res.ok) {
          setLc(res.value);
          setError(false);
        } else setError(true);
      });
    }, 350);
    return () => clearTimeout(timer);
  }, [qty, port, valid, moq, productId, lc.qty, lc.dest_port]);

  const portName = ports.find((p) => p.code === lc.dest_port)?.name ?? lc.dest_port;

  return (
    <div>
      <div className="grid gap-3 sm:grid-cols-[minmax(0,1fr)_minmax(0,1fr)]">
        <Field
          id={`${id}-qty`}
          label={t.landed.qty}
          error={!valid ? t.landed.error : undefined}
          hint={belowMoq ? fill(t.landed.belowMoq, { moq: qtyShort(lang, t.units, unit, moq) }) : undefined}
        >
          <InputWithSuffix
            id={`${id}-qty`}
            inputMode="numeric"
            value={qtyText}
            onChange={(e) => setQtyText(e.target.value)}
            suffix={unitShort(t.units, unit)}
            invalid={!valid}
            aria-describedby={belowMoq ? `${id}-qty-hint` : undefined}
          />
        </Field>
        <Field id={`${id}-port`} label={t.landed.port}>
          <Select id={`${id}-port`} value={port} onChange={(e) => setPort(e.target.value)}>
            {ports.map((p) => (
              <option key={p.code} value={p.code}>
                {p.name} · {p.code}
              </option>
            ))}
          </Select>
        </Field>
      </div>
      <p aria-live="polite" className="t-data mt-2 h-4 text-xs text-ink-3-text">
        {pending ? t.landed.updating : ""}
      </p>
      {error && <ErrorState title={t.landed.error} className="mb-3" />}
      <LandedCostBreakdown
        lc={lc}
        unit={unit}
        hsChapter={hsChapter}
        portName={portName}
        lang={lang}
        t={t.landed}
        units={t.units}
        days_t={t.common.days}
        busy={pending}
      />
    </div>
  );
}
