"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { cookies } from "next/headers";
import { data } from "@/data";
import { VE_STATES } from "@/config/regions";
import { isLang, LANG_COOKIE, type Lang } from "@/i18n/config";
import { DATA_SAVER_COOKIE, PREF_MAX_AGE } from "@/lib/prefs";
import { normalizePhone } from "@/lib/phone";
import { attempt, type Result } from "./result";

export type AccountFormState = {
  status: "idle" | "saved" | "error";
  code?: string;
  fields?: Partial<Record<string, true>>;
  /** Hata dönüşünde girilen değerler: React 19 form sıfırlaması kullanıcının yazdıklarını silmesin (defaultValue) */
  values?: Partial<Record<string, string>>;
  /** Her hata dönüşünde değişir: form yeniden kurulur, defaultValue'lar uygulanır */
  nonce?: number;
};

const PROFILE_FIELDS = ["full_name", "phone", "whatsapp", "locale"] as const;
const COMPANY_FIELDS = ["region", "city", "about", "website", "founded_year", "employees_range", "main_port", "tax_id", "legal_name", "address"] as const;
/** Hata sonucu + girilen değerler. */
const failWith = (f: FormData, keys: readonly string[], code: string | undefined, fields?: AccountFormState["fields"]): AccountFormState => ({
  status: "error",
  code,
  fields,
  values: Object.fromEntries(keys.map((k) => [k, String(f.get(k) ?? "").slice(0, 2000)])),
  nonce: Date.now(),
});

const text = (f: FormData, k: string) => String(f.get(k) ?? "").trim();
const orNull = (s: string) => (s === "" ? null : s);


/** Profil: ad, telefon, WhatsApp, dil. Dil değişirse arayüz yeni dile geçer (çerez + yönlendirme). */
export async function updateProfileAction(_p: AccountFormState, f: FormData): Promise<AccountFormState> {
  const lang: Lang = isLang(f.get("lang")) ? (f.get("lang") as Lang) : "es";
  const locale: Lang = isLang(f.get("locale")) ? (f.get("locale") as Lang) : lang;
  const full_name = text(f, "full_name");
  const phoneRaw = text(f, "phone");
  const waRaw = text(f, "whatsapp");
  const fields: AccountFormState["fields"] = {};
  const phone = phoneRaw ? normalizePhone(phoneRaw) : null;
  const whatsapp = waRaw ? normalizePhone(waRaw) : null;
  if (full_name.length < 2 || full_name.length > 120) fields.full_name = true;
  if (phoneRaw && !phone) fields.phone = true;
  if (waRaw && !whatsapp) fields.whatsapp = true;
  if (Object.keys(fields).length) {
    return failWith(f, PROFILE_FIELDS, fields.full_name ? "invalid_name" : "invalid_phone", fields);
  }
  const res = await attempt(() => data().updateProfile({ full_name, phone, whatsapp, locale }));
  if (!res.ok) return failWith(f, PROFILE_FIELDS, res.error);
  (await cookies()).set(LANG_COOKIE, locale, { path: "/", maxAge: PREF_MAX_AGE, sameSite: "lax" });
  revalidatePath(`/${lang}/cuenta`);
  if (locale !== lang) redirect(`/${locale}/cuenta`);
  return { status: "saved" };
}

/** Veri tasarrufu: çerez her durumda; oturum varsa profiles.data_saver da. */
export async function setDataSaverAction(on: boolean): Promise<Result<void>> {
  (await cookies()).set(DATA_SAVER_COOKIE, on ? "1" : "0", { path: "/", maxAge: PREF_MAX_AGE, sameSite: "lax" });
  const ctx = await data().getContext().catch(() => null);
  if (!ctx?.profile) return { ok: true, value: undefined };
  return attempt(() => data().setDataSaver(on));
}

const URL_RE = /^https?:\/\/[^\s/$.?#][^\s]*$/i;

/** Alıcı şirketi vitrin alanları (ad hariç) + özel bilgiler. */
export async function updateCompanyAction(_p: AccountFormState, f: FormData): Promise<AccountFormState> {
  const lang: Lang = isLang(f.get("lang")) ? (f.get("lang") as Lang) : "es";
  const fields: AccountFormState["fields"] = {};
  const region = text(f, "region");
  const website = text(f, "website");
  const year = text(f, "founded_year");
  const founded_year = year ? Number(year) : null;
  if (region && !(VE_STATES as readonly string[]).includes(region)) fields.region = true;
  if (website && !URL_RE.test(website)) fields.website = true;
  if (founded_year != null && (!Number.isInteger(founded_year) || founded_year < 1800 || founded_year > new Date().getFullYear())) {
    fields.founded_year = true;
  }
  if (Object.keys(fields).length) {
    return failWith(f, COMPANY_FIELDS, fields.website ? "invalid_url" : fields.founded_year ? "invalid_year" : "invalid_input", fields);
  }
  const detail = await data().getAccountDetail();
  if (!detail?.company) return failWith(f, COMPANY_FIELDS, "not_onboarded");
  const about = { ...detail.company.about };
  const aboutText = text(f, "about").slice(0, 2000);
  if (aboutText) about[lang] = aboutText;
  else delete about[lang];
  const employees = text(f, "employees_range");
  const res = await attempt(async () => {
    await data().updateCompany({
      region: orNull(region),
      city: orNull(text(f, "city").slice(0, 80)),
      about,
      website: orNull(website),
      founded_year,
      employees_range: orNull(employees),
      export_since: detail.company!.export_since,
      main_port: orNull(text(f, "main_port")) ?? detail.company!.main_port,
    });
    await data().updateCompanyPrivate({
      tax_id: orNull(text(f, "tax_id").slice(0, 40)),
      legal_name: orNull(text(f, "legal_name").slice(0, 160)),
      address: orNull(text(f, "address").slice(0, 300)),
    });
  });
  if (res.ok) revalidatePath(`/${lang}/cuenta`);
  return res.ok ? { status: "saved" } : failWith(f, COMPANY_FIELDS, res.error);
}

/** Doğrulama isteği (request_verification): şirket sahibi, isteğe bağlı not. */
export async function requestVerificationAction(_p: AccountFormState, f: FormData): Promise<AccountFormState> {
  const lang: Lang = isLang(f.get("lang")) ? (f.get("lang") as Lang) : "es";
  const note = text(f, "note").slice(0, 2000);
  const res = await attempt(() => data().requestVerification(orNull(note)));
  if (!res.ok) return failWith(f, ["note"], res.error);
  revalidatePath(`/${lang}/cuenta`);
  return { status: "saved" };
}
