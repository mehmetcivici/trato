import { Suspense } from "react";
import type { Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { createClient } from "@/lib/supabase/server";
import { OnboardingForm } from "@/components/auth/forms";
import { Loading, Skeleton } from "@/components/ui/states";

export async function generateMetadata() {
  return { title: getDict(await getLang()).auth.onboardingTitle };
}

/** Kayıt tamamlama: complete_onboarding. Proxy, profili olmayan kullanıcıyı buraya yollar. */
export default async function OnboardingPage({ searchParams }: PageProps<"/[lang]/registro/completar">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-2xl px-4 pt-6 lg:pt-10">
      <h1 className="t-head text-[22px] leading-7">{t.auth.onboardingTitle}</h1>
      <p className="mt-1 text-sm text-ink-2">{t.auth.onboardingIntro}</p>
      <div className="mt-5 rounded-box border border-line bg-paper p-4 sm:p-6">
        <Suspense fallback={<Loading label={t.common.loading}><Skeleton className="h-96 w-full" /></Loading>}>
          <Form lang={lang} t={t} searchParams={searchParams} />
        </Suspense>
      </div>
    </div>
  );
}

async function Form({ lang, t, searchParams }: { lang: Lang; t: Dict; searchParams: PageProps<"/[lang]/registro/completar">["searchParams"] }) {
  const sp = await searchParams;
  const sb = await createClient();
  const { data } = await sb.auth.getUser();
  const meta = (data.user?.user_metadata ?? {}) as { role?: string };
  const role = sp.rol === "supplier" || (sp.rol !== "buyer" && meta.role === "supplier") ? "supplier" : "buyer";
  const next = typeof sp.next === "string" && sp.next.startsWith(`/${lang}`) ? sp.next : `/${lang}`;
  return <OnboardingForm lang={lang} next={next} initialRole={role} t={{ auth: t.auth, errors: t.errors, lang: t.lang }} />;
}
