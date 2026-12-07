import { Suspense } from "react";
import Link from "next/link";
import { redirect } from "next/navigation";
import { Search } from "lucide-react";
import { data, type ProductSort } from "@/data";
import { asLang, type Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { fill, l10n } from "@/i18n/l10n";
import { getDestPort, getSaveData } from "@/lib/request";
import { cx } from "@/lib/cx";
import { portOf } from "@/lib/ports";
import { pageMeta } from "@/lib/seo";
import { brand } from "@/config/brand";
import { ProductCard } from "@/components/trade/product-card";
import { RfqRow } from "@/components/trade/rfq-row";
import { AutoSubmitSelect } from "@/components/ui/auto-submit-select";
import { EmptyState, Loading, Skeleton } from "@/components/ui/states";
import { buttonClass } from "@/components/ui/button";

const SORTS: ProductSort[] = ["relevance", "newest", "price_asc", "landed_asc"];
// 30 = 2 / 3 / 5 sütunun katı (dar ekran, md–lg, xl)
const PAGE = 30;

export async function generateMetadata() {
  const lang = await getLang();
  const t = getDict(lang);
  return pageMeta({ lang, path: "", title: `${brand.name} · ${t.meta.title}`, description: t.seo.home.description, absolute: true });
}

export default async function MarketPage({ params, searchParams }: PageProps<"/[lang]">) {
  const lang = asLang((await params).lang);
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-[1440px] px-4 lg:px-6">
      <h1 className="sr-only">{t.meta.title}</h1>
      <form action={`/${lang}`} role="search" className="relative mt-3 lg:hidden">
        <label htmlFor="q-home" className="sr-only">
          {t.search.label}
        </label>
        <Search aria-hidden className="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-ink-3-text" />
        <input
          id="q-home"
          name="q"
          type="search"
          placeholder={t.search.placeholder}
          className="h-11 w-full rounded-box border border-line bg-paper pr-3 pl-9 text-[16px] placeholder:text-ink-3-text field-focus"
        />
      </form>
      <Suspense fallback={<MarketSkeleton t={t} />}>
        <Market lang={lang} t={t} searchParams={searchParams} />
      </Suspense>
    </div>
  );
}

