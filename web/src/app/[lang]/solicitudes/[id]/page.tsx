import { Suspense } from "react";
import Link from "next/link";
import { ArrowLeft, BadgeCheck } from "lucide-react";
import { data, getContext } from "@/data";
import type { MyRfq, RfqBoardRow } from "@/data/types";
import type { Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { fmt } from "@/i18n/format";
import { fill, l10n, plural } from "@/i18n/l10n";
import { qtyWithUnit, unitShort } from "@/i18n/labels";
import { buttonClass } from "@/components/ui/button";
import { EmptyState, Loading, Skeleton } from "@/components/ui/states";
import { rfqText } from "@/components/trade/rfq-row";
import { TranslateTrigger } from "@/components/trade/translate-trigger";
import { RfqQuoteButton } from "@/components/orders/rfq-quote-button";
import { RfqQuotes, RfqStatusChip } from "@/components/orders/my-rfqs";

export async function generateMetadata() {
  return { title: getDict(await getLang()).rfq.title };
}

export default async function RfqDetailPage({ params }: PageProps<"/[lang]/solicitudes/[id]">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-[960px] px-4 pt-4 lg:px-6 lg:pt-6">
      <Link href={`/${lang}/solicitudes`} className="-my-[13px] inline-flex items-center gap-1 py-[13px] text-sm font-semibold text-sea lg:my-0 lg:py-0 hover:underline">
        <ArrowLeft aria-hidden className="size-4" />
        {t.rfqReply.detail.back}
      </Link>
      <Suspense
        fallback={
          <Loading label={t.common.loading} className="mt-3 space-y-3">
            <Skeleton className="h-8 w-2/3" />
            <Skeleton className="h-40 w-full" />
          </Loading>
        }
      >
        <Detail lang={lang} t={t} params={params} />
      </Suspense>
    </div>
  );
}

async function Detail({ lang, t, params }: { lang: Lang; t: Dict; params: PageProps<"/[lang]/solicitudes/[id]">["params"] }) {
  const { id } = await params;
  const td = t.rfqReply.detail;
  if (!/^[0-9a-f-]{36}$/i.test(id)) return <EmptyState className="mt-3" titleAs="h1" title={td.notFound} text={td.notFoundHint} />;
  const db = data();
  const [board, ctx] = await Promise.all([db.getRfq(id), getContext()]);
  const role = ctx.company?.kind ?? null;
  // Alıcı kendi talebini (kapalı/sonuçlanmış dahil) rfqs tablosundan görür.
  const mine: MyRfq | null = role === "buyer" ? ((await db.listMyRfqs(id))[0] ?? null) : null;
  const r: RfqBoardRow | null =
    board ??
    (mine
      ? {
          ...mine,
          category_slug: null,
          category_name: null,
          buyer_region: ctx.company?.region ?? null,
          buyer_verified: ctx.company?.verification === "verified",
          is_mine: true,
          quoted_by_me: false,
        }
      : null);
  if (!r) return <EmptyState className="mt-3" titleAs="h1" title={td.notFound} text={td.notFoundHint} />;

  const f = fmt(lang);
  const txt = rfqText(r, lang);
  const catName = r.category_name
    ? l10n(r.category_name, lang)
    : r.category_id
      ? l10n((await db.listCategories()).find((c) => c.id === r.category_id)?.name, lang)
      : "";
  const needsTranslation = r.lang !== lang && !r.translations[lang] && role !== null;
  const facts: [string, string][] = [
    [td.qty, qtyWithUnit(lang, t.units, r.unit, r.qty)],
    [td.target, r.target_price_usd != null ? fill(t.rfq.perUnit, { price: f.usd(r.target_price_usd), unit: unitShort(t.units, r.unit) }) : "—"],
    [td.dest, r.dest_port],
    [td.neededBy, r.needed_by ? f.date(r.needed_by) : "—"],
    [td.category, catName || "—"],
  ];

  return (
    <article aria-labelledby="rfq-h" className="mt-3 rounded-box border border-line bg-paper">
      {needsTranslation && <TranslateTrigger rfqId={r.id} />}
      <header className="border-b border-line px-4 py-3">
        <div className="flex flex-wrap items-center gap-2">
          <h1 id="rfq-h" className="t-head text-[20px] leading-6">
            {txt.title}
          </h1>
          {mine && <RfqStatusChip status={mine.status} t={t.rfqReply} />}
        </div>
        <p className="t-data mt-1 flex flex-wrap items-center gap-x-2 text-xs text-ink-2">
          <span>
            {td.buyer}: {r.buyer_region ?? "—"}
          </span>
          {r.buyer_verified && (
            <span className="inline-flex items-center gap-0.5 text-ok-ink">
              <BadgeCheck aria-hidden className="size-3.5" />
              {td.verified}
            </span>
          )}
          <span className="text-ink-3-text">· {fill(td.published, { date: f.date(r.created_at) })}</span>
          <span className="text-ink-3-text">· {fill(td.expires, { date: f.date(r.expires_at) })}</span>
        </p>
      </header>

      <div className="px-4 py-3">
        {txt.details && <p className="text-[15px] whitespace-pre-line">{txt.details}</p>}
        {txt.translated && (
          <details className="mt-2 text-sm">
            <summary className="cursor-pointer text-xs font-semibold text-sea">
              {fill(td.showOriginal, { lang: t.lang.names[r.lang] })}
            </summary>
            <div lang={r.lang} className="mt-1 rounded-box bg-ground px-3 py-2">
              <p className="font-medium">{r.title}</p>
              {r.details && <p className="mt-0.5 whitespace-pre-line text-ink-2">{r.details}</p>}
            </div>
            <p className="mt-1 text-xs text-ink-3-text">{fill(td.translatedFrom, { lang: t.lang.names[r.lang] })}</p>
          </details>
        )}
        <dl className="t-data mt-3 grid grid-cols-2 gap-x-6 gap-y-2 sm:grid-cols-5">
          {facts.map(([k, v]) => (
            <div key={k} className="min-w-0">
              <dt className="text-xs text-ink-3-text">{k}</dt>
              <dd className="text-sm font-semibold">{v}</dd>
            </div>
          ))}
        </dl>
      </div>

      {role === "supplier" && board && (
        <footer className="flex flex-wrap items-center justify-between gap-3 border-t border-line bg-ground px-4 py-3">
          <p className="text-sm text-ink-2">{r.quoted_by_me ? td.quotedNote : td.supplierHint}</p>
          <RfqQuoteButton rfqId={r.id} quoted={r.quoted_by_me} lang={lang} t={t} size="md" />
        </footer>
      )}

      {mine && (
        <section aria-labelledby="rfq-q" className="border-t border-line px-4 py-3">
          <h2 id="rfq-q" className="t-head text-[15px]">
            {td.quotes}
            <span className="t-data ml-2 text-sm font-normal text-ink-2">
              {mine.quotes.length ? plural(lang, mine.quotes.length, t.rfqReply.quotesReceived) : ""}
            </span>
          </h2>
          <div className="mt-2">
            <RfqQuotes rfq={mine} lang={lang} t={t} />
          </div>
        </section>
      )}

      {!role && (
        <footer className="border-t border-line bg-ground px-4 py-3">
          <Link href={`/${lang}/ingresar?next=/${lang}/solicitudes/${r.id}`} className={buttonClass({ variant: "secondary", size: "sm" })}>
            {t.nav.signIn}
          </Link>
        </footer>
      )}
    </article>
  );
}
