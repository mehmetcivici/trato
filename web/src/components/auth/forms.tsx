"use client";

import { useActionState, useState } from "react";
import Link from "next/link";
import { onboardingAction, signInAction, signUpAction, type AuthFormState } from "@/actions/auth";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { errorText } from "@/i18n/errors";
import { TR_PROVINCES, VE_STATES } from "@/config/regions";
import { Button } from "@/components/ui/button";
import { Field, Input, Select } from "@/components/ui/form";
import { ErrorState } from "@/components/ui/states";
import { cx } from "@/lib/cx";

export type AuthText = Pick<Dict, "auth" | "errors" | "lang">;
const idle: AuthFormState = { status: "idle" };

export function SignInForm({ lang, next, t }: { lang: Lang; next: string; t: AuthText }) {
  const [state, action, pending] = useActionState(signInAction, idle);
  const a = t.auth;
  const v = state.values ?? {};
  return (
    // key: hata dönüşünde form yeniden kurulur → e-posta korunur (şifre güvenlik gereği yeniden yazılır)
    <form key={state.nonce ?? 0} action={action} noValidate className="flex flex-col gap-4">
      <input type="hidden" name="lang" value={lang} />
      <input type="hidden" name="next" value={next} />
      {state.status === "error" && <ErrorState title={errorText(t.errors, state.code)} />}
      <Field id="email" label={a.email}>
        <Input id="email" name="email" type="email" autoComplete="email" defaultValue={v.email} required invalid={state.fields?.email} />
      </Field>
      <Field id="password" label={a.password}>
        <Input id="password" name="password" type="password" autoComplete="current-password" required invalid={state.fields?.password} />
      </Field>
      <Button type="submit" size="lg" full busy={pending} disabled={pending}>
        {pending ? a.signingIn : a.signIn}
      </Button>
      <p className="text-sm text-ink-2">
        {a.noAccount}{" "}
        <Link href={`/${lang}/registro`} className="font-semibold text-sea hover:underline">
          {a.createAccount}
        </Link>
      </p>
    </form>
  );
}

function RoleChoice({ value, onChange, t, invalid }: { value: string; onChange: (v: "buyer" | "supplier") => void; t: AuthText["auth"]; invalid?: boolean }) {
  const opts = [
    { v: "buyer" as const, label: t.roleBuyer, hint: t.roleBuyerHint },
    { v: "supplier" as const, label: t.roleSupplier, hint: t.roleSupplierHint },
  ];
  return (
    <fieldset className="flex flex-col gap-1">
      <legend className="mb-1 text-sm font-medium">{t.accountType}</legend>
      <div className="grid gap-2 sm:grid-cols-2">
        {opts.map((o) => (
          <label
            key={o.v}
            className={cx(
              "flex cursor-pointer items-start gap-2.5 rounded-box border bg-paper p-3 has-[:focus-visible]:outline-2 has-[:focus-visible]:outline-sea",
              value === o.v ? "border-sea bg-sea-wash" : invalid ? "border-signal" : "border-line hover:border-ink-3",
            )}
          >
            <input type="radio" name="role" value={o.v} checked={value === o.v} onChange={() => onChange(o.v)} className="mt-1 accent-sea" />
            <span>
              <span className="block text-[15px] font-semibold">{o.label}</span>
              <span className="block text-sm text-ink-2">{o.hint}</span>
            </span>
          </label>
        ))}
      </div>
    </fieldset>
  );
}

