import { Suspense } from "react";
import type { Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { SignUpForm } from "@/components/auth/forms";
import { Loading, Skeleton } from "@/components/ui/states";

export async function generateMetadata() {
  return { title: getDict(await getLang()).auth.registerTitle };
}

export default async function RegisterPage({ searchParams }: PageProps<"/[lang]/registro">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-xl px-4 pt-6 lg:pt-10">
      <h1 className="t-head text-[22px] leading-7">{t.auth.registerTitle}</h1>
      <p className="mt-1 text-sm text-ink-2">{t.auth.registerIntro}</p>
      <div className="mt-5 rounded-box border border-line bg-paper p-4 sm:p-6">
        <Suspense fallback={<Loading label={t.common.loading}><Skeleton className="h-72 w-full" /></Loading>}>
          <Form lang={lang} t={t} searchParams={searchParams} />
        </Suspense>
      </div>
    </div>
  );
}

async function Form({ lang, t, searchParams }: { lang: Lang; t: Dict; searchParams: PageProps<"/[lang]/registro">["searchParams"] }) {
  const sp = await searchParams;
  const role = sp.rol === "buyer" || sp.rol === "supplier" ? sp.rol : null;
  return <SignUpForm lang={lang} initialRole={role} t={{ auth: t.auth, errors: t.errors, lang: t.lang }} />;
}
