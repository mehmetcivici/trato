/* eslint-disable @next/next/no-img-element -- kapak yüklemeden önce küçültülür */
import { Suspense } from "react";
import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { ExternalLink, MessageSquare } from "lucide-react";
import { data, getContext } from "@/data";
import { contactSupplierAction } from "@/actions/market";
import { asLang, type Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { errorText } from "@/i18n/errors";
import { fmt } from "@/i18n/format";
import { fill, l10n, plural } from "@/i18n/l10n";
import { responseTime } from "@/i18n/labels";
import { publicUrl } from "@/data/storage";
import { getDestPort, getSaveData } from "@/lib/request";
import { cx } from "@/lib/cx";
import { pageMeta } from "@/lib/seo";
import { buttonClass } from "@/components/ui/button";
import { EmptyState, ErrorState, Loading, Skeleton } from "@/components/ui/states";
import { ProductCard } from "@/components/trade/product-card";
import { portOf } from "@/lib/ports";
import { VerificationMark } from "@/components/trade/supplier-badge";
import { SupplierLogo } from "@/components/supplier/supplier-row";

export async function generateMetadata({ params }: PageProps<"/[lang]/proveedores/[slug]">): Promise<Metadata> {
  const { lang: l, slug } = await params;
  const lang = asLang(l);
  const s = await data().getSupplierBySlug(slug);
  if (!s) return { title: getDict(lang).vitrine.notFound, robots: { index: false, follow: false } };
  return pageMeta({
    lang,
    path: `/proveedores/${s.slug}`,
    title: s.name,
    description: l10n(s.about, lang).slice(0, 160) || getDict(lang).vitrine.directoryText,
  });
}

/** Halka açık tedarikçi vitrini (SSR, oturumsuz): supplier_directory + list_products(p_supplier) + supplier_reviews. */
export default async function SupplierPage({ params, searchParams }: PageProps<"/[lang]/proveedores/[slug]">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-[1440px] px-4 pt-3 lg:px-6 lg:pt-5">
      <Suspense
        fallback={
          <Loading label={t.common.loading} className="space-y-4">
            <Skeleton className="h-24 w-full" />
            <Skeleton className="h-8 w-1/2" />
            <Skeleton className="h-64 w-full" />
          </Loading>
        }
      >
        <Storefront lang={lang} t={t} params={params} searchParams={searchParams} />
      </Suspense>
    </div>
  );
}