async function Market({ lang, t, searchParams }: { lang: Lang; t: Dict; searchParams: PageProps<"/[lang]">["searchParams"] }) {
  const sp = await searchParams;
  const one = (v: string | string[] | undefined) => (Array.isArray(v) ? v[0] : v) ?? "";
  const q = one(sp.q).trim().slice(0, 100);
  const category = one(sp.categoria);
  const sort = (SORTS as string[]).includes(one(sp.orden)) ? (one(sp.orden) as ProductSort) : "relevance";
  const page = Math.max(1, Math.min(100, Number.parseInt(one(sp.pagina), 10) || 1));

  const db = data();
  const dest = await getDestPort();
  const [categories, products, rfqs, ports, saveData] = await Promise.all([
    db.listCategories(),
    db.listProducts({ dest_port: dest, query: q || null, category: category || null, sort, limit: PAGE, offset: (page - 1) * PAGE }),
    db.listRfqs({ limit: 5 }),
    db.listPorts(),
    getSaveData(),
  ]);
  const now = new Date();
  const portName = portOf(ports, dest).name;
  const activeCat = categories.find((c) => c.slug === category);
  const total = categories.reduce((a, c) => a + (c.product_count ?? 0), 0);
  const href = (patch: Record<string, string | null>) => {
    const u = new URLSearchParams();
    const merged = { q, categoria: category, orden: sort === "relevance" ? "" : sort, pagina: page > 1 ? String(page) : "", ...patch };
    for (const [k, v] of Object.entries(merged)) if (v) u.set(k, v);
    const s = u.toString();
    return `/${lang}${s ? `?${s}` : ""}`;
  };
  const catLink = (slug: string | null) => href({ categoria: slug, q: null, pagina: null });
  // Aralık dışı sayfa (?pagina=50): yanlış "bu kategoride ürün yok" yerine son sayfaya yönlendir
  if (products.length === 0 && page > 1) {
    const probe = await db.listProducts({ dest_port: dest, query: q || null, category: category || null, sort, limit: 1, offset: 0 });
    const last = Math.min(100, Math.ceil((probe[0]?.total_count ?? 0) / PAGE));
    redirect(href({ pagina: last > 1 ? String(last) : null }));
  }
  const totalCount = products[0]?.total_count ?? 0;
  // bağlantılar okunabilen sayfa sınırıyla (100) kesilir; 101+ bağlantısı hep 100. sayfayı açıyordu
  const pages = Math.min(100, Math.ceil(totalCount / PAGE));

  return (
    <div
      className={cx(
        "grid grid-cols-[minmax(0,1fr)] gap-x-6 gap-y-5 pt-4 lg:pt-6",
        "[grid-template-areas:'cats'_'rfq'_'prod']",
        "lg:grid-cols-[200px_minmax(0,1fr)] lg:grid-rows-[auto_1fr] lg:[grid-template-areas:'side_rfq'_'side_prod']",
      )}
    >
      {/* Kategoriler — mobil şerit */}
      <nav aria-label={t.home.categories} className="-mx-4 [grid-area:cats] lg:hidden">
        <ul className="relative flex gap-2 overflow-x-auto px-4 pb-1 [scrollbar-width:none]">
          <li>
            <CatChip href={catLink(null)} active={!activeCat} label={t.home.allCategories} count={total} />
          </li>
          {categories.map((c) => (
            <li key={c.id}>
              <CatChip href={catLink(c.slug)} active={activeCat?.id === c.id} label={l10n(c.name, lang)} count={c.product_count ?? 0} />
            </li>
          ))}
        </ul>
      </nav>

      {/* Kategoriler — masaüstü sütun */}
      <aside className="hidden [grid-area:side] lg:block">
        <nav aria-label={t.home.categories} className="sticky top-[120px]">
          <h2 className="t-head mb-2 text-sm">{t.home.categories}</h2>
          <ul className="t-data text-[14px]">
            <li>
              <CatRow href={catLink(null)} active={!activeCat} label={t.home.allCategories} count={total} />
            </li>
            {categories.map((c) => (
              <li key={c.id}>
                <CatRow href={catLink(c.slug)} active={activeCat?.id === c.id} label={l10n(c.name, lang)} count={c.product_count ?? 0} />
              </li>
            ))}
          </ul>
        </nav>
      </aside>

      {/* Son talepler — ürün ızgarasının üstünde tek satırlık şerit (dar ekranda yatay kaydırma) */}
      <section aria-labelledby="h-rfq" className="min-w-0 [grid-area:rfq]">
        <div className="mb-2 flex items-baseline justify-between gap-3">
          <h2 id="h-rfq" className="t-head text-[15px]">
            {t.home.rfqs}
          </h2>
          <Link href={`/${lang}/solicitudes`} className="text-sm font-semibold text-sea hover:underline">
            {t.home.rfqsAll}
          </Link>
        </div>
        <ul
          className={cx(
            "relative -mx-4 flex snap-x scroll-px-4 gap-2 overflow-x-auto px-4 pb-1 [scrollbar-width:none] lg:mx-0 lg:scroll-px-0 lg:px-0",
            "xl:grid xl:grid-cols-5 xl:gap-0 xl:divide-x xl:divide-line",
            "xl:overflow-visible xl:rounded-box xl:border xl:border-line xl:bg-paper xl:pb-0",
          )}
        >
          {rfqs.map((r) => (
            <li
              key={r.id}
              className={cx(
                "w-[78%] max-w-[300px] shrink-0 snap-start rounded-box border border-line bg-paper px-3 sm:w-[264px]",
                "xl:w-auto xl:max-w-none xl:rounded-none xl:border-0 xl:bg-transparent",
              )}
            >
              <RfqRow rfq={r} now={now} lang={lang} t={t.rfq} units={t.units} variant="compact" href={`/${lang}/solicitudes/${r.id}`} />
            </li>
          ))}
        </ul>
      </section>

      {/* Ürünler */}
      <section aria-labelledby="h-prod" className="min-w-0 [grid-area:prod]">
        <div className="mb-3 flex flex-wrap items-end justify-between gap-x-4 gap-y-2 border-b border-line pb-2">
          <div className="min-w-0">
            <h2 id="h-prod" className="t-head text-lg">
              {activeCat ? l10n(activeCat.name, lang) : t.home.products}
              <span className="t-data ml-2 text-sm font-normal text-ink-3-text">{totalCount}</span>
            </h2>
            <p className="t-narrow mt-0.5 text-xs text-ink-2">
              {q && <span className="mr-2 font-semibold text-ink">{fill(t.home.query, { q })}</span>}
              {fill(t.home.pricesNote, { port: portName })}
            </p>
          </div>
          <form action={`/${lang}`} className="flex items-center gap-2">
            {q && <input type="hidden" name="q" value={q} />}
            {category && <input type="hidden" name="categoria" value={category} />}
            <label htmlFor="orden" className="t-narrow text-xs text-ink-3-text">
              {t.home.sort}
            </label>
            <AutoSubmitSelect id="orden" name="orden" defaultValue={sort} className="w-48">
              {SORTS.map((s) => (
                <option key={s} value={s}>
                  {t.home.sorts[s]}
                </option>
              ))}
            </AutoSubmitSelect>
            <noscript>
              <button type="submit" className={buttonClass({ variant: "quiet", size: "sm" })}>
                {t.home.apply}
              </button>
            </noscript>
          </form>
        </div>
        {products.length === 0 ? (
          <EmptyState
            title={q ? fill(t.home.noResults, { q }) : t.home.noResultsCat}
            text={t.home.noResultsText}
            action={
              <Link href={`/${lang}`} className={buttonClass({ variant: "secondary", size: "sm" })}>
                {t.home.clear}
              </Link>
            }
          />
        ) : (
          <ul className="grid grid-cols-2 gap-2 sm:gap-3 md:grid-cols-3 xl:grid-cols-5">
            {products.map((p, i) => (
              <li key={p.id} className="flex">
                <ProductCard
                  row={p}
                  href={`/${lang}/producto/${p.slug}`}
                  portName={portName}
                  lang={lang}
                  t={t}
                  saveData={saveData}
                  eager={i < 4}
                  className="w-full"
                />
              </li>
            ))}
          </ul>
        )}
        {pages > 1 && (
          <nav aria-label={t.home.pages} className="t-data mt-4 flex flex-wrap items-center gap-1 text-sm">
            {Array.from({ length: pages }, (_, n) => n + 1).map((n) => (
              <Link
                key={n}
                href={href({ pagina: n > 1 ? String(n) : null })}
                aria-current={n === page ? "page" : undefined}
                className={cx(
                  "flex h-11 min-w-11 items-center justify-center rounded-box border px-2 lg:h-9 lg:min-w-9",
                  n === page ? "border-ink bg-ink text-paper" : "border-line bg-paper hover:border-ink-3",
                )}
              >
                {n}
              </Link>
            ))}
            <span className="ml-2 text-xs text-ink-3-text">{fill(t.home.pageOf, { n: page, total: pages })}</span>
          </nav>
        )}
      </section>
    </div>
  );
}

