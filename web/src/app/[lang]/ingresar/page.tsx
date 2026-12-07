import { Suspense } from "react";
import type { Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { SignInForm } from "@/components/auth/forms";
import { Loading, Skeleton } from "@/components/ui/states";
import { DEMO_HINT } from "@/lib/demo";

export async function generateMetadata() {
  return { title: getDict(await getLang()).auth.signInTitle };
}

export default async function SignInPage({ searchParams }: PageProps<"/[lang]/ingresar">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-md px-4 pt-6 lg:pt-10">
      <h1 className="t-head text-[22px] leading-7">{t.auth.signInTitle}</h1>
      <p className="mt-1 text-sm text-ink-2">{t.auth.signInIntro}</p>
      <div className="mt-5 rounded-box border border-line bg-paper p-4 sm:p-6">
        <Suspense fallback={<Loading label={t.common.loading}><Skeleton className="h-56 w-full" /></Loading>}>
          <Form lang={lang} t={t} searchParams={searchParams} />
        </Suspense>
      </div>
      {DEMO_HINT && <p className="t-data mt-3 text-xs text-ink-3-text">{DEMO_HINT}</p>}
    </div>
  );
}

async function Form({ lang, t, searchParams }: { lang: Lang; t: Dict; searchParams: PageProps<"/[lang]/ingresar">["searchParams"] }) {
  const sp = await searchParams;
  const next = typeof sp.next === "string" && sp.next.startsWith(`/${lang}`) ? sp.next : `/${lang}`;
  return <SignInForm lang={lang} next={next} t={{ auth: t.auth, errors: t.errors, lang: t.lang }} />;
}