export function SignUpForm({ lang, initialRole, t }: { lang: Lang; initialRole: "buyer" | "supplier" | null; t: AuthText }) {
  const [state, action, pending] = useActionState(signUpAction, idle);
  // rol denetimli (useState): form yeniden kurulsa da seçim kalır
  const [role, setRole] = useState<string>(initialRole ?? "");
  const a = t.auth;
  const v = state.values ?? {};
  return (
    <form key={state.nonce ?? 0} action={action} noValidate className="flex flex-col gap-4">
      <input type="hidden" name="lang" value={lang} />
      {state.status === "error" && <ErrorState title={errorText(t.errors, state.code)} />}
      <RoleChoice value={role} onChange={setRole} t={a} invalid={state.fields?.role} />
      <Field id="email" label={a.email}>
        <Input id="email" name="email" type="email" autoComplete="email" defaultValue={v.email} required invalid={state.fields?.email} />
      </Field>
      <Field id="password" label={a.password} hint={a.passwordHint}>
        <Input id="password" name="password" type="password" autoComplete="new-password" minLength={8} required invalid={state.fields?.password} aria-describedby="password-hint" />
      </Field>
      <Button type="submit" size="lg" full busy={pending} disabled={pending}>
        {pending ? a.registering : a.register}
      </Button>
      <p className="text-sm text-ink-2">
        {a.haveAccount}{" "}
        <Link href={`/${lang}/ingresar`} className="font-semibold text-sea hover:underline">
          {a.signIn}
        </Link>
      </p>
    </form>
  );
}

export function OnboardingForm({
  lang,
  next,
  initialRole,
  t,
}: {
  lang: Lang;
  next: string;
  initialRole: "buyer" | "supplier";
  t: AuthText;
}) {
  const [state, action, pending] = useActionState(onboardingAction, idle);
  const [role, setRole] = useState<"buyer" | "supplier">(initialRole);
  const a = t.auth;
  const regions = role === "buyer" ? VE_STATES : TR_PROVINCES;
  const v = state.values ?? {};
  // girilen bölge/dil yalnız aynı rolle gönderildiyse geri yüklenir (rol değişince listeler değişir)
  const same = v.role === role;
  return (
    // key: hata dönüşünde form yeniden kurulur → alanlar girilen değerlerle (defaultValue) gelir
    <form key={state.nonce ?? 0} action={action} noValidate className="grid gap-4 sm:grid-cols-2">
      <input type="hidden" name="lang" value={lang} />
      <input type="hidden" name="next" value={next} />
      {state.status === "error" && <ErrorState className="sm:col-span-2" title={errorText(t.errors, state.code)} />}
      <div className="sm:col-span-2">
        <RoleChoice value={role} onChange={setRole} t={a} />
      </div>
      <Field id="full_name" label={a.fullName}>
        <Input id="full_name" name="full_name" autoComplete="name" defaultValue={v.full_name} required invalid={state.fields?.full_name} />
      </Field>
      <Field id="company_name" label={a.companyName}>
        <Input id="company_name" name="company_name" autoComplete="organization" defaultValue={v.company_name} required maxLength={120} invalid={state.fields?.company_name} />
      </Field>
      <Field id="region" label={role === "buyer" ? a.regionVE : a.regionTR}>
        <Select id="region" name="region" defaultValue={same ? (v.region ?? "") : ""} key={role}>
          <option value="">{a.choose}</option>
          {regions.map((r) => (
            <option key={r} value={r}>
              {r}
            </option>
          ))}
        </Select>
      </Field>
      <Field id="city" label={a.city}>
        <Input id="city" name="city" autoComplete="address-level2" defaultValue={v.city} />
      </Field>
      <Field id="phone" label={a.phone} hint={a.phoneHint}>
        <Input id="phone" name="phone" type="tel" autoComplete="tel" inputMode="tel" defaultValue={v.phone} aria-describedby="phone-hint" />
      </Field>
      <Field id="locale" label={a.locale}>
        <Select id="locale" name="locale" defaultValue={same && v.locale ? v.locale : role === "supplier" && lang === "es" ? "tr" : lang} key={`l-${role}`}>
          {(["es", "tr", "en"] as const).map((l) => (
            <option key={l} value={l}>
              {t.lang.names[l]}
            </option>
          ))}
        </Select>
      </Field>
      <div className="sm:col-span-2">
        <Button type="submit" size="lg" busy={pending} disabled={pending}>
          {pending ? a.finishing : a.finish}
        </Button>
      </div>
    </form>
  );
}
