import { Suspense } from "react";
import Link from "next/link";
import { ArrowRight } from "lucide-react";
import { data, getContext } from "@/data";
import type { OrderWithEvents } from "@/data/types";
import type { Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { fmt } from "@/i18n/format";
import { fill } from "@/i18n/l10n";
import { cx } from "@/lib/cx";
import { buttonClass } from "@/components/ui/button";
import { EmptyState, Loading, Skeleton } from "@/components/ui/states";
import { OrderTimeline } from "@/components/trade/order-timeline";
import { VerificationMark } from "@/components/trade/supplier-badge";
import { needsMyAction } from "@/components/orders/flow";
import { OrderLive } from "@/components/orders/order-live";

export async function generateMetadata() {
  return { title: getDict(await getLang()).order.title };
}

const FILTERS = ["all", "action", "active", "delivered", "cancelled"] as const;
type Filter = (typeof FILTERS)[number];

export default async function OrdersPage({ searchParams }: PageProps<"/[lang]/pedidos">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-[1440px] px-4 pt-4 lg:px-6 lg:pt-6">
      <h1 className="t-head text-[22px] leading-7">{t.order.title}</h1>
      <Suspense
        fallback={
          <Loading label={t.common.loading} className="mt-4 space-y-3">
            <Skeleton className="h-8 w-2/3" />
            <Skeleton className="h-44 w-full" />
            <Skeleton className="h-44 w-full" />
          </Loading>
        }
      >
        <Orders lang={lang} t={t} searchParams={searchParams} />
      </Suspense>
    </div>
  );
}

async function Orders({ lang, t, searchParams }: { lang: Lang; t: Dict; searchParams: PageProps<"/[lang]/pedidos">["searchParams"] }) {
  const sp = await searchParams;
  const filter: Filter = FILTERS.includes(sp.estado as Filter) ? (sp.estado as Filter) : "all";
  const db = data();
  const [orders, flags, ctx] = await Promise.all([db.listOrders(), db.getOrderFlags(), getContext()]);
  const role = ctx.company?.kind ?? "buyer";
  if (orders.length === 0)
    return (
      <>
        <OrderLive />
        <EmptyState className="mt-4" title={t.order.empty} text={t.order.emptyHint} />
      </>
    );

  const pendingPay = new Set(flags.pending_payment_orders);
  const reviewed = new Set(flags.reviewed_orders);
  const mine = (x: OrderWithEvents) =>
    needsMyAction(role, x.order.status, { pendingPayments: pendingPay.has(x.order.id) ? 1 : 0, reviewed: reviewed.has(x.order.id) });
  const inFilter = (x: OrderWithEvents, fl: Filter) =>
    fl === "all"
      ? true
      : fl === "action"
        ? mine(x)
        : fl === "delivered"
          ? x.order.status === "delivered"
          : fl === "cancelled"
            ? x.order.status === "cancelled"
            : x.order.status !== "delivered" && x.order.status !== "cancelled";
  const count = (fl: Filter) => orders.filter((x) => inFilter(x, fl)).length;
  const list = orders.filter((x) => inFilter(x, filter));
  const action = list.filter(mine);
  const rest = list.filter((x) => !mine(x));

  const card = (x: OrderWithEvents, highlight: boolean) => (
    <OrderCard key={x.order.id} x={x} role={role} highlight={highlight} flags={{ pendingPay, reviewed }} lang={lang} t={t} />
  );

  return (
    <>
      <OrderLive />
      <nav aria-label={t.order.filterLabel} className="-mx-4 mt-3">
        <ul className="flex gap-2 overflow-x-auto px-4 pb-1 [scrollbar-width:none]">
          {FILTERS.map((fl) => {
            const n = count(fl);
            const active = fl === filter;
            return (
              <li key={fl}>
                <Link
                  href={`/${lang}/pedidos${fl === "all" ? "" : `?estado=${fl}`}`}
                  aria-current={active ? "page" : undefined}
                  className={cx(
                    "flex h-11 items-center gap-1.5 rounded-box border px-3 text-sm whitespace-nowrap lg:h-8",
                    active ? "border-ink bg-ink text-paper" : "border-line bg-paper hover:border-ink-3",
                  )}
                >
                  {t.order.filters[fl]}
                  <span className={cx("t-data text-xs", active ? "text-paper/80" : fl === "action" && n > 0 ? "font-semibold text-signal-ink" : "text-ink-3-text")}>
                    {n}
                  </span>
                </Link>
              </li>
            );
          })}
        </ul>
      </nav>
      {list.length === 0 ? (
        <EmptyState className="mt-4" title={t.order.noneInFilter} />
      ) : (
        <>
          {action.length > 0 && filter !== "action" && (
            <h2 className="t-head mt-4 text-[15px]" id="g-action">
              {t.order.actionGroup}
            </h2>
          )}
          {action.length > 0 && <ul className="mt-2 space-y-3" aria-labelledby={filter !== "action" ? "g-action" : undefined}>{action.map((x) => card(x, true))}</ul>}
          {rest.length > 0 && action.length > 0 && (
            <h2 className="t-head mt-6 text-[15px]" id="g-rest">
              {t.order.otherGroup}
            </h2>
          )}
          {rest.length > 0 && <ul className="mt-2 space-y-3">{rest.map((x) => card(x, false))}</ul>}
        </>
      )}
    </>
  );
}

