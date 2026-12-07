"use server";

import { redirect } from "next/navigation";
import { cookies } from "next/headers";
import { data } from "@/data";
import { toDataError } from "@/data/supabase/errors";
import { isLang, type Lang } from "@/i18n/config";
import { createClient } from "@/lib/supabase/server";
import { safeNext as safeNextPath } from "@/lib/lang-pref";
import { attempt } from "./result";

export type AuthFormState = {
  status: "idle" | "error";
  code?: string;
  fields?: Partial<Record<string, true>>;
  /** Hata dönüşünde girilen değerler (şifre ASLA): React 19 form sıfırlaması alanları boşaltmasın (defaultValue) */
  values?: Partial<Record<string, string>>;
  /** Her hata dönüşünde değişir: form yeniden kurulur, defaultValue'lar uygulanır */
  nonce?: number;
};

/** Hata sonucu + girilen (şifre dışı) değerler. */
const fail = (f: FormData, keys: readonly string[], code: string | undefined, fields?: AuthFormState["fields"]): AuthFormState => ({
  status: "error",
  code,
  fields,
  values: Object.fromEntries(keys.map((k) => [k, String(f.get(k) ?? "").slice(0, 300)])),
  nonce: Date.now(),
});
const SIGN_IN = ["email"] as const;
const SIGN_UP = ["email", "role"] as const;
const ONBOARD = ["role", "full_name", "company_name", "region", "city", "phone", "locale"] as const;

const langOf = (f: FormData): Lang => (isLang(f.get("lang")) ? (f.get("lang") as Lang) : "es");
const safeNext = (v: FormDataEntryValue | null, lang: Lang) => safeNextPath(typeof v === "string" ? v : null, lang);
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export async function signInAction(_p: AuthFormState, f: FormData): Promise<AuthFormState> {
  const lang = langOf(f);
  const email = String(f.get("email") ?? "").trim().toLowerCase();
  const password = String(f.get("password") ?? "");
  const fields: AuthFormState["fields"] = {};
  if (!EMAIL.test(email)) fields.email = true;
  if (!password) fields.password = true;
  if (Object.keys(fields).length) return fail(f, SIGN_IN, "validation_failed", fields);
  const sb = await createClient();
  const { error } = await sb.auth.signInWithPassword({ email, password });
  if (error) return fail(f, SIGN_IN, toDataError(error).code);
  redirect(safeNext(f.get("next"), lang));
}

export async function signUpAction(_p: AuthFormState, f: FormData): Promise<AuthFormState> {
  const lang = langOf(f);
  const role = f.get("role") === "supplier" ? "supplier" : f.get("role") === "buyer" ? "buyer" : null;
  const email = String(f.get("email") ?? "").trim().toLowerCase();
  const password = String(f.get("password") ?? "");
  const fields: AuthFormState["fields"] = {};
  if (!role) fields.role = true;
  if (!EMAIL.test(email)) fields.email = true;
  if (password.length < 8) fields.password = true;
  if (Object.keys(fields).length) return fail(f, SIGN_UP, password && password.length < 8 ? "weak_password" : "validation_failed", fields);
  const sb = await createClient();
  const { data: res, error } = await sb.auth.signUp({ email, password, options: { data: { role, locale: lang } } });
  if (error) return fail(f, SIGN_UP, toDataError(error).code);
  // E-posta onayı kapalıysa oturum hemen açılır; açıksa (üretim) giriş sayfasına not ile.
  if (!res.session) redirect(`/${lang}/ingresar?registrado=1`);
  redirect(`/${lang}/registro/completar?rol=${role}`);
}

export async function onboardingAction(_p: AuthFormState, f: FormData): Promise<AuthFormState> {
  const lang = langOf(f);
  const role = f.get("role") === "supplier" ? "supplier" : "buyer";
  const full_name = String(f.get("full_name") ?? "").trim();
  const company_name = String(f.get("company_name") ?? "").trim();
  const locale = isLang(f.get("locale")) ? (f.get("locale") as Lang) : lang;
  const fields: AuthFormState["fields"] = {};
  if (full_name.length < 2) fields.full_name = true;
  if (company_name.length < 2 || company_name.length > 120) fields.company_name = true;
  if (Object.keys(fields).length) return fail(f, ONBOARD, "invalid_input", fields);
  const res = await attempt(() =>
    data().completeOnboarding({
      role,
      full_name,
      company_name,
      region: (f.get("region") as string) || null,
      city: String(f.get("city") ?? "").trim() || null,
      phone: String(f.get("phone") ?? "").trim() || null,
      locale,
    }),
  );
  if (!res.ok) return fail(f, ONBOARD, res.error);
  (await cookies()).set("trato_lang", locale, { path: "/", maxAge: 60 * 60 * 24 * 365, sameSite: "lax" });
  const next = safeNext(f.get("next"), lang);
  redirect(next === `/${lang}` ? `/${locale}` : next);
}

export async function signOutAction(f: FormData) {
  const lang = langOf(f);
  const sb = await createClient();
  await sb.auth.signOut();
  (await cookies()).delete("trato_onb");
  redirect(`/${lang}`);
}
