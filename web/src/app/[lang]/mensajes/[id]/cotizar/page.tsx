import { Suspense } from "react";
import Link from "next/link";
import { ArrowLeft } from "lucide-react";
import { data, getContext } from "@/data";
import type { Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { fill } from "@/i18n/l10n";
import { dayKey } from "@/i18n/format";
import { EmptyState, Loading, Skeleton } from "@/components/ui/states";
import { VerificationMark } from "@/components/trade/supplier-badge";
import { QuoteForm } from "@/components/orders/quote-form";

/** 40HC kullanılabilir hacmi — reference_data().constants.usable_cbm['40HC'] ile aynı (yalnız gösterim). */
const USABLE_40HC = 68;

export async function generateMetadata() {
  return { title: getDict(await getLang()).quoteForm.title };
}

export default async function QuoteComposePage({ params, searchParams }: PageProps<"/[lang]/mensajes/[id]/cotizar">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="min-h-0 bg-ground lg:h-full lg:overflow-y-auto">
      <Suspense
        fallback={
          <Loading label={t.common.loading} className="space-y-3 p-4 sm:p-5">
            <Skeleton className="h-7 w-1/3" />
            <Skeleton className="h-52 w-full" />
            <Skeleton className="h-72 w-full" />
          </Loading>
        }
      >
        <Compose lang={lang} t={t} params={params} searchParams={searchParams} />
      </Suspense>
    </div>
  );
}

async function Compose({
  lang,
  t,
  params,
  searchParams,
}: {
  lang: Lang;
  t: Dict;
  params: PageProps<"/[lang]/mensajes/[id]/cotizar">["params"];
  searchParams: PageProps<"/[lang]/mensajes/[id]/cotizar">["searchParams"];
}) {
  const [{ id }, sp] = await Promise.all([params, searchParams]);
  const db = data();
  // geçersiz kimlik: sorgu 22P02 ile hata ekranına düşmesin → aşağıdaki "bulunamadı" görünümü
  const [ctx, composer] = await Promise.all([getContext(), /^[0-9a-f-]{36}$/i.test(id) ? db.getQuoteComposer(id) : Promise.resolve(null)]);
  const back = (
    <Link href={`/${lang}/mensajes/${id}`} className="-my-[13px] inline-flex items-center gap-1 py-[13px] text-sm font-semibold text-sea lg:my-0 lg:py-0 hover:underline">
      <ArrowLeft aria-hidden className="size-4" />
      {t.quoteForm.backToChat}
    </Link>
  );
  if (!composer || composer.viewer_role !== "supplier" || ctx.company?.kind !== "supplier") {
    return (
      <div className="p-4 sm:p-5">
        {composer && back}
        <EmptyState className="mt-3" title={composer ? t.quoteForm.notAllowed : t.chat.notFound} />
      </div>
    );
  }
  const [products, ports] = await Promise.all([db.listQuoteProducts(), db.listPorts()]);
  const origin = ports.filter((p) => p.role === "origin");
  const dest = ports.filter((p) => p.role === "destination");
  const c = composer.counterpart;
  const wanted = typeof sp.solicitud === "string" ? sp.solicitud : null;
  const defaultOrigin =
    (ctx.company.main_port && origin.some((p) => p.code === ctx.company!.main_port) && ctx.company.main_port) ||
    products.find((p) => p.status === "active")?.fob_port ||
    origin[0]?.code ||
    "TRMER";

  return (
    <div className="mx-auto max-w-[1100px] px-3 py-4 sm:px-5">
      {back}
      <header className="mt-2 mb-4">
        <h1 className="t-head text-[22px] leading-7">{t.quoteForm.title}</h1>
        <p className="mt-0.5 flex flex-wrap items-center gap-x-2 text-sm text-ink-2">
          {fill(t.quoteForm.for, { name: c.name })}
          <VerificationMark status={c.verification} t={t.supplier} compact />
          <span className="t-data text-ink-3-text">{[c.city, c.region].filter((x, i, a) => x && a.indexOf(x) === i).join(", ")}</span>
        </p>
      </header>
      <QuoteForm
        lang={lang}
        conversationId={id}
        products={products}
        originPorts={origin}
        destPorts={dest}
        defaultOrigin={defaultOrigin}
        rfqs={composer.rfqs}
        initialRfqId={wanted}
        today={dayKey(new Date()) /* iş takvimi (America/Caracas), arka uçla aynı; UTC değil */}
        usableCbm={USABLE_40HC}
        buyerPresets={getDict(c.country === "TR" ? "tr" : "es").quoteForm.paymentPresets}
        t={{ quoteForm: t.quoteForm, units: t.units, errors: t.errors, common: t.common }}
      />
    </div>
  );
}
