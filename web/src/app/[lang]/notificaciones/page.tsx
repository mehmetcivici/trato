import { Suspense } from "react";
import Link from "next/link";
import { redirect } from "next/navigation";
import { data } from "@/data";
import type { Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { fill } from "@/i18n/l10n";
import { NotificationList } from "@/components/notifications/list";
import { EmptyState, Loading, Skeleton } from "@/components/ui/states";
import { cx } from "@/lib/cx";

const PAGE_SIZE = 20;

export async function generateMetadata() {
  return { title: getDict(await getLang()).notif.title };
}

export default async function NotificationsPage({ searchParams }: PageProps<"/[lang]/notificaciones">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-3xl px-4 pt-4 lg:pt-6">
      <h1 className="t-head text-[22px] leading-7">{t.notif.title}</h1>
      <Suspense
        fallback={
          <Loading label={t.common.loading} className="mt-4 space-y-2">
            {Array.from({ length: 6 }, (_, i) => (
              <Skeleton key={i} className="h-16 w-full" />
            ))}
          </Loading>
        }
      >
        <Page lang={lang} t={t} searchParams={searchParams} />
      </Suspense>
    </div>
  );
}

async function Page({ lang, t, searchParams }: { lang: Lang; t: Dict; searchParams: PageProps<"/[lang]/notificaciones">["searchParams"] }) {
  const sp = await searchParams;
  const raw = Array.isArray(sp.pagina) ? sp.pagina[0] : sp.pagina;
  const page = Math.max(1, Math.floor(Number(raw)) || 1);
  const res = await data().listNotifications({ limit: PAGE_SIZE, offset: (page - 1) * PAGE_SIZE });
  const pages = Math.max(1, Math.ceil(res.total / PAGE_SIZE));
  if (res.total === 0) return <EmptyState className="mt-4" title={t.notif.empty} text={t.notif.emptyHint} />;
  const href = (n: number) => `/${lang}/notificaciones${n > 1 ? `?pagina=${n}` : ""}`;
  // Elle yazılmış ya da eskimiş sayfa numarası: son sayfaya götür.
  if (page > pages) redirect(href(pages));
  const link = "flex h-11 items-center rounded-box border border-line bg-paper px-3 text-sm font-semibold hover:border-ink-3 lg:h-9";
  return (
    <div className="mt-4">
      <NotificationList lang={lang} items={res.rows} unread={res.unread} t={{ notif: t.notif, order: t.order }} />
      {pages > 1 && (
        <nav aria-label={t.notif.pagination} className="mt-4 flex items-center justify-between gap-3">
          {page > 1 ? (
            <Link href={href(page - 1)} className={link} rel="prev">
              {t.notif.newer}
            </Link>
          ) : (
            <span />
          )}
          <span className="t-data text-sm text-ink-2">{fill(t.notif.pageOf, { n: page, m: pages })}</span>
          {page < pages ? (
            <Link href={href(page + 1)} className={cx(link)} rel="next">
              {t.notif.older}
            </Link>
          ) : (
            <span />
          )}
        </nav>
      )}
    </div>
  );
}