function CatChip({ href, active, label, count }: { href: string; active: boolean; label: string; count: number }) {
  return (
    <Link
      href={href}
      aria-current={active ? "page" : undefined}
      className={cx(
        "flex h-11 items-center gap-1.5 rounded-box border px-3 text-sm whitespace-nowrap",
        active ? "border-ink bg-ink text-paper" : "border-line bg-paper text-ink hover:border-ink-3",
      )}
    >
      {label}
      <span className={cx("t-data text-xs", active ? "text-paper/70" : "text-ink-3-text")}>{count}</span>
    </Link>
  );
}

function CatRow({ href, active, label, count }: { href: string; active: boolean; label: string; count: number }) {
  return (
    <Link
      href={href}
      aria-current={active ? "page" : undefined}
      className={cx(
        "-mx-2 flex items-baseline justify-between gap-2 rounded-tag px-2 py-1.5",
        active ? "bg-sea-wash font-semibold text-sea-deep" : "text-ink hover:bg-paper",
      )}
    >
      <span className="truncate">{label}</span>
      <span className="text-xs text-ink-3-text">{count}</span>
    </Link>
  );
}

function MarketSkeleton({ t }: { t: Dict }) {
  return (
    <Loading label={t.common.loading} className="grid gap-x-6 gap-y-5 pt-4 lg:grid-cols-[200px_minmax(0,1fr)] lg:pt-6">
      <div className="hidden space-y-2 lg:block">
        {Array.from({ length: 9 }, (_, i) => (
          <Skeleton key={i} className="h-5 w-4/5" />
        ))}
      </div>
      <div className="min-w-0 space-y-5">
        <Skeleton className="h-[92px] w-full" />
        <div className="grid grid-cols-2 gap-3 md:grid-cols-3 xl:grid-cols-5">
          {Array.from({ length: 10 }, (_, i) => (
            <div key={i} className="rounded-box border border-line bg-paper">
              <Skeleton className="aspect-[4/3] w-full rounded-none" />
              <div className="space-y-2 p-3">
                <Skeleton className="h-4 w-11/12" />
                <Skeleton className="h-5 w-1/2" />
                <Skeleton className="h-5 w-3/4" />
              </div>
            </div>
          ))}
        </div>
      </div>
    </Loading>
  );
}
