import { Suspense } from "react";
import Link from "next/link";
import { ExternalLink, Pencil, Plus, Search } from "lucide-react";
import { data, getContext, type MyProductRow, type ProductStatus } from "@/data";
import { setProductStatusAction } from "@/actions/supplier";
import { getDict, getLang, type Dict, type Lang } from "@/i18n";
import { errorText } from "@/i18n/errors";
import { fmt } from "@/i18n/format";
import { fill, l10n, plural } from "@/i18n/l10n";
import { qtyShort } from "@/i18n/labels";
import { getSaveData } from "@/lib/request";
import { cx } from "@/lib/cx";
import { buttonClass } from "@/components/ui/button";
import { EmptyState, ErrorState, Loading, Skeleton } from "@/components/ui/states";
import { ProductImage } from "@/components/trade/product-image";
import { Notice, OnlySuppliers, SellerTabs, StatusChip, missingLangs } from "@/components/supplier/bits";
import { isSupplierCtx } from "@/components/supplier/editor-view";

export async function generateMetadata() {
  return { title: getDict(await getLang()).seller.tabs.products };
}

const STATUSES: ProductStatus[] = ["active", "draft", "paused"];

export default async function MyProductsPage({ searchParams }: PageProps<"/[lang]/proveedor/productos">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-[1440px] px-4 pt-1 lg:px-6 lg:pt-3">
      <Suspense fallback={<ListSkeleton t={t} />}>
        <MyProducts lang={lang} t={t} searchParams={searchParams} />
      </Suspense>
    </div>
  );
}

