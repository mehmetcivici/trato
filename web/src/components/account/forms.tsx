"use client";

import { useActionState, type ReactNode } from "react";
import { requestVerificationAction, updateCompanyAction, updateProfileAction, type AccountFormState } from "@/actions/account";
import type { AccountCompany, AccountProfile, CompanyPrivate } from "@/data/account-types";
import type { Port } from "@/data/types";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { errorText } from "@/i18n/errors";
import { fill } from "@/i18n/l10n";
import { VE_STATES } from "@/config/regions";
import { Button } from "@/components/ui/button";
import { Field, Input, Select, Textarea } from "@/components/ui/form";
import { ErrorState } from "@/components/ui/states";

export type AccountText = Pick<Dict, "account" | "errors" | "lang">;
const idle: AccountFormState = { status: "idle" };
const EMPLOYEES = ["1-10", "11-50", "51-200", "201-500", "500+"];

function Status({ state, t }: { state: AccountFormState; t: AccountText }) {
  return (
    <div aria-live="polite">
      {state.status === "saved" && <p className="text-sm font-semibold text-ok-ink">{t.account.saved}</p>}
      {state.status === "error" && <ErrorState title={errorText(t.errors, state.code)} />}
    </div>
  );
}

function SaveRow({ pending, label, state, t }: { pending: boolean; label: string; state: AccountFormState; t: AccountText }) {
  return (
    <div className="flex flex-wrap items-center gap-3 sm:col-span-2">
      <Button type="submit" busy={pending} disabled={pending}>
        {pending ? t.account.saving : label}
      </Button>
      <Status state={state} t={t} />
    </div>
  );
}

/** Ad, telefon, WhatsApp, dil. Dil değişirse sunucu eylemi yeni dilin /cuenta sayfasına yönlendirir. */
export function ProfileForm({ lang, profile, email, t }: { lang: Lang; profile: AccountProfile; email: string | null; t: AccountText }) {
  const [state, action, pending] = useActionState(updateProfileAction, idle);
  const a = t.account;
  // hata dönüşünde girilen değerler (form key ile yeniden kurulur; yoksa sunucudaki kayıt)
  const v = state.values ?? {};
  return (
    <form key={state.nonce ?? 0} action={action} noValidate className="grid gap-4 sm:grid-cols-2">
      <input type="hidden" name="lang" value={lang} />
      <Field id="full_name" label={a.fullName} className="sm:col-span-2" error={state.fields?.full_name ? errorText(t.errors, "invalid_name") : undefined}>
        <Input id="full_name" name="full_name" defaultValue={v.full_name ?? profile.full_name} autoComplete="name" required maxLength={120} invalid={state.fields?.full_name} />
      </Field>
      <Field id="phone" label={a.phone} hint={a.phoneHint} optional={undefined} error={state.fields?.phone ? errorText(t.errors, "invalid_phone") : undefined}>
        <Input id="phone" name="phone" type="tel" inputMode="tel" autoComplete="tel" defaultValue={v.phone ?? profile.phone ?? ""} placeholder="+58 412 555 0123" invalid={state.fields?.phone} aria-describedby="phone-hint" />
      </Field>
      <Field id="whatsapp" label={a.whatsapp} hint={a.phoneHint} error={state.fields?.whatsapp ? errorText(t.errors, "invalid_phone") : undefined}>
        <Input id="whatsapp" name="whatsapp" type="tel" inputMode="tel" defaultValue={v.whatsapp ?? profile.whatsapp ?? ""} placeholder="+58 412 555 0123" invalid={state.fields?.whatsapp} aria-describedby="whatsapp-hint" />
      </Field>
      <Field id="locale" label={a.language}>
        <Select id="locale" name="locale" defaultValue={v.locale ?? profile.locale}>
          {(Object.keys(t.lang.names) as Lang[]).map((l) => (
            <option key={l} value={l}>
              {t.lang.names[l]}
            </option>
          ))}
        </Select>
      </Field>
      <Field id="email-ro" label={a.email} hint={a.emailHint}>
        <Input id="email-ro" value={email ?? ""} readOnly disabled aria-describedby="email-ro-hint" />
      </Field>
      <SaveRow pending={pending} label={a.save} state={state} t={t} />
    </form>
  );
}

