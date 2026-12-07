"use client";

import { useActionState } from "react";
import { createRfqAction, type RfqFormState } from "@/actions/rfqs";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { errorText } from "@/i18n/errors";
import { Button } from "@/components/ui/button";
import { ErrorState } from "@/components/ui/states";
import { Field, Input, Select, Textarea } from "@/components/ui/form";

const UNITS = ["pcs", "kg", "m2", "m", "set", "box", "ton"] as const;

/** Talep formu (rfqs). JS olmadan da gönderilir; doğrulama sunucu eyleminde. */
export function RfqForm({
  lang,
  categories,
  ports,
  defaultPort,
  t,
}: {
  lang: Lang;
  categories: { id: string; name: string }[];
  ports: { code: string; name: string }[];
  defaultPort: string;
  t: Pick<Dict, "rfq" | "units" | "common" | "errors">;
}) {
  const [state, action, pending] = useActionState<RfqFormState, FormData>(createRfqAction, { status: "idle" });
  const f = t.rfq.form;
  const err = state.errors ?? {};
  const v = state.values ?? {};
  return (
    // key: hata dönüşünde form yeniden kurulur → alanlar girilen değerlerle (defaultValue) gelir
    <form key={state.nonce ?? 0} action={action} noValidate className="grid gap-4 sm:grid-cols-2">
      <input type="hidden" name="lang" value={lang} />
      {state.code && <ErrorState className="sm:col-span-2" title={errorText(t.errors, state.code)} />}
      <Field id="rfq-title" label={f.fTitle} hint={f.fTitleHint} error={err.title ? f.errTitle : undefined} className="sm:col-span-2">
        <Input id="rfq-title" name="title" defaultValue={v.title} required minLength={4} maxLength={160} invalid={err.title} aria-describedby={err.title ? "rfq-title-error" : "rfq-title-hint"} />
      </Field>
      <Field id="rfq-details" label={f.fDetails} hint={f.fDetailsHint} optional={t.common.optional} className="sm:col-span-2">
        <Textarea id="rfq-details" name="details" defaultValue={v.details} rows={4} maxLength={4000} aria-describedby="rfq-details-hint" />
      </Field>
      <Field id="rfq-cat" label={f.fCategory}>
        <Select id="rfq-cat" name="category" defaultValue={v.category ?? ""}>
          <option value="">—</option>
          {categories.map((c) => (
            <option key={c.id} value={c.id}>
              {c.name}
            </option>
          ))}
        </Select>
      </Field>
      <div className="grid grid-cols-[minmax(0,1fr)_minmax(0,1fr)] gap-3">
        <Field id="rfq-qty" label={f.fQty} error={err.qty ? f.errQty : undefined}>
          <Input id="rfq-qty" name="qty" defaultValue={v.qty} inputMode="decimal" required invalid={err.qty} className="t-data" />
        </Field>
        <Field id="rfq-unit" label={f.fUnit}>
          <Select id="rfq-unit" name="unit" defaultValue={v.unit || "pcs"}>
            {UNITS.map((u) => (
              <option key={u} value={u}>
                {t.units[u].other}
              </option>
            ))}
          </Select>
        </Field>
      </div>
      <Field id="rfq-target" label={f.fTarget} optional={t.common.optional} error={err.target ? f.errTarget : undefined}>
        <Input id="rfq-target" name="target" defaultValue={v.target} inputMode="decimal" invalid={err.target} className="t-data" />
      </Field>
      <Field id="rfq-dest" label={f.fDest}>
        <Select id="rfq-dest" name="dest" defaultValue={v.dest || defaultPort}>
          {ports.map((p) => (
            <option key={p.code} value={p.code}>
              {p.name} · {p.code}
            </option>
          ))}
        </Select>
      </Field>
      <Field id="rfq-date" label={f.fNeededBy} optional={t.common.optional}>
        <Input id="rfq-date" name="needed_by" type="date" defaultValue={v.needed_by} />
      </Field>
      <div className="flex items-center gap-3 sm:col-span-2">
        <Button type="submit" size="lg" busy={pending} disabled={pending}>
          {pending ? f.submitting : f.submit}
        </Button>
      </div>
    </form>
  );
}