function OrderCard({
  x,
  role,
  highlight,
  flags,
  lang,
  t,
}: {
  x: OrderWithEvents;
  role: "buyer" | "supplier";
  highlight: boolean;
  flags: { pendingPay: Set<string>; reviewed: Set<string> };
  lang: Lang;
  t: Dict;
}) {
  const { order: o, events, counterpart, quote } = x;
  const f = fmt(lang);
  const facts: [string, string][] = [[t.order.total, f.usd(o.total_usd)]];
  if (quote) facts.push([t.quote.incoterm, `${quote.incoterm} ${quote.origin_port} → ${quote.dest_port ?? "—"}`]);
  if (o.vessel) facts.push([t.order.vessel, o.vessel]);
  if (o.bl_number) facts.push([t.order.bl, o.bl_number]);
  const supplierPending = role === "supplier" && flags.pendingPay.has(o.id) && o.status !== "cancelled";
  const next = supplierPending
    ? t.order.next.confirmPending
    : role === "buyer" && o.status === "delivered" && !flags.reviewed.has(o.id)
      ? t.order.next.review
      : t.order.next[role][o.status];
  const href = `/${lang}/pedidos/${o.id}`;
  return (
    <li>
      <article
        aria-labelledby={`o-${o.id}`}
        data-order={o.number}
        className={cx("rounded-box border bg-paper", highlight ? "border-ink-3 border-l-[3px] border-l-tag" : "border-line")}
      >
        <header className="flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 border-b border-line px-4 py-3">
          <div className="flex min-w-0 flex-wrap items-baseline gap-x-3">
            <h2 id={`o-${o.id}`} className="t-head t-data text-[17px]">
              <Link href={href} className="hover:text-sea hover:underline">
                {o.number}
              </Link>
            </h2>
            <span className="flex items-center gap-1 text-sm text-ink-2">
              <span className="text-ink-3-text">{t.order.counterpart[role]}</span>
              {counterpart.name}
              <VerificationMark status={counterpart.verification} t={t.supplier} compact />
            </span>
          </div>
          <p className="t-data text-sm">
            <span className="font-semibold">{t.order.status[o.status]}</span>
            <span className="text-ink-3-text"> · {f.date(o.updated_at)}</span>
          </p>
        </header>
        <div className="grid gap-4 px-4 py-4 lg:grid-cols-[280px_minmax(0,1fr)] lg:gap-8">
          <div>
            <dl className="t-data grid grid-cols-[auto_1fr] gap-x-4 gap-y-1 text-sm">
              {facts.map(([k, v]) => (
                <div key={k} className="contents">
                  <dt className="text-ink-3-text">{k}</dt>
                  <dd className="font-semibold">{v}</dd>
                </div>
              ))}
            </dl>
            <div className="mt-3">
              <p className="t-data text-xs text-ink-2">{fill(t.order.paid, { paid: f.usd(o.paid_usd), total: f.usd(o.total_usd) })}</p>
              <div className="mt-1 h-1.5 w-full overflow-hidden rounded-tag bg-ground">
                <div className="h-full bg-sea" style={{ width: `${o.total_usd > 0 ? Math.min(100, (o.paid_usd / o.total_usd) * 100) : 0}%` }} />
              </div>
            </div>
          </div>
          <OrderTimeline number={o.number} status={o.status} events={events} lang={lang} t={t.order} className="lg:pt-1" />
        </div>
        <footer className="flex flex-wrap items-center justify-between gap-3 border-t border-line bg-ground px-4 py-2.5">
          <p className="text-sm">
            <span className="t-narrow text-xs text-ink-3-text">{t.order.nextLabel}: </span>
            <span className={cx("font-semibold", highlight && "text-ink")}>{next}</span>
          </p>
          <div className="flex items-center gap-3">
            <Link href={`/${lang}/mensajes/${o.conversation_id}`} className="text-sm font-semibold text-sea hover:underline">
              {t.order.openChat}
            </Link>
            <Link href={href} className={buttonClass({ variant: highlight ? "primary" : "secondary", size: "sm" })}>
              {t.order.view}
              <ArrowRight aria-hidden className="size-4" />
            </Link>
          </div>
        </footer>
      </article>
    </li>
  );
}