/** Alıcı şirketi: vitrin alanları (ad hariç) + özel bilgiler. */
export function BuyerCompanyForm({
  lang,
  company,
  priv,
  ports,
  t,
  nameNode,
}: {
  lang: Lang;
  company: AccountCompany;
  priv: CompanyPrivate | null;
  ports: Port[];
  t: AccountText;
  nameNode: ReactNode;
}) {
  const [state, action, pending] = useActionState(updateCompanyAction, idle);
  const a = t.account;
  const v = state.values ?? {};
  const about = v.about ?? company.about[lang] ?? company.about.es ?? "";
  return (
    <form key={state.nonce ?? 0} action={action} noValidate className="grid gap-4 sm:grid-cols-2">
      <input type="hidden" name="lang" value={lang} />
      <div className="sm:col-span-2">
        <p className="text-sm font-medium">{a.companyName}</p>
        <div className="mt-1 flex flex-wrap items-center gap-x-3 text-[15px] font-semibold">{nameNode}</div>
      </div>
      <Field id="region" label={a.region}>
        <Select id="region" name="region" defaultValue={v.region ?? company.region ?? ""}>
          <option value="">{a.none}</option>
          {VE_STATES.map((s) => (
            <option key={s} value={s}>
              {s}
            </option>
          ))}
        </Select>
      </Field>
      <Field id="city" label={a.city}>
        <Input id="city" name="city" defaultValue={v.city ?? company.city ?? ""} autoComplete="address-level2" maxLength={80} />
      </Field>
      <Field id="about" label={a.about} className="sm:col-span-2" hint={fill(a.aboutHint, { lang: t.lang.names[lang] })}>
        <Textarea id="about" name="about" defaultValue={about} maxLength={2000} rows={3} aria-describedby="about-hint" />
      </Field>
      <Field id="website" label={a.website} error={state.fields?.website ? errorText(t.errors, "invalid_url") : undefined}>
        <Input id="website" name="website" type="url" inputMode="url" defaultValue={v.website ?? company.website ?? ""} placeholder="https://" invalid={state.fields?.website} />
      </Field>
      <Field id="founded_year" label={a.foundedYear} error={state.fields?.founded_year ? errorText(t.errors, "invalid_year") : undefined}>
        <Input id="founded_year" name="founded_year" inputMode="numeric" defaultValue={v.founded_year ?? company.founded_year ?? ""} maxLength={4} invalid={state.fields?.founded_year} />
      </Field>
      <Field id="employees_range" label={a.employees}>
        <Select id="employees_range" name="employees_range" defaultValue={v.employees_range ?? company.employees_range ?? ""}>
          <option value="">{a.none}</option>
          {EMPLOYEES.map((r) => (
            <option key={r} value={r}>
              {r}
            </option>
          ))}
        </Select>
      </Field>
      <Field id="main_port" label={a.mainPort}>
        <Select id="main_port" name="main_port" defaultValue={v.main_port ?? company.main_port ?? ""}>
          <option value="">{a.none}</option>
          {ports.map((p) => (
            <option key={p.code} value={p.code}>
              {p.name} ({p.code})
            </option>
          ))}
        </Select>
      </Field>

      <fieldset className="grid gap-4 border-t border-line pt-4 sm:col-span-2 sm:grid-cols-2">
        <legend className="sr-only">{a.privateData}</legend>
        <div className="sm:col-span-2">
          <h3 className="text-sm font-semibold">{a.privateData}</h3>
          <p className="mt-0.5 text-sm text-ink-2">{a.privateNote}</p>
        </div>
        <Field id="tax_id" label={a.taxId}>
          <Input id="tax_id" name="tax_id" defaultValue={v.tax_id ?? priv?.tax_id ?? ""} placeholder="J-12345678-9" maxLength={40} autoComplete="off" />
        </Field>
        <Field id="legal_name" label={a.legalName}>
          <Input id="legal_name" name="legal_name" defaultValue={v.legal_name ?? priv?.legal_name ?? ""} maxLength={160} autoComplete="organization" />
        </Field>
        <Field id="address" label={a.address} className="sm:col-span-2">
          <Textarea id="address" name="address" defaultValue={v.address ?? priv?.address ?? ""} maxLength={300} rows={2} autoComplete="street-address" />
        </Field>
      </fieldset>
      <SaveRow pending={pending} label={a.save} state={state} t={t} />
    </form>
  );
}

/** Doğrulama isteği: unvan ve vergi no dolu olmalı (yoksa missing_company_details). */
export function VerificationRequestForm({ lang, t }: { lang: Lang; t: AccountText }) {
  const [state, action, pending] = useActionState(requestVerificationAction, idle);
  const a = t.account;
  return (
    <form key={state.nonce ?? 0} action={action} noValidate className="grid gap-3">
      <input type="hidden" name="lang" value={lang} />
      <Field id="vr-note" label={a.verifyNote}>
        <Textarea id="vr-note" name="note" defaultValue={state.values?.note} rows={2} maxLength={2000} />
      </Field>
      <div className="flex flex-wrap items-center gap-3">
        <Button type="submit" variant="secondary" busy={pending} disabled={pending}>
          {a.verifyRequest}
        </Button>
        <div aria-live="polite">
          {state.status === "saved" && <p className="text-sm font-semibold text-ok-ink">{a.verifyDone}</p>}
          {state.status === "error" && <ErrorState title={errorText(t.errors, state.code)} />}
        </div>
      </div>
    </form>
  );
}
