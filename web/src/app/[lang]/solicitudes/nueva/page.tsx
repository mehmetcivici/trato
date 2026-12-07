import { Suspense } from "react";
import Link from "next/link";
import { ArrowLeft } from "lucide-react";
import { data, getContext } from "@/data";
import { errorText } from "@/i18n/errors";
import type { Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { l10n } from "@/i18n/l10n";
import { getDestPort } from "@/lib/request";
import { EmptyState, Loading, Skeleton } from "@/components/ui/states";
import { RfqForm } from "@/components/trade/rfq-form";

export async function generateMetadata() {
  return { title: getDict(await getLang()).rfq.form.title };
}

export default async function NewRfqPage() {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-2xl px-4 pt-4 lg:pt-6">
      <Link href={`/${lang}/solicitudes`} className="-my-[13px] inline-flex items-center gap-1 py-[13px] text-sm font-semibold text-sea lg:my-0 lg:py-0 hover:underline">
        <ArrowLeft aria-hidden className="size-4" />
        {t.rfq.title}
      </Link>
      <h1 className="t-head mt-2 text-[22px] leading-7">{t.rfq.form.title}</h1>
      <p className="mt-1 text-sm text-ink-2">{t.rfq.form.intro}</p>
      <div className="mt-5 rounded-box border border-line bg-paper p-4 sm:p-6">
        <Suspense fallback={<Loading label={t.common.loading}><Skeleton className="h-80 w-full" /></Loading>}>
          <FormLoader lang={lang} t={t} />
        </Suspense>
      </div>
    </div>
  );
}

async function FormLoader({ lang, t }: { lang: Lang; t: Dict }) {
  const db = data();
  const [categories, ports, dest, ctx] = await Promise.all([db.listCategories(), db.listPorts(), getDestPort(), getContext()]);
  if (ctx.profile?.role !== "buyer") return <EmptyState title={errorText(t.errors, "not_buyer")} />;
  return (
    <RfqForm
      lang={lang}
      categories={categories.map((c) => ({ id: c.id, name: l10n(c.name, lang) }))}
      ports={ports.filter((p) => p.role === "destination")}
      defaultPort={dest}
      t={{ rfq: t.rfq, units: t.units, common: t.common, errors: t.errors }}
    />
  );
}
