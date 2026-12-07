import { Suspense } from "react";
import Link from "next/link";
import { data } from "@/data";
import { getDict, getLang, type Dict, type Lang } from "@/i18n";
import { l10n, plural } from "@/i18n/l10n";
import { cx } from "@/lib/cx";
import { pageMeta } from "@/lib/seo";
import { buttonClass } from "@/components/ui/button";
import { EmptyState, Loading, Skeleton } from "@/components/ui/states";
import { SupplierRow } from "@/components/supplier/supplier-row";

export async function generateMetadata() {
  const lang = await getLang();
  const t = getDict(lang);
  // canonical + hreflang (sitemap'teki alternatiflerle tutarlı)
  return pageMeta({ lang, path: "/proveedores", title: t.vitrine.directoryTitle, description: t.vitrine.directoryText });
}

/** Tedarikçi dizini (SSR, oturumsuz): supplier_directory + kategoriye göre süzme (?categoria=slug). */
export default async function SuppliersPage({ searchParams }: PageProps<"/[lang]/proveedores">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-[1440px] px-4 pt-4 lg:px-6 lg:pt-6">
      <h1 className="t-head text-[22px] leading-7 lg:text-[24px]">{t.vitrine.directoryTitle}</h1>
      <p className="mt-1 max-w-prose text-sm text-ink-2">{t.vitrine.directoryText}</p>
      <Suspense
        fallback={
          <Loading label={t.common.loading} className="mt-5 grid gap-2 lg:grid-cols-[200px_minmax(0,1fr)] lg:gap-6">
            <Skeleton className="hidden h-80 lg:block" />
            <div className="space-y-2">
              {Array.from({ length: 6 }, (_, i) => (
                <Skeleton key={i} className="h-20 w-full" />
              ))}
            </div>
          </Loading>
        }
      >
        <Directory lang={lang} t={t} searchParams={searchParams} />
      </Suspense>
    </div>
  );
}

async function Directory({ lang, t, searchParams }: { lang: Lang; t: Dict; searchParams: PageProps<"/[lang]/proveedores">["searchParams"] }) {
  const sp = await searchParams;
  const cat = (Array.isArray(sp.categoria) ? sp.categoria[0] : sp.categoria) ?? "";
  const [list, cats] = await Promise.all([data().listSuppliers(), data().listCategories()]);
  // Dizin alıcı içindir: yayında ürünü olmayan şirketler listelenmez (vitrin adresi yine açılır).
  const all = list.filter((s) => s.product_count > 0);
  const roots = cats.filter((c) => !c.parent_id);
  const name = new Map(cats.map((c) => [c.slug, l10n(c.name, lang)]));
  const count = (slug: string) => all.filter((s) => s.category_slugs.includes(slug)).length;
  const active = roots.find((c) => c.slug === cat) ?? null;
  const shown = active ? all.filter((s) => s.category_slugs.includes(active.slug)) : all;
  const href = (slug: string | null) => `/${lang}/proveedores${slug ? `?categoria=${slug}` : ""}`;
  const withCount = roots.map((c) => ({ c, n: count(c.slug) })).filter((x) => x.n > 0);

  return (
    <div className="mt-4 grid grid-cols-[minmax(0,1fr)] gap-x-6 gap-y-4 lg:mt-5 lg:grid-cols-[200px_minmax(0,1fr)]">
      <nav aria-label={t.home.categories} className="-mx-4 lg:hidden">
        <ul className="flex gap-2 overflow-x-auto px-4 pb-1 [scrollbar-width:none]">
          <li>
            <Chip href={href(null)} active={!active} label={t.vitrine.allCategories} n={all.length} />
          </li>
          {withCount.map(({ c, n }) => (
            <li key={c.id}>
              <Chip href={href(c.slug)} active={active?.id === c.id} label={l10n(c.name, lang)} n={n} />
            </li>
          ))}
        </ul>
      </nav>
      <aside className="hidden lg:block">
        <nav aria-label={t.home.categories} className="sticky top-[120px]">
          <h2 className="t-head mb-2 text-sm">{t.home.categories}</h2>
          <ul className="t-data text-[14px]">
            {[{ slug: null as string | null, label: t.vitrine.allCategories, n: all.length, on: !active }, ...withCount.map(({ c, n }) => ({ slug: c.slug, label: l10n(c.name, lang), n, on: active?.id === c.id }))].map((x) => (
              <li key={x.slug ?? "all"}>
                <Link
                  href={href(x.slug)}
                  aria-current={x.on ? "page" : undefined}
                  className={cx(
                    "flex items-baseline justify-between gap-2 rounded-box px-2 py-1.5",
                    x.on ? "bg-sea-wash font-semibold text-sea-deep" : "text-ink-2 hover:bg-paper hover:text-ink",
                  )}
                >
                  <span className="min-w-0 truncate">{x.label}</span>
                  <span className="text-xs text-ink-3-text">{x.n}</span>
                </Link>
              </li>
            ))}
          </ul>
        </nav>
      </aside>
      <section aria-labelledby="dir-h" className="min-w-0">
        <h2 id="dir-h" className="t-narrow mb-2 border-b border-line pb-2 text-sm text-ink-2">
          {active ? `${l10n(active.name, lang)} · ` : ""}
          {plural(lang, shown.length, t.vitrine.count)}
        </h2>
        {shown.length === 0 ? (
          <EmptyState
            title={t.vitrine.empty}
            text={t.vitrine.emptyText}
            action={
              <Link href={href(null)} className={buttonClass({ variant: "secondary", size: "sm" })}>
                {t.vitrine.allCategories}
              </Link>
            }
          />
        ) : (
          <ul className="grid gap-2 xl:grid-cols-2">
            {shown.map((s) => (
              <li key={s.id} className="flex">
                <SupplierRow
                  s={s}
                  lang={lang}
                  t={t}
                  categoryNames={s.category_slugs.map((x) => name.get(x)).filter((x): x is string => Boolean(x))}
                />
              </li>
            ))}
          </ul>
        )}
      </section>
    </div>
  );
}

function Chip({ href, active, label, n }: { href: string; active: boolean; label: string; n: number }) {
  return (
    <Link
      href={href}
      aria-current={active ? "page" : undefined}
      className={cx(
        "t-narrow flex h-11 items-center gap-1.5 rounded-box border px-3 text-sm whitespace-nowrap",
        active ? "border-ink bg-ink text-paper" : "border-line bg-paper text-ink",
      )}
    >
      {label}
      <span className={cx("t-data text-xs", active ? "text-paper/80" : "text-ink-3-text")}>{n}</span>
    </Link>
  );
}