async function Storefront({
  lang,
  t,
  params,
  searchParams,
}: {
  lang: Lang;
  t: Dict;
  params: PageProps<"/[lang]/proveedores/[slug]">["params"];
  searchParams: PageProps<"/[lang]/proveedores/[slug]">["searchParams"];
}) {
  const [{ slug }, sp] = await Promise.all([params, searchParams]);
  const db = data();
  const s = await db.getSupplierBySlug(slug);
  const V = t.vitrine;
  // Var olmayan vitrin: soft 404 yerine not-found (noindex; akış başlamadan önceyse 404 durum kodu)
  if (!s) notFound();
  const destPort = await getDestPort();
  // Vitrin sayfalaması: 48'lik sayfalar (?pagina=); sayaç toplamı gösterir, kalan ürünlere sayfa bağlantısıyla ulaşılır
  const PAGE = 48;
  const page = Math.max(1, Math.min(100, Number.parseInt(typeof sp.pagina === "string" ? sp.pagina : "", 10) || 1));
  const [saveData, ports, ctx, rows, reviews, cats] = await Promise.all([
    getSaveData(),
    db.listPorts(),
    getContext().catch(() => null),
    db.listProducts({ supplier: s.id, dest_port: destPort, sort: "newest", limit: PAGE, offset: (page - 1) * PAGE }),
    db.listSupplierReviews(s.id, 10),
    db.listCategories(),
  ]);
  const f = fmt(lang);
  const portName = portOf(ports, destPort).name;
  const isSupplier = ctx?.profile?.role === "supplier";
  const own = ctx?.company?.id === s.id;
  const rt = responseTime(t.supplier, s.avg_response_minutes);
  const about = l10n(s.about, lang);
  const catNames = s.category_slugs.map((x) => cats.find((c) => c.slug === x)).filter(Boolean).map((c) => l10n(c!.name, lang));
  const actionError = typeof sp.error === "string" ? sp.error : null;
  const totalProducts = rows[0]?.total_count ?? s.product_count;
  const pages = Math.min(100, Math.ceil(totalProducts / PAGE));
  const pageHref = (n: number) => `/${lang}/proveedores/${s.slug}${n > 1 ? `?pagina=${n}` : ""}`;

  const facts: [string, string][] = [
    [V.facts.response, rt ?? t.supplier.noResponseData],
    [
      V.facts.rating,
      s.rating_avg != null ? `${f.dec1(s.rating_avg)}/5 · ${plural(lang, s.rating_count, t.supplier.ratingCount)}` : t.supplier.noRating,
    ],
    [V.facts.products, f.int(s.product_count)],
  ];
  if (s.export_since) facts.push([V.facts.exportSince, String(s.export_since)]);
  if (s.founded_year) facts.push([V.facts.founded, String(s.founded_year)]);
  if (s.employees_range) facts.push([V.facts.employees, s.employees_range]);
  if (s.main_port) facts.push([V.facts.port, `${portOf(ports, s.main_port).name} · ${s.main_port}`]);
  if (s.min_lead_time_days != null) facts.push([V.facts.lead, fill(t.price.from, { qty: plural(lang, s.min_lead_time_days, t.common.days) })]);

  return (
    <>
      <nav aria-label={t.nav.breadcrumb} className="t-data mb-3 text-xs text-ink-3-text">
        <ol className="flex flex-wrap items-center gap-1.5">
          <li>
            <Link href={`/${lang}/proveedores`} className="-my-[15px] inline-block py-[15px] hover:text-ink hover:underline lg:my-0 lg:py-0">
              {t.seller.directoryNav}
            </Link>
          </li>
          <li aria-hidden>/</li>
          <li aria-current="page" className="truncate text-ink-2">
            {s.name}
          </li>
        </ol>
      </nav>

      <header className="overflow-hidden rounded-box border border-line bg-paper">
        {s.cover_path && (
          <img
            src={publicUrl("company", s.cover_path)}
            alt=""
            className="aspect-[3/1] w-full border-b border-line bg-ground object-cover sm:aspect-[5/1]"
            data-testid="storefront-cover"
          />
        )}
        <div className="flex flex-col gap-4 p-4 sm:flex-row sm:items-start sm:p-5">
          <SupplierLogo name={s.name} path={s.logo_path} className="size-16 text-lg sm:size-20" />
          <div className="min-w-0 flex-1">
            <div className="flex flex-wrap items-center gap-x-3 gap-y-1">
              <h1 className="t-head text-[22px] leading-7 lg:text-[26px] lg:leading-8">{s.name}</h1>
              <VerificationMark status={s.verification} t={t.supplier} />
            </div>
            <p className="t-data mt-0.5 text-sm text-ink-2">
              {[s.city, s.region].filter((x, i, a) => x && a.indexOf(x) === i).join(", ")}
              {s.verification === "verified" && s.verified_at && <span className="text-ink-3-text"> · {fill(V.verifiedSince, { date: f.date(s.verified_at) })}</span>}
            </p>
            {catNames.length > 0 && <p className="t-data mt-0.5 text-xs text-ink-3-text">{catNames.join(" · ")}</p>}
          </div>
          <div className="flex flex-col gap-1.5 sm:items-end">
            {!isSupplier && !own && (
              <form action={contactSupplierAction}>
                <input type="hidden" name="lang" value={lang} />
                <input type="hidden" name="back" value={`/${lang}/proveedores/${s.slug}`} />
                <input type="hidden" name="supplier" value={s.id} />
                <button type="submit" className={`${buttonClass({ size: "lg" })} max-sm:w-full`}>
                  <MessageSquare aria-hidden className="size-4" />
                  {V.contact}
                </button>
              </form>
            )}
            {!isSupplier && !own && <p className="text-xs text-ink-3-text">{V.contactHint}</p>}
            {s.website && (
              <a href={s.website} target="_blank" rel="noopener noreferrer nofollow" className="inline-flex items-center gap-1 text-sm font-semibold text-sea hover:underline">
                {V.website}
                <ExternalLink aria-hidden className="size-3.5" />
              </a>
            )}
          </div>
        </div>
        <dl className="t-data grid grid-cols-2 gap-x-4 gap-y-3 border-t border-line px-4 py-3 text-sm sm:grid-cols-4 sm:px-5 xl:grid-cols-8">
          {facts.map(([k, v]) => (
            <div key={k} className="min-w-0">
              <dt className="text-xs text-ink-3-text">{k}</dt>
              <dd className="truncate font-semibold" title={v}>
                {v}
              </dd>
            </div>
          ))}
        </dl>
      </header>

      {actionError && <ErrorState className="mt-4" title={errorText(t.errors, actionError)} />}

      <div className="mt-6 grid grid-cols-[minmax(0,1fr)] gap-x-8 gap-y-6 lg:grid-cols-[minmax(0,1fr)_340px]">
        <section aria-labelledby="sf-products" className="min-w-0">
          <div className="mb-3 flex items-baseline justify-between gap-3 border-b border-line pb-2">
            <h2 id="sf-products" className="t-head text-lg">
              {V.productsTitle}
              <span className="t-data ml-2 text-sm font-normal text-ink-3-text">{totalProducts}</span>
            </h2>
            <p className="t-narrow text-xs text-ink-2">{fill(t.home.pricesNote, { port: portName })}</p>
          </div>
          {rows.length === 0 ? (
            <EmptyState title={V.noProducts} />
          ) : (
            <ul className="grid grid-cols-2 gap-2 sm:gap-3 md:grid-cols-3 xl:grid-cols-4">
              {rows.map((r, i) => (
                <li key={r.id} className="flex">
                  <ProductCard row={r} href={`/${lang}/producto/${r.slug}`} portName={portName} lang={lang} t={t} saveData={saveData} eager={i < 4} className="w-full" />
                </li>
              ))}
            </ul>
          )}
          {pages > 1 && (
            <nav aria-label={t.home.pages} className="t-data mt-4 flex flex-wrap items-center gap-1 text-sm">
              {Array.from({ length: pages }, (_, k) => k + 1).map((n) => (
                <Link
                  key={n}
                  href={pageHref(n)}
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

        <div className="flex min-w-0 flex-col gap-4">
          {(about || s.certifications.length > 0) && (
            <section aria-labelledby="sf-about" className="rounded-box border border-line bg-paper p-4">
              <h2 id="sf-about" className="t-head text-[15px]">
                {V.about}
              </h2>
              {about && <p className="mt-2 text-sm whitespace-pre-line text-ink-2">{about}</p>}
              {s.certifications.length > 0 && (
                <>
                  <h3 className="t-narrow mt-3 text-xs text-ink-3-text">{V.certifications}</h3>
                  <ul className="mt-1 flex flex-wrap gap-1.5" data-testid="certifications">
                    {s.certifications.map((c) => (
                      <li key={c} className="t-narrow rounded-tag border border-line bg-ground px-1.5 py-0.5 text-xs font-semibold">
                        {c}
                      </li>
                    ))}
                  </ul>
                </>
              )}
            </section>
          )}
          <section aria-labelledby="sf-reviews" className="rounded-box border border-line bg-paper p-4">
            <h2 id="sf-reviews" className="t-head text-[15px]">
              {V.reviews}
              {s.rating_avg != null && <span className="t-data ml-2 text-sm font-normal text-ink-2">{f.dec1(s.rating_avg)}/5</span>}
            </h2>
            {reviews.length === 0 ? (
              <p className="mt-2 text-sm text-ink-2">{V.noReviews}</p>
            ) : (
              <ul className="mt-2 divide-y divide-line">
                {reviews.map((r) => (
                  <li key={r.id} className="py-2.5">
                    <p className="t-data flex items-center gap-2 text-sm">
                      <Stars n={r.rating} label={fill(V.stars, { n: r.rating })} />
                      <span className="text-ink-3-text">
                        {r.buyer_region ? fill(V.reviewFrom, { region: r.buyer_region }) : V.reviewAnon} · {f.date(r.created_at)}
                      </span>
                    </p>
                    {r.comment && <p className="mt-1 text-sm text-ink-2">{r.comment}</p>}
                  </li>
                ))}
              </ul>
            )}
          </section>
        </div>
      </div>
    </>
  );
}

/** Puan: 5 dolu/boş kare (yıldız ikonu yerine sade, okunur). */
function Stars({ n, label }: { n: number; label: string }) {
  return (
    <span role="img" aria-label={label} className="inline-flex gap-0.5">
      {Array.from({ length: 5 }, (_, i) => (
        <span key={i} aria-hidden className={i < n ? "size-2.5 rounded-tag bg-sea" : "size-2.5 rounded-tag border border-line"} />
      ))}
    </span>
  );
}