async function MyProducts({
  lang,
  t,
  searchParams,
}: {
  lang: Lang;
  t: Dict;
  searchParams: PageProps<"/[lang]/proveedor/productos">["searchParams"];
}) {
  const ctx = await getContext();
  if (!isSupplierCtx(ctx)) return <OnlySuppliers lang={lang} t={t.seller} />;
  const sp = await searchParams;
  const one = (v: string | string[] | undefined) => (Array.isArray(v) ? v[0] : v) ?? "";
  const q = one(sp.q).trim().slice(0, 80);
  const status = (STATUSES as string[]).includes(one(sp.filtro)) ? (one(sp.filtro) as ProductStatus) : null;
  const changed = (STATUSES as string[]).includes(one(sp.estado)) ? (one(sp.estado) as ProductStatus) : null;
  const err = one(sp.error) || null;

  const [rows, cats, saveData] = await Promise.all([data().listMyProducts(), data().listCategories(), getSaveData()]);
  const catName = new Map(cats.map((c) => [c.id, l10n(c.name, lang)]));
  const fold = (s: string) => s.toLocaleLowerCase(lang).normalize("NFKD").replace(/[̀-ͯ]/g, "").replace(/ı/g, "i");
  const needle = fold(q);
  const matchQ = (r: MyProductRow) =>
    !needle || [r.title.tr, r.title.es, r.title.en, r.hs_code, r.slug].some((x) => x && fold(x).includes(needle));
  const byQuery = rows.filter(matchQ);
  const shown = status ? byQuery.filter((r) => r.status === status) : byQuery;
  const counts = Object.fromEntries(STATUSES.map((s) => [s, byQuery.filter((r) => r.status === s).length])) as Record<ProductStatus, number>;
  const L = t.seller.list;
  const back = `/${lang}/proveedor/productos${status || q ? `?${new URLSearchParams({ ...(q ? { q } : {}), ...(status ? { filtro: status } : {}) })}` : ""}`;
  const filterHref = (s: ProductStatus | null) => {
    const u = new URLSearchParams();
    if (q) u.set("q", q);
    if (s) u.set("filtro", s);
    const str = u.toString();
    return `/${lang}/proveedor/productos${str ? `?${str}` : ""}`;
  };

  return (
    <>
      <SellerTabs lang={lang} t={t.seller} active="products" slug={ctx.company!.slug} />
      <div className="mb-3 flex flex-wrap items-end justify-between gap-3">
        <h1 className="t-head text-[22px] leading-7 lg:text-[24px]">
          {t.seller.tabs.products}
          <span className="t-data ml-2 text-sm font-normal text-ink-3-text">{plural(lang, rows.length, L.count)}</span>
        </h1>
        <Link href={`/${lang}/proveedor/productos/nuevo`} className={buttonClass({ size: "md" })}>
          <Plus aria-hidden className="size-4" />
          {L.newProduct}
        </Link>
      </div>

      {changed && <Notice className="mb-3">{L.changed[changed]}</Notice>}
      {one(sp.eliminado) && <Notice className="mb-3">{L.deleted}</Notice>}
      {err && <ErrorState className="mb-3" title={errorText(t.errors, err)} />}

      {rows.length === 0 ? (
        <EmptyState
          title={L.empty}
          text={L.emptyText}
          action={
            <Link href={`/${lang}/proveedor/productos/nuevo`} className={buttonClass({ size: "sm" })}>
              <Plus aria-hidden className="size-4" />
              {L.newProduct}
            </Link>
          }
        />
      ) : (
        <>
          <div className="mb-3 flex flex-col gap-2 border-b border-line pb-3 md:flex-row md:items-center md:justify-between">
            <nav aria-label={L.filterLabel} className="-mx-4 overflow-x-auto px-4 [scrollbar-width:none] md:mx-0 md:px-0">
              <ul className="flex gap-1.5">
                <li>
                  <FilterChip href={filterHref(null)} active={!status} label={L.all} n={byQuery.length} />
                </li>
                {STATUSES.map((s) => (
                  <li key={s}>
                    <FilterChip href={filterHref(s)} active={status === s} label={t.seller.status[s]} n={counts[s]} />
                  </li>
                ))}
              </ul>
            </nav>
            <form action={`/${lang}/proveedor/productos`} role="search" className="relative flex gap-2 md:w-80">
              {status && <input type="hidden" name="filtro" value={status} />}
              <label htmlFor="my-q" className="sr-only">
                {L.search}
              </label>
              <Search aria-hidden className="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-ink-3-text" />
              <input
                id="my-q"
                name="q"
                type="search"
                defaultValue={q}
                placeholder={L.searchPh}
                className="h-11 w-full min-w-0 rounded-box border border-line bg-paper pr-3 pl-9 text-[16px] placeholder:text-ink-3-text hover:border-ink-3 field-focus lg:h-10 lg:text-[14px]"
              />
              <button type="submit" className={buttonClass({ variant: "quiet" })}>
                {L.apply}
              </button>
            </form>
          </div>

          {shown.length === 0 ? (
            <EmptyState
              title={L.emptyFilter}
              action={
                <Link href={`/${lang}/proveedor/productos`} className={buttonClass({ variant: "secondary", size: "sm" })}>
                  {L.clear}
                </Link>
              }
            />
          ) : (
            <>
              {/* Masaüstü: tablo */}
              <table className="hidden w-full rounded-box border border-line bg-paper text-sm md:table" data-testid="my-products-table">
                <thead>
                  <tr className="t-narrow border-b border-line text-left text-xs text-ink-3-text">
                    <th scope="col" className="py-2 pr-2 pl-3 font-normal">{L.cols.product}</th>
                    <th scope="col" className="px-2 py-2 font-normal">{L.cols.status}</th>
                    <th scope="col" className="px-2 py-2 text-right font-normal">{L.cols.moq}</th>
                    <th scope="col" className="px-2 py-2 text-right font-normal">{L.cols.fob}</th>
                    <th scope="col" className="px-2 py-2 text-right font-normal">{L.cols.tiers}</th>
                    <th scope="col" className="hidden px-2 py-2 font-normal lg:table-cell">{L.cols.updated}</th>
                    <th scope="col" className="py-2 pr-3 pl-2 text-right font-normal">
                      <span className="sr-only">{L.cols.actions}</span>
                    </th>
                  </tr>
                </thead>
                <tbody className="t-data">
                  {shown.map((r) => (
                    <tr key={r.id} className="border-b border-line last:border-0" data-product-id={r.id} data-product-slug={r.slug}>
                      <td className="py-2 pr-2 pl-3">
                        <div className="flex min-w-0 items-center gap-3">
                          <ProductImage path={r.image_path} alt="" title="" saveData={saveData} className="h-12 w-16 shrink-0 rounded-tag border border-line" />
                          <div className="min-w-0">
                            <Link href={`/${lang}/proveedor/productos/${r.id}`} className="line-clamp-2 font-sans text-[14px] font-medium hover:underline">
                              {l10n(r.title, lang) || "—"}
                            </Link>
                            <Meta r={r} lang={lang} t={t} catName={catName.get(r.category_id)} />
                          </div>
                        </div>
                      </td>
                      <td className="px-2 py-2">
                        <StatusChip status={r.status} t={t.seller.status} />
                      </td>
                      <td className="px-2 py-2 text-right whitespace-nowrap">{qtyShort(lang, t.units, r.unit, r.moq)}</td>
                      <td className="px-2 py-2 text-right whitespace-nowrap">
                        <Prices r={r} lang={lang} t={t} />
                      </td>
                      <td className="px-2 py-2 text-right">{r.tier_count}</td>
                      <td className="hidden px-2 py-2 whitespace-nowrap text-ink-2 lg:table-cell">{fmt(lang).date(r.updated_at)}</td>
                      <td className="py-2 pr-3 pl-2">
                        <Actions r={r} lang={lang} t={t} back={back} />
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>

              {/* Mobil: kart listesi */}
              <ul className="flex flex-col gap-2 md:hidden" data-testid="my-products-cards">
                {shown.map((r) => (
                  <li key={r.id} className="rounded-box border border-line bg-paper p-3">
                    <div className="flex min-w-0 gap-3">
                      <ProductImage path={r.image_path} alt="" title="" saveData={saveData} className="h-16 w-20 shrink-0 rounded-tag border border-line" />
                      <div className="min-w-0 flex-1">
                        <div className="flex items-start justify-between gap-2">
                          <Link href={`/${lang}/proveedor/productos/${r.id}`} className="line-clamp-2 text-[14px] leading-[18px] font-medium">
                            {l10n(r.title, lang) || "—"}
                          </Link>
                          <StatusChip status={r.status} t={t.seller.status} className="shrink-0" />
                        </div>
                        <Meta r={r} lang={lang} t={t} catName={catName.get(r.category_id)} />
                      </div>
                    </div>
                    <dl className="t-data mt-2 grid grid-cols-3 gap-2 border-t border-line pt-2 text-sm">
                      <div className="min-w-0">
                        <dt className="text-xs text-ink-3-text">{L.cols.moq}</dt>
                        <dd className="truncate font-semibold">{qtyShort(lang, t.units, r.unit, r.moq)}</dd>
                      </div>
                      <div className="col-span-2 min-w-0">
                        <dt className="text-xs text-ink-3-text">{L.cols.fob}</dt>
                        <dd className="truncate">
                          <Prices r={r} lang={lang} t={t} />
                          <span className="text-ink-3-text"> · {plural(lang, r.tier_count, L.tiers)}</span>
                        </dd>
                      </div>
                    </dl>
                    <div className="mt-2 border-t border-line pt-2">
                      <Actions r={r} lang={lang} t={t} back={back} wide />
                    </div>
                  </li>
                ))}
              </ul>
            </>
          )}
        </>
      )}
    </>
  );
}

function FilterChip({ href, active, label, n }: { href: string; active: boolean; label: string; n: number }) {
  return (
    <Link
      href={href}
      aria-current={active ? "true" : undefined}
      className={cx(
        "t-narrow flex h-11 items-center gap-1.5 rounded-box border px-2.5 text-sm whitespace-nowrap lg:h-8",
        active ? "border-ink bg-ink text-paper" : "border-line bg-paper text-ink hover:border-ink-3",
      )}
    >
      {label}
      <span className={cx("t-data text-xs", active ? "text-paper/80" : "text-ink-3-text")}>{n}</span>
    </Link>
  );
}

function Meta({ r, lang, t, catName }: { r: MyProductRow; lang: Lang; t: Dict; catName?: string }) {
  const L = t.seller.list;
  const miss = missingLangs(r.title);
  const warn: string[] = [];
  if (!r.tier_count) warn.push(L.noTiers);
  if (!r.has_packing) warn.push(L.noPacking);
  if (miss.length) warn.push(fill(L.missingLang, { langs: miss.join(", ") }));
  return (
    <p className="t-data mt-0.5 text-xs text-ink-3-text">
      {[catName, r.hs_code ? `SA ${r.hs_code}` : null, plural(lang, r.image_count, L.photos)].filter(Boolean).join(" · ")}
      {warn.length > 0 && <span className="block text-signal-ink">{warn.join(" · ")}</span>}
    </p>
  );
}

function Prices({ r, lang, t }: { r: MyProductRow; lang: Lang; t: Dict }) {
  const f = fmt(lang);
  if (r.price_moq_usd == null) return <span className="text-signal-ink">{t.seller.list.noTiers}</span>;
  return (
    <span>
      <span className="font-semibold">{f.usd(r.price_moq_usd)}</span>
      {r.price_best_usd != null && r.price_best_usd !== r.price_moq_usd && <span className="text-ink-2"> → {f.usd(r.price_best_usd)}</span>}
    </span>
  );
}

function Actions({ r, lang, t, back, wide }: { r: MyProductRow; lang: Lang; t: Dict; back: string; wide?: boolean }) {
  const L = t.seller.list;
  const next: { status: ProductStatus; label: string } | null =
    r.status === "active" ? { status: "paused", label: L.pause } : r.tier_count ? { status: "active", label: r.status === "paused" ? L.resume : L.publish } : null;
  const title = l10n(r.title, lang);
  return (
    <div role="group" aria-label={fill(L.actionsFor, { title })} className={cx("flex items-center gap-1.5", wide ? "[&>*]:flex-1" : "justify-end")}>
      <Link href={`/${lang}/proveedor/productos/${r.id}`} className={buttonClass({ variant: "quiet", size: "sm" })}>
        <Pencil aria-hidden className="size-3.5" />
        {L.edit}
      </Link>
      {next && (
        <form action={setProductStatusAction} className="flex">
          <input type="hidden" name="lang" value={lang} />
          <input type="hidden" name="id" value={r.id} />
          <input type="hidden" name="status" value={next.status} />
          <input type="hidden" name="back" value={back} />
          <button
            type="submit"
            data-status-action={next.status}
            className={cx(buttonClass({ variant: next.status === "active" ? "secondary" : "quiet", size: "sm" }), "w-full")}
          >
            {next.label}
          </button>
        </form>
      )}
      {r.status === "active" && (
        <Link
          href={`/${lang}/producto/${r.slug}`}
          className={buttonClass({ variant: "quiet", size: "sm" })}
          aria-label={`${L.viewLong}: ${title}`}
          title={L.viewLong}
        >
          <ExternalLink aria-hidden className="size-3.5" />
          <span className={wide ? "" : "sr-only"}>{L.view}</span>
        </Link>
      )}
    </div>
  );
}

function ListSkeleton({ t }: { t: Dict }) {
  return (
    <Loading label={t.common.loading} className="space-y-3 pt-4">
      <Skeleton className="h-8 w-64" />
      <Skeleton className="h-10 w-full" />
      {Array.from({ length: 6 }, (_, i) => (
        <Skeleton key={i} className="h-16 w-full" />
      ))}
    </Loading>
  );
}
