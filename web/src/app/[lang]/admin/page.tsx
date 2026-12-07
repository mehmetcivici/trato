import { Suspense } from "react";
import Link from "next/link";
import { notFound } from "next/navigation";
import { data } from "@/data";
import { DataError } from "@/data/types";
import type { Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { fmt } from "@/i18n/format";
import { VerificationQueue } from "@/components/admin/queue";
import { EmptyState, Loading, Skeleton } from "@/components/ui/states";
import { cx } from "@/lib/cx";

export async function generateMetadata() {
  return { title: getDict(await getLang()).admin.title };
}

export default async function AdminPage({ searchParams }: PageProps<"/[lang]/admin">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-[1100px] px-4 pt-4 lg:px-6 lg:pt-6">
      <h1 className="t-head text-[22px] leading-7">{t.admin.title}</h1>
      <Suspense
        fallback={
          <Loading label={t.common.loading} className="mt-4 space-y-3">
            <Skeleton className="h-24 w-full" />
            <Skeleton className="h-64 w-full" />
          </Loading>
        }
      >
        <Admin lang={lang} t={t} searchParams={searchParams} />
      </Suspense>
    </div>
  );
}

async function Admin({ lang, t, searchParams }: { lang: Lang; t: Dict; searchParams: PageProps<"/[lang]/admin">["searchParams"] }) {
  const sp = await searchParams;
  const all = (Array.isArray(sp.estado) ? sp.estado[0] : sp.estado) === "todas";
  const db = data();
  let overview, rows;
  try {
    [overview, rows] = await Promise.all([db.adminOverview(), db.adminListCompanies({ status: all ? "all" : "pending" })]);
  } catch (e) {
    if (e instanceof DataError && (e.code === "not_admin" || e.code === "not_authenticated")) notFound();
    throw e;
  }
  const f = fmt(lang);
  const a = t.admin;
  const stats: [string, number][] = [
    [a.stats.pending, overview.pending],
    [a.stats.suppliers, overview.suppliers],
    [a.stats.buyers, overview.buyers],
    [a.stats.products, overview.products],
    [a.stats.openRfqs, overview.open_rfqs],
    [a.stats.orders, overview.orders],
  ];
  const tab = (active: boolean) =>
    cx(
      "flex h-11 items-center border px-3 text-sm font-semibold first:rounded-l-box last:rounded-r-box lg:h-9",
      active ? "border-ink bg-ink text-paper" : "border-line bg-paper text-ink-2 hover:text-ink",
    );

  return (
    <div className="mt-4 space-y-8">
      <section aria-labelledby="ad-over">
        <h2 id="ad-over" className="sr-only">
          {a.overview}
        </h2>
        <dl className="grid grid-cols-2 gap-px overflow-hidden rounded-box border border-line bg-line sm:grid-cols-3 lg:grid-cols-6">
          {stats.map(([label, n]) => (
            <div key={label} className="bg-paper px-4 py-3 max-sm:last:odd:col-span-2">
              <dt className="t-narrow text-xs text-ink-3-text">{label}</dt>
              <dd className="t-data mt-0.5 text-[22px] leading-7 font-semibold">{f.int(n)}</dd>
            </div>
          ))}
        </dl>
      </section>

      <section aria-labelledby="ad-queue">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <h2 id="ad-queue" className="t-head text-[18px]">
            {a.queue}
          </h2>
          <nav aria-label={a.filterLabel} className="flex">
            <Link href={`/${lang}/admin`} aria-current={!all ? "page" : undefined} className={tab(!all)}>
              {a.pending}
            </Link>
            <Link href={`/${lang}/admin?estado=todas`} aria-current={all ? "page" : undefined} className={cx(tab(all), "-ml-px")}>
              {a.all}
            </Link>
          </nav>
        </div>
        <div className="mt-3">
          {rows.length === 0 ? (
            <EmptyState title={all ? a.empty : a.emptyPending} />
          ) : (
            <VerificationQueue lang={lang} rows={rows} t={{ admin: t.admin, errors: t.errors }} />
          )}
        </div>
      </section>
    </div>
  );
}
